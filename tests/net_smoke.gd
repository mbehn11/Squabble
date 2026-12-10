# Headless check of finding and joining a room. Run through tests/run_net_smoke.sh.
# The host opens "Test Room", a guest finds it in the room list and joins, and a late guest is told it is full.
# Generated with Claude Code (Claude Haiku 5.5)
extends SceneTree

var role := ""
var net: Node
var refusal := ""
var players_seen := 0


func _initialize() -> void:
	role = OS.get_cmdline_user_args()[0]
	run_check()


func run_check() -> void:
	await process_frame
	net = root.get_node("Net")
	root.get_node("Profile").set_username(role.capitalize())
	net.connection_failed.connect(func(reason): refusal = reason)
	net.roster_changed.connect(func(): players_seen = maxi(players_seen, net.roster.size()))
	if role == "host":
		net.host_room("Test Room")
		print("ROOM_OPEN")
		await wait_until(func(): return players_seen == 2)
		# Stay open so the late guest is refused too.
		await create_timer(4.0).timeout
		finish(players_seen == 2, "the guest joined")
		return
	var room := await find_room()
	if room.is_empty():
		finish(false, "never found the room")
		return
	net.join_room(room)
	if role == "guest":
		await wait_until(func(): return net.roster.size() == 2 or refusal != "")
		var joined: bool = net.roster.values().has("Guest") and net.room_name == "Test Room"
		print("JOINED")
		# Stay in the room so the room is still full when the late guest tries.
		await create_timer(3.0).timeout
		finish(joined, "found the room and joined")
	else:
		await wait_until(func(): return refusal != "")
		finish(refusal == "This room is full.", "a full room is refused")


# Listens for the host's announcement and returns that room, or {} after the wait.
func find_room() -> Dictionary:
	var room_finder := RoomFinder.new()
	if not room_finder.start_listening():
		return {}
	await wait_until(func(): return room_finder.check_for_rooms() or not room_finder.rooms.is_empty())
	var found_rooms := room_finder.sorted_rooms()
	room_finder.stop_listening()
	return found_rooms[0] if not found_rooms.is_empty() else {}


func wait_until(condition: Callable) -> void:
	var seconds_waited := 0.0
	while not condition.call() and seconds_waited < 15.0:
		await create_timer(0.1).timeout
		seconds_waited += 0.1


func finish(passed: bool, message: String) -> void:
	print("%s net %s: %s" % ["PASS" if passed else "FAIL", role, message])
	quit(0 if passed else 1)
