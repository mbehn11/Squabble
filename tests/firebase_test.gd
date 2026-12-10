# Live check of the Firebase profile saving. Needs internet.
# Saves a profile, reads it back, signs in again as the same player, checks another player's
# profile can't be read, then deletes the test player and its profile.
# Run: godot --headless --path . --script res://tests/firebase_test.gd -- --profile=firebase_test
# Generated with Claude Code (Claude Sonnet 5.5)
extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	run_checks()


func run_checks() -> void:
	await process_frame
	var firebase: Node = root.get_node("Firebase")
	var profile: Node = root.get_node("Profile")
	await wait_until(func(): return profile.is_loaded)
	check(profile.is_online, "signed in to Firebase")
	var first_uid: String = firebase.uid

	profile.set_username("Tester")
	profile.record_game_played(true)
	await create_timer(2.0).timeout
	var saved: Variant = await firebase.read("profiles/" + first_uid)
	check(saved is Dictionary and saved["username"] == "Tester" and int(saved["games_won"]) == 1, "the profile was saved and read back")

	firebase.id_token = ""
	await firebase.sign_in()
	check(firebase.uid == first_uid, "signing in again gives the same player")

	var other_profile: Dictionary = await firebase.send(firebase.database_link("profiles/someone_else"), HTTPClient.METHOD_GET)
	check(not other_profile["ok"], "another player's profile can't be read")

	await firebase.send(firebase.database_link("profiles/" + first_uid), HTTPClient.METHOD_DELETE)
	await firebase.send("https://identitytoolkit.googleapis.com/v1/accounts:delete?key=" + firebase.api_key,
		HTTPClient.METHOD_POST, JSON.stringify({"idToken": firebase.id_token}))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(firebase.sign_in_path))

	for message in failures:
		print("FAIL firebase: " + message)
	if failures.is_empty():
		print("PASS firebase")
	quit(0 if failures.is_empty() else 1)


func wait_until(condition: Callable) -> void:
	var seconds_waited := 0.0
	while not condition.call() and seconds_waited < 15.0:
		await create_timer(0.1).timeout
		seconds_waited += 0.1


func check(passed: bool, message: String) -> void:
	if not passed:
		failures.append(message)
