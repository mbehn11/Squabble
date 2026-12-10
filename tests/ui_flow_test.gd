# Loads every screen and checks that each button is wired to a function that exists,
# and that no box changes size when its text gets long.
# Run: godot --headless --path . --script res://tests/ui_flow_test.gd
# Generated with Claude Code (Claude Haiku 5.5)
extends SceneTree

const SCREENS := ["title", "main_menu", "create_room", "join_room", "lobby", "guess_game", "profile"]

var failures: Array[String] = []


func _initialize() -> void:
	run_checks()


func run_checks() -> void:
	await process_frame
	for screen_name in SCREENS:
		var screen: Node = load("res://scenes/%s.tscn" % screen_name).instantiate()
		root.add_child(screen)
		await process_frame
		check_buttons(screen_name, screen)
		await check_sizes(screen_name, screen)
		screen.queue_free()
		await process_frame
	for message in failures:
		print("FAIL ui_flow: " + message)
	if failures.is_empty():
		print("PASS ui_flow: %d screens" % SCREENS.size())
	quit(0 if failures.is_empty() else 1)


func check_buttons(screen_name: String, screen: Node) -> void:
	for button in screen.find_children("*", "Button", true, false):
		var connections := (button as Button).get_signal_connection_list("pressed")
		if connections.is_empty():
			failures.append("%s/%s is not connected" % [screen_name, button.name])
		for connection in connections:
			var method_name: StringName = connection["callable"].get_method()
			if not connection["callable"].get_object().has_method(method_name):
				failures.append("%s/%s calls a missing function %s" % [screen_name, button.name, method_name])


func check_sizes(screen_name: String, screen: Node) -> void:
	var boxes := screen.find_children("*", "Control", true, false)
	var sizes_before := {}
	for box in boxes:
		sizes_before[box.get_path()] = (box as Control).size
	for text_label in screen.find_children("*", "Label", true, false):
		(text_label as Label).text = "A very long line of text that would wrap onto a second line in a window"
	await process_frame
	await process_frame
	for box in boxes:
		if not (box as Control).size.is_equal_approx(sizes_before[box.get_path()]):
			failures.append("%s: %s changed size" % [screen_name, box.name])
