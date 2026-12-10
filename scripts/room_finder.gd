# Listens for the "room open" messages that a host sends once a second, and keeps a list of open rooms.
# Used by the Join Room screen. The host side of these messages is announce_room() in net.gd.
# Generated with Claude Code (Claude Sonnet 5.5)
class_name RoomFinder
extends RefCounted

const PORT := 7778
const FORGET_ROOM_AFTER_MS := 3000

var socket: PacketPeerUDP = null
# Room ID -> {"name", "players", "address", "seen_at"}. Keyed by ID because the same
# room can arrive twice: once through 127.0.0.1 and once through the Wi-Fi.
var rooms: Dictionary = {}


# Returns false if another window on this computer is already listening.
func start_listening() -> bool:
	socket = PacketPeerUDP.new()
	if socket.bind(PORT) != OK:
		socket = null
		return false
	return true


func stop_listening() -> void:
	if socket != null:
		socket.close()
	socket = null
	rooms = {}


# Reads any new messages and forgets rooms that went quiet. Returns true if the list changed.
func check_for_rooms() -> bool:
	if socket == null:
		return false
	var now := Time.get_ticks_msec()
	var list_changed := false
	while socket.get_available_packet_count() > 0:
		var packet := socket.get_packet()
		var message: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if message is Dictionary and message.get("game") == "squabble":
			rooms[str(message.get("id", ""))] = {
				"name": str(message.get("name", "")),
				"players": int(message.get("players", 0)),
				"address": socket.get_packet_ip(),
				"seen_at": now,
			}
			list_changed = true
	for room_id in rooms.keys():
		if now - int(rooms[room_id]["seen_at"]) > FORGET_ROOM_AFTER_MS:
			rooms.erase(room_id)
			list_changed = true
	return list_changed


# The open rooms, sorted by name.
func sorted_rooms() -> Array:
	var room_list := rooms.values()
	room_list.sort_custom(is_name_before)
	return room_list


func is_name_before(first_room: Dictionary, second_room: Dictionary) -> bool:
	return first_room["name"] < second_room["name"]
