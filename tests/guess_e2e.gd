# Two-window test of a full game. The host opens "Test Room", the guest picks it from the room list,
# and they guess until the eight guesses run out. Each window prints its history and the revealed number.
# Also checks that Start is disabled while the host is alone, and that a game is counted only once.
# Run through tests/run_guess_e2e.sh.
# Generated with Claude Code (Claude Haiku 5.5)
extends SceneTree

var role := "host"
var output_folder := ""
var games_at_start := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	role = arguments[0]
	output_folder = arguments[1]
	DirAccess.make_dir_recursive_absolute(output_folder)
	run_game()


func run_game() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait_for_scene("main_menu")
	games_at_start = profile().games_played
	if role == "host":
		await play_as_host()
	else:
		await play_as_guest()


func play_as_host() -> void:
	node("Margin/Content/NameInput").text = "Ana"
	await press("Margin/Content/CreateButton")
	await wait_for_scene("create_room")
	node("Margin/Content/RoomNameInput").text = "Test Room"
	await press("Margin/Content/OpenButton")
	await wait_for_scene("lobby")
	if net().roster.size() == 1 and not node("Margin/Content/StartButton").disabled:
		fail("Start was enabled with only one player")
	await wait_until(func(): return net().roster.size() == 2, 30.0)
	await create_timer(1.0).timeout
	await press("Margin/Content/StartButton")
	await wait_for_scene("guess_game")
	await wait_until(func(): return node("Margin/Content/StatusLabel").text.begins_with("Guess a number"), 20.0)
	# Four guesses each uses up all eight, so the round ends with or without a winner.
	for i in 4:
		await press("Margin/Content/GuessButton")
		await create_timer(0.6).timeout
		await press("Margin/Content/Picker/Plus10Button")
	await wait_for_result()


func play_as_guest() -> void:
	node("Margin/Content/NameInput").text = "Ben"
	await press("Margin/Content/JoinButton")
	await wait_for_scene("join_room")
	# The room shows up in the first slot once the host's announcement arrives.
	await wait_until(func(): return node("Margin/Content/RoomsCard/Box/RoomButton1").text.begins_with("Test Room"), 30.0)
	await press("Margin/Content/RoomsCard/Box/RoomButton1")
	await wait_for_scene("lobby")
	await wait_for_scene("guess_game", 30.0)
	await create_timer(1.0).timeout
	for i in 4:
		await press("Margin/Content/GuessButton")
		await create_timer(0.6).timeout
		await press("Margin/Content/Picker/Minus10Button")
	await wait_for_result()


func wait_for_result() -> void:
	await wait_until(func(): return node("ResultPanel").visible, 40.0)
	if not node("ResultPanel").visible:
		fail("the round never ended")
		return
	# A repeated finish message must not record the game a second time.
	current_scene.finish_round(-1, 0)
	var games_recorded: int = profile().games_played - games_at_start
	print("GAMES_RECORDED %s %d" % [role, games_recorded])
	var history: String = node("Margin/Content/HistoryCard/HistoryLabel").text
	var secret_text: String = node("ResultPanel/Center/Card/Box/SecretLabel").text
	print("HISTORY %s %s" % [role, history.replace("\n", " | ")])
	print("SECRET %s %s" % [role, secret_text])
	if games_recorded != 1:
		fail("expected one game recorded, got %d" % games_recorded)
		return
	print("PASS guess_e2e %s" % role)
	quit(0)


# Autoloads can't be named directly in --script mode, so look them up.
func net() -> Node:
	return root.get_node("Net")


func profile() -> Node:
	return root.get_node("Profile")


func node(path: String) -> Node:
	return current_scene.get_node(path)


func press(path: String) -> void:
	print("STEP %s press %s" % [role, path])
	await process_frame
	var button: Button = current_scene.get_node(path)
	button.pressed.emit()
	await create_timer(0.4).timeout


func wait_for_scene(scene_name: String, timeout := 10.0) -> void:
	print("STEP %s wait for %s" % [role, scene_name])
	await wait_until(func(): return current_scene != null and current_scene.scene_file_path.ends_with(scene_name + ".tscn"), timeout)
	if current_scene == null or not current_scene.scene_file_path.ends_with(scene_name + ".tscn"):
		fail("never reached " + scene_name)
		await create_timer(100.0).timeout


func wait_until(condition: Callable, timeout: float) -> void:
	var seconds_waited := 0.0
	while not condition.call() and seconds_waited < timeout:
		await create_timer(0.1).timeout
		seconds_waited += 0.1


func fail(message: String) -> void:
	print("FAIL guess_e2e %s: %s" % [role, message])
	quit(1)

