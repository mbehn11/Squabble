# The player's unique username, ID, game counts and XP, saved in Firebase.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Node

signal changed
# Sent once load_profile has finished, online or not.
signal loaded

const ID_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const ID_LENGTH := 6
const MIN_NAME_LENGTH := 3
const MAX_NAME_LENGTH := 14
# XP: a game gives XP_PER_GAME, a win adds XP_PER_WIN. Level L starts at XP_STEP * (L - 1)^2.
const XP_PER_GAME := 10
const XP_PER_WIN := 25
const XP_STEP := 50
const NAME_CHARS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"

enum Claim { OK, TAKEN, FAILED }

var is_loaded := false
# is_ready: load_profile has finished, so the saved username is known.
var is_ready := false
var is_online := false
# True while the login screen is being used to change an existing name.
var is_changing_name := false
# Shown on the login screen, for example when a saved name turned out to be taken.
var login_notice := ""
# player_id: the short code shown to players. It is not the Firebase uid.
var player_id := ""
var username := ""
var games_played := 0
var games_won := 0
var xp := 0
# XP from the last finished game, shown on the result screen.
var last_xp_gain := 0
var is_saving := false
var save_waiting := false


# Runs when the game starts, since Profile is an autoload.
func _ready() -> void:
	player_id = make_player_id()
	load_profile()


func has_name() -> bool:
	return username != ""


func wait_until_loaded() -> void:
	if not is_ready:
		await loaded


# Blank names stay blank so callers can reject them.
static func clean_name(raw_name: String) -> String:
	return raw_name.strip_edges().substr(0, MAX_NAME_LENGTH)


# Returns "" if the name is allowed, or a message saying what is wrong.
static func username_problem(raw_name: String) -> String:
	var new_name := clean_name(raw_name)
	if new_name.length() < MIN_NAME_LENGTH:
		return "Use at least %d characters." % MIN_NAME_LENGTH
	for character in new_name:
		if not NAME_CHARS.contains(character):
			return "Use only letters, numbers, _ and -."
	return ""


# "Ana" and "ana" are the same name, so claims are stored in lowercase.
static func username_key(raw_name: String) -> String:
	return clean_name(raw_name).to_lower()


# Picks a username nobody else has. Returns "" on success, or a message for the player.
func claim_username(raw_name: String) -> String:
	var problem := username_problem(raw_name)
	if problem != "":
		return problem
	var new_name := clean_name(raw_name)
	# No internet means no way to check, so the name is checked the next time we connect.
	if not is_online:
		apply_username(new_name)
		return ""
	match await try_claim(new_name):
		Claim.TAKEN:
			return "That name is taken. Try another."
		Claim.FAILED:
			return "Could not check the name. Try again."
	var old_key := username_key(username)
	apply_username(new_name)
	# Give the old name back so someone else can use it. The rules only allow deleting our own claim.
	if old_key != "" and old_key != username_key(new_name):
		await Firebase.write("usernames/" + old_key, null)
	return ""


func apply_username(new_name: String) -> void:
	username = new_name
	save_profile()
	changed.emit()


# Writes usernames/<name> = our uid. The database rules refuse the write if the name already exists,
# so two players can never claim the same name, even at the same moment.
func try_claim(new_name: String) -> Claim:
	var path := "usernames/" + username_key(new_name)
	if await Firebase.write(path, Firebase.uid):
		return Claim.OK
	var owner: Variant = await Firebase.read(path)
	if owner == Firebase.uid:
		return Claim.OK
	if owner is String:
		return Claim.TAKEN
	return Claim.FAILED


# Makes sure a saved name really belongs to us. Older profiles never claimed theirs.
func reconcile_username() -> void:
	if username_problem(username) != "":
		login_notice = "Pick a new username (3 to 14 letters, numbers, _ or -)."
		username = ""
		save_profile()
		return
	if await try_claim(username) == Claim.TAKEN:
		login_notice = "The name %s was taken. Pick another." % username
		username = ""
		save_profile()


# Called by the game when it ends.
func record_game_played(won: bool) -> void:
	games_played += 1
	last_xp_gain = XP_PER_GAME
	if won:
		games_won += 1
		last_xp_gain += XP_PER_WIN
	xp += last_xp_gain
	save_profile()
	changed.emit()


# The level counts up as XP grows: 0 XP is level 1, 50 is level 2, 200 is level 3.
func level() -> int:
	return level_for(xp)


func xp_at_level_start() -> int:
	return level_start_xp(level())


func xp_for_next_level() -> int:
	return level_start_xp(level() + 1)


# 0.0 to 1.0, for the progress bar.
func level_progress() -> float:
	return progress_for(xp)


# Static versions take any XP amount, so the result screen can animate from old to new XP.
static func level_for(total_xp: float) -> int:
	return 1 + int(floor(sqrt(total_xp / XP_STEP)))


static func level_start_xp(for_level: int) -> int:
	return XP_STEP * (for_level - 1) * (for_level - 1)


static func progress_for(total_xp: float) -> float:
	var start := level_start_xp(level_for(total_xp))
	var next := level_start_xp(level_for(total_xp) + 1)
	return (total_xp - start) / float(next - start)


# Signs in first to get the uid, then loads profiles/<uid> or makes a new profile.
func load_profile() -> void:
	is_online = await Firebase.sign_in()
	is_loaded = true
	if not is_online:
		finish_loading()
		return
	var saved_data: Variant = await Firebase.read("profiles/" + Firebase.uid)
	if saved_data is Dictionary:
		player_id = str(saved_data.get("player_id", player_id))
		username = clean_name(str(saved_data.get("username", "")))
		games_played = int(saved_data.get("games_played", 0))
		games_won = int(saved_data.get("games_won", 0))
		xp = int(saved_data.get("xp", 0))
	else:
		save_profile()
	if username != "":
		await reconcile_username()
	finish_loading()


func finish_loading() -> void:
	is_ready = true
	loaded.emit()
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
		"xp": xp,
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
