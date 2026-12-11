# Room networking over ENet. The host checks join requests, keeps the player list and announces the room.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Node

signal roster_changed
signal joined_room
signal connection_failed(reason: String)
signal room_closed(reason: String)

const GAME_PORT := 7777
const MAX_PLAYERS := 4
const MAX_ROOM_NAME_LENGTH := 18
const ANNOUNCE_EVERY_SECONDS := 1.0
const CONNECT_TIMEOUT_MS := 8000

var is_host := false
var accepted_by_host := false
var room_id := ""
var room_name := ""
var my_name := ""
# roster: peer ID -> player name. The host keeps the real one and sends it to everyone.
var roster: Dictionary = {}
var player_ids: Dictionary = {}
var connect_timeout_at := 0

var announcer: PacketPeerUDP = null
var seconds_to_next_announcement := 0.0


# Docs: https://docs.godotengine.org/en/4.5/classes/class_multiplayerapi.html#class-multiplayerapi-signal-peer-disconnected
func _ready() -> void:
	# Listen for Godot's connect and disconnect events.
	multiplayer.peer_disconnected.connect(on_peer_disconnected)
	multiplayer.connected_to_server.connect(on_connected_to_server)
	multiplayer.connection_failed.connect(on_connection_failed)
	multiplayer.server_disconnected.connect(on_server_disconnected)


func _process(delta: float) -> void:
	if announcer != null:
		seconds_to_next_announcement -= delta
		if seconds_to_next_announcement <= 0.0:
			announce_room()
			seconds_to_next_announcement = ANNOUNCE_EVERY_SECONDS
	if connect_timeout_at > 0 and Time.get_ticks_msec() > connect_timeout_at:
		connect_timeout_at = 0
		var peer := multiplayer.multiplayer_peer
		if peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			on_connection_failed()


func is_in_room() -> bool:
	var peer := multiplayer.multiplayer_peer
	return room_name != "" and peer != null and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


func is_full() -> bool:
	return roster.size() >= MAX_PLAYERS


# A game can start with 2 players (1v1) or 4 players (2v2).
func can_start() -> bool:
	return roster.size() == 2 or roster.size() == 4


# Teams go by join order: host, 2nd, 3rd, 4th are team 0, 1, 0, 1.
func team_of(peer_id: int) -> int:
	var peer_ids := roster.keys()
	peer_ids.sort()
	return maxi(peer_ids.find(peer_id), 0) % 2


static func clean_room_name(raw_name: String) -> String:
	return raw_name.strip_edges().substr(0, MAX_ROOM_NAME_LENGTH)


# Starts the ENet server. The host is always peer 1.
func host_room(new_room_name: String) -> Error:
	var clean_name := clean_room_name(new_room_name)
	if clean_name == "" or not Profile.has_name():
		return ERR_INVALID_PARAMETER
	close()
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-server
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(GAME_PORT, MAX_PLAYERS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	is_host = true
	room_id = str(randi())
	room_name = clean_name
	my_name = Profile.username
	roster = {multiplayer.get_unique_id(): my_name}
	player_ids = {multiplayer.get_unique_id(): Profile.player_id}
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_packetpeerudp.html#class-packetpeerudp-method-set-broadcast-enabled
	announcer = PacketPeerUDP.new()
	announcer.set_broadcast_enabled(true)
	seconds_to_next_announcement = 0.0
	roster_changed.emit()
	return OK


# Connects to a host found by RoomFinder.
func join_room(room: Dictionary) -> Error:
	if not Profile.has_name():
		return ERR_INVALID_PARAMETER
	close()
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-client
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(str(room["address"]), GAME_PORT)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	room_name = str(room["name"])
	my_name = Profile.username
	connect_timeout_at = Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
	return OK


# Leaves the room and resets everything.
func close() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	if announcer != null:
		announcer.close()
	announcer = null
	connect_timeout_at = 0
	is_host = false
	accepted_by_host = false
	room_id = ""
	room_name = ""
	roster = {}
	player_ids = {}


# Sent to this computer and the whole Wi-Fi.
func announce_room() -> void:
	var message := JSON.stringify({
		"game": "squabble",
		"id": room_id,
		"name": room_name,
		"players": roster.size(),
	}).to_utf8_buffer()
	for address in ["127.0.0.1", "255.255.255.255"]:
		announcer.set_dest_address(address, RoomFinder.PORT)
		announcer.put_packet(message)


# Connected, so ask the host to let us in.
func on_connected_to_server() -> void:
	connect_timeout_at = 0
	request_join.rpc_id(1, my_name, Profile.player_id)


func on_connection_failed() -> void:
	close()
	connection_failed.emit("Could not reach that room.")


func on_server_disconnected() -> void:
	close()
	room_closed.emit("The host left the room.")


func on_peer_disconnected(peer_id: int) -> void:
	if not is_host:
		return
	player_ids.erase(peer_id)
	if roster.erase(peer_id):
		send_roster()


# Docs: https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html#remote-procedure-calls
# Any window can call this, so the host checks it.
@rpc("any_peer", "reliable")
func request_join(player_name: String, player_id: String) -> void:
	if not is_host:
		return
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_multiplayerapi.html#class-multiplayerapi-method-get-remote-sender-id
	var sender_id := multiplayer.get_remote_sender_id()
	var clean_name := Profile.clean_name(player_name)
	var reason := ""
	if is_full():
		reason = "This room is full."
	elif clean_name == "":
		reason = "Enter your name first."
	elif name_in_roster(clean_name):
		reason = "Someone here already has that name."
	if reason != "":
		reject_join.rpc_id(sender_id, reason)
		disconnect_after_delay(sender_id)
		return
	roster[sender_id] = clean_name
	if player_id.length() != Profile.ID_LENGTH:
		player_id = "??????"
	player_ids[sender_id] = player_id
	send_roster()


# Sends the player list to everyone, including the host itself.
# Usernames are unique online, but two offline players could still pick the same one.
func name_in_roster(player_name: String) -> bool:
	for taken_name in roster.values():
		if str(taken_name).to_lower() == player_name.to_lower():
			return true
	return false


func send_roster() -> void:
	receive_roster.rpc(room_name, roster, player_ids)


# Lets the rejection arrive before dropping the guest.
func disconnect_after_delay(peer_id: int) -> void:
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_scenetree.html#class-scenetree-method-create-timer
	get_tree().create_timer(0.3).timeout.connect(disconnect_peer.bind(peer_id))


func disconnect_peer(peer_id: int) -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


# A guest's first roster means it was let in.
@rpc("authority", "reliable", "call_local")
func receive_roster(new_room_name: String, new_roster: Dictionary, new_player_ids: Dictionary) -> void:
	room_name = new_room_name
	roster = new_roster
	player_ids = new_player_ids
	if not is_host and not accepted_by_host:
		accepted_by_host = true
		joined_room.emit()
	roster_changed.emit()


@rpc("authority", "reliable")
func reject_join(reason: String) -> void:
	close()
	connection_failed.emit(reason)


# Moves both players to the same screen. Only the host can do it.
func go_to_scene(scene_path: String) -> void:
	if is_host:
		change_scene_everywhere.rpc(scene_path)


# Docs: https://docs.godotengine.org/en/4.5/classes/class_scenetree.html#class-scenetree-method-change-scene-to-file
@rpc("authority", "reliable", "call_local")
func change_scene_everywhere(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
