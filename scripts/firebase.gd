# Signs in to Firebase and reads and writes profiles.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Node

const CONFIG_PATH := "res://firebase/firebase_config.json"
# Sign-ins last an hour; renew after 50 minutes.
const SIGN_IN_LIFETIME_MS := 50 * 60 * 1000

var api_key := ""
var database_url := ""
var sign_in_path := "user://sign_in.json"
var uid := ""
var id_token := ""
var signed_in_at := 0
var offline := false


func _ready() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	api_key = config["apiKey"]
	database_url = config["databaseURL"]
	for argument in OS.get_cmdline_user_args():
		# --profile=<name> makes a second window a different player.
		if argument.begins_with("--profile="):
			sign_in_path = "user://sign_in_%s.json" % argument.substr("--profile=".length()).validate_filename()
		# --offline skips Firebase.
		if argument == "--offline":
			offline = true


# Signs in as the saved player, or a new anonymous one.
func sign_in() -> bool:
	if id_token != "" and Time.get_ticks_msec() - signed_in_at < SIGN_IN_LIFETIME_MS:
		return true
	if offline:
		return false
	var response: Dictionary
	if FileAccess.file_exists(sign_in_path):
		var saved_token := FileAccess.get_file_as_string(sign_in_path)
		# Docs: https://firebase.google.com/docs/reference/rest/auth#section-refresh-token
		response = await send("https://securetoken.googleapis.com/v1/token?key=" + api_key, HTTPClient.METHOD_POST,
			"grant_type=refresh_token&refresh_token=" + saved_token.uri_encode(), "application/x-www-form-urlencoded")
		if response["ok"]:
			save_sign_in(response["data"]["user_id"], response["data"]["id_token"], response["data"]["refresh_token"])
			return true
	# Docs: https://firebase.google.com/docs/reference/rest/auth#section-sign-in-anonymously
	response = await send("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + api_key, HTTPClient.METHOD_POST,
		JSON.stringify({"returnSecureToken": true}))
	if not response["ok"]:
		return false
	save_sign_in(response["data"]["localId"], response["data"]["idToken"], response["data"]["refreshToken"])
	return true


func save_sign_in(new_uid: String, new_id_token: String, refresh_token: String) -> void:
	uid = new_uid
	id_token = new_id_token
	signed_in_at = Time.get_ticks_msec()
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_fileaccess.html and https://docs.godotengine.org/en/4.5/tutorials/io/data_paths.html
	var sign_in_file := FileAccess.open(sign_in_path, FileAccess.WRITE)
	sign_in_file.store_string(refresh_token)
	sign_in_file.close()


# Returns null if nothing is there or the read fails.
func read(path: String) -> Variant:
	if not await sign_in():
		return null
	var response := await send(database_link(path), HTTPClient.METHOD_GET)
	return response["data"] if response["ok"] else null


func write(path: String, value: Dictionary) -> bool:
	if not await sign_in():
		return false
	var response := await send(database_link(path), HTTPClient.METHOD_PUT, JSON.stringify(value))
	return response["ok"]


# Docs: https://firebase.google.com/docs/database/rest/start and https://firebase.google.com/docs/database/rest/auth
func database_link(path: String) -> String:
	return "%s/%s.json?auth=%s" % [database_url, path, id_token]


# Returns {ok, data}.
func send(url: String, method: int, body := "", content_type := "application/json") -> Dictionary:
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_httprequest.html#class-httprequest-method-request
	var request := HTTPRequest.new()
	request.timeout = 10.0
	add_child(request)
	request.request(url, ["Content-Type: " + content_type], method, body)
	var result: Array = await request.request_completed
	request.queue_free()
	var response_code: int = result[1]
	var data: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	return {"ok": result[0] == HTTPRequest.RESULT_SUCCESS and response_code == 200, "data": data}
