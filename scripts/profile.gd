# The player's ID, name and game counts, saved in Firebase.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Node

signal changed

const ID_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const ID_LENGTH := 6
const MAX_NAME_LENGTH := 14

var is_loaded := false
var is_online := false
var player_id := ""
var username := ""
var games_played := 0
var games_won := 0
var is_saving := false
var save_waiting := false


func _ready() -> void:
	player_id = make_player_id()
	load_profile()


func has_name() -> bool:
	return username != ""


# Blank names stay blank so callers can reject them.
static func clean_name(raw_name: String) -> String:
	return raw_name.strip_edges().substr(0, MAX_NAME_LENGTH)


func set_username(raw_name: String) -> bool:
	var new_name := clean_name(raw_name)
	if new_name == "":
		return false
	if new_name != username:
		username = new_name
		save_profile()
		changed.emit()
	return true


func record_game_played(won: bool) -> void:
	games_played += 1
	if won:
		games_won += 1
	save_profile()
	changed.emit()


func load_profile() -> void:
	is_online = await Firebase.sign_in()
	is_loaded = true
	if not is_online:
		changed.emit()
		return
	var saved_data: Variant = await Firebase.read("profiles/" + Firebase.uid)
	if saved_data is Dictionary:
		player_id = str(saved_data.get("player_id", player_id))
		username = clean_name(str(saved_data.get("username", "")))
		games_played = int(saved_data.get("games_played", 0))
		games_won = int(saved_data.get("games_won", 0))
	else:
		save_profile()
	changed.emit()


# One save at a time, so an older save can't overwrite a newer one.
func save_profile() -> void:
	if not is_online:
		return
	if is_saving:
		save_waiting = true
		return
	is_saving = true
	await Firebase.write("profiles/" + Firebase.uid, {
		"player_id": player_id,
		"username": username,
		"games_played": games_played,
		"games_won": games_won,
	})
	is_saving = false
	if save_waiting:
		save_waiting = false
		save_profile()


func make_player_id() -> String:
	var new_id := ""
	for i in ID_LENGTH:
		new_id += ID_CHARS[randi() % ID_CHARS.length()]
	return new_id
