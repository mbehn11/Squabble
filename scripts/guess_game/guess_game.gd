# The two-player guessing game. The host keeps the secret number and judges every guess,
# and both windows show the same history. The round ends on a correct guess or after eight guesses.
# Generated with Claude Code (Claude Haiku 5.5)
extends Control

const START_NUMBER := 50

var secret_number := 0
var ready_players := {}
var players: Array[int] = []
var round_started := false
var round_over := false
var guesses_used := 0
var dial_number := START_NUMBER

@onready var status_label: Label = $Margin/Content/StatusLabel
@onready var number_label: Label = $Margin/Content/NumberLabel
@onready var history_label: Label = $Margin/Content/HistoryCard/HistoryLabel
@onready var guess_button: Button = $Margin/Content/GuessButton
@onready var result_panel: Control = $ResultPanel
@onready var winner_label: Label = $ResultPanel/Center/Card/Box/WinnerLabel
@onready var secret_label: Label = $ResultPanel/Center/Card/Box/SecretLabel
@onready var lobby_button: Button = $ResultPanel/Center/Card/Box/LobbyButton


func _ready() -> void:
	result_panel.visible = false
	lobby_button.disabled = not Net.is_host
	guess_button.disabled = true
	number_label.text = str(dial_number)
	history_label.text = ""
	Net.roster_changed.connect(on_roster_changed)
	Net.room_closed.connect(on_room_closed)
	if not Net.is_in_room():
		status_label.text = "Open or join a room first."
		return
	if Net.is_host:
		ready_players[multiplayer.get_unique_id()] = true
		start_when_both_ready()
		status_label.text = "Waiting for the other player..."
	else:
		tell_host_ready.rpc_id(1)
		status_label.text = "Waiting for the host..."


func _exit_tree() -> void:
	Net.roster_changed.disconnect(on_roster_changed)
	Net.room_closed.disconnect(on_room_closed)


# Starting a round

@rpc("any_peer", "reliable")
func tell_host_ready() -> void:
	if Net.is_host:
		ready_players[multiplayer.get_remote_sender_id()] = true
		start_when_both_ready()


# Host only: once both windows have loaded this screen, pick the secret and start.
# The secret number stays on the host.
func start_when_both_ready() -> void:
	if round_started or not Net.is_host or not Net.is_full():
		return
	var peer_ids: Array[int] = []
	for peer_id in Net.roster.keys():
		peer_ids.append(int(peer_id))
	peer_ids.sort()
	for peer_id in peer_ids:
		if not ready_players.has(peer_id):
			return
	secret_number = GuessRules.secret_from_seed(randi())
	start_round.rpc(peer_ids)


@rpc("authority", "reliable", "call_local")
func start_round(peer_ids: Array) -> void:
	players.clear()
	for peer_id in peer_ids:
		players.append(int(peer_id))
	round_started = true
	round_over = false
	guesses_used = 0
	history_label.text = ""
	guess_button.disabled = false
	status_label.text = "Guess a number from 1 to %d." % GuessRules.MAX_NUMBER


# Guessing

func change_dial(amount: int) -> void:
	dial_number = clampi(dial_number + amount, 1, GuessRules.MAX_NUMBER)
	number_label.text = str(dial_number)


func on_guess_button_pressed() -> void:
	if not round_started or round_over:
		return
	if Net.is_host:
		judge_guess(multiplayer.get_unique_id(), dial_number)
	else:
		send_guess.rpc_id(1, dial_number)


@rpc("any_peer", "reliable")
func send_guess(guess: int) -> void:
	if Net.is_host:
		judge_guess(multiplayer.get_remote_sender_id(), guess)


# Host only: judges the guess, tells both windows, and ends the round if needed.
func judge_guess(peer_id: int, guess: int) -> void:
	if round_over or not round_started:
		return
	var player_index := players.find(peer_id)
	if player_index < 0:
		return
	guess = clampi(guess, 1, GuessRules.MAX_NUMBER)
	var hint := GuessRules.judge(guess, secret_number)
	announce_guess.rpc(player_index, guess, int(hint))
	if hint == GuessRules.Hint.CORRECT:
		finish_round.rpc(player_index, secret_number)
	elif guesses_used >= GuessRules.MAX_GUESSES:
		finish_round.rpc(-1, secret_number)


@rpc("authority", "reliable", "call_local")
func announce_guess(player_index: int, guess: int, hint: int) -> void:
	guesses_used += 1
	var line := "%s guessed %d: %s" % [player_name(player_index), guess, GuessRules.hint_text(hint as GuessRules.Hint)]
	if history_label.text == "":
		history_label.text = line
	else:
		history_label.text += "\n" + line
	status_label.text = "%d of %d guesses used." % [guesses_used, GuessRules.MAX_GUESSES]


# Ending the round. winner_index is -1 when nobody guessed the number.
@rpc("authority", "reliable", "call_local")
func finish_round(winner_index: int, revealed_number: int) -> void:
	# A second finish message must not count the game twice.
	if round_over:
		return
	round_over = true
	guess_button.disabled = true
	var my_index := players.find(multiplayer.get_unique_id())
	var won := my_index >= 0 and my_index == winner_index
	Profile.record_game_played(won)
	if winner_index < 0:
		winner_label.text = "Nobody found it."
	elif won:
		winner_label.text = "You found it!"
	else:
		winner_label.text = "%s found it first." % player_name(winner_index)
	secret_label.text = "The number was %d." % revealed_number
	result_panel.visible = true


# Disconnects

# Host: the other player left, so go back to the lobby to wait for someone new.
func on_roster_changed() -> void:
	if Net.is_host and not Net.is_full() and not round_over:
		round_over = true
		guess_button.disabled = true
		status_label.text = "The other player left."
		get_tree().create_timer(2.0).timeout.connect(go_to_lobby)


# Guest: the host left, so the room is gone.
func on_room_closed(reason: String) -> void:
	round_over = true
	guess_button.disabled = true
	status_label.text = reason
	get_tree().create_timer(2.0).timeout.connect(go_to_main_menu)


func go_to_lobby() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")


func go_to_main_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func player_name(player_index: int) -> String:
	if player_index < 0 or player_index >= players.size():
		return "?"
	return str(Net.roster.get(players[player_index], "?"))


# Buttons

func on_minus_10_button_pressed() -> void:
	change_dial(-10)


func on_minus_1_button_pressed() -> void:
	change_dial(-1)


func on_plus_1_button_pressed() -> void:
	change_dial(1)


func on_plus_10_button_pressed() -> void:
	change_dial(10)


func on_leave_button_pressed() -> void:
	Net.close()
	go_to_main_menu()


func on_lobby_button_pressed() -> void:
	Net.go_to_scene("res://scenes/lobby.tscn")


func on_menu_button_pressed() -> void:
	Net.close()
	go_to_main_menu()
