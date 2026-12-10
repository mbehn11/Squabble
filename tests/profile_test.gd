# Checks the profile: names are required and games are counted.
# Runs offline, so nothing is saved to Firebase. tests/firebase_test.gd checks the saving.
# Run: godot --headless --path . --script res://tests/profile_test.gd -- --offline
# Generated with Claude Code (Claude Haiku 5.5)
extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	run_checks()


func run_checks() -> void:
	await process_frame
	var profile_script: Script = load("res://scripts/profile.gd")
	var profile = profile_script.new()
	root.add_child(profile)
	await process_frame

	check(profile.username == "", "a new profile has no name")
	check(profile.player_id.length() == profile_script.ID_LENGTH, "a new profile gets an ID")
	check(not profile.set_username("   "), "a blank name is refused")
	check(profile.set_username("  Ada  ") and profile.username == "Ada", "names are trimmed")
	check(profile_script.clean_name("ABCDEFGHIJKLMNOPQRS").length() == profile_script.MAX_NAME_LENGTH, "names are cut to the limit")

	profile.record_game_played(false)
	profile.record_game_played(true)
	check(profile.games_played == 2 and profile.games_won == 1, "games are counted")

	for message in failures:
		print("FAIL profile: " + message)
	if failures.is_empty():
		print("PASS profile")
	quit(0 if failures.is_empty() else 1)


func check(passed: bool, message: String) -> void:
	if not passed:
		failures.append(message)
