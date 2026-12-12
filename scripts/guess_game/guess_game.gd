# The guessing game for two teams (1v1 or 2v2). Each team has one secret number, picked by its captain.
# Players take turns guessing the other team's number, and the first correct guess wins for the whole team.
# The host holds both secrets and checks every turn.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

enum Phase { WAITING, PICKING, GUESSING, OVER }

const START_NUMBER := 50
const HISTORY_LINES := 8

var phase := Phase.WAITING
# players is the turn order, and team_of maps each player to team 0 or 1.
var players: Array[int] = []
var team_of := {}
var ready_players := {}
# secret_numbers is keyed by team, not by player.
var secret_numbers := {}
var turn_index := 0
var my_secret := 0
var dial_number := START_NUMBER
var my_guesses: PackedStringArray = []
var their_guesses: PackedStringArray = []

@onready var status_label: Label = $Margin/Content/StatusLabel
@onready var your_number_label: Label = $Margin/Content/YourNumberLabel
@onready var number_label: Label = $Margin/Content/NumberLabel
@onready var action_button: Button = $Margin/Content/ActionButton
@onready var my_guesses_label: Label = $Margin/Content/Histories/MyGuessesCard/Box/MyGuessesLabel
@onready var their_guesses_label: Label = $Margin/Content/Histories/TheirGuessesCard/Box/TheirGuessesLabel
@onready var result_panel: Control = $ResultPanel
@onready var result_title_label: Label = $ResultPanel/Center/Card/Box/RoundOverLabel
@onready var winner_label: Label = $ResultPanel/Center/Card/Box/WinnerLabel
@onready var secret_label: Label = $ResultPanel/Center/Card/Box/SecretLabel
@onready var xp_label: Label = $ResultPanel/Center/Card/Box/LevelLabel
@onready var xp_bar: ProgressBar = $ResultPanel/Center/Card/Box/XpBar
@onready var bar_level_label: Label = $ResultPanel/Center/Card/Box/XpBar/BarLevelLabel
@onready var level_up_label: Label = $ResultPanel/Center/Card/Box/LevelUpLabel
@onready var result_dim: ColorRect = $ResultPanel/Dim
@onready var result_card: Control = $ResultPanel/Center/Card
@onready var lobby_button: Button = $ResultPanel/Center/Card/Box/LobbyButton


func _ready() -> void:
	result_panel.visible = false
	lobby_button.disabled = not Net.is_host
	action_button.disabled = true
	number_label.text = str(dial_number)
	my_guesses_label.text = ""
	their_guesses_label.text = ""
	Net.roster_changed.connect(on_roster_changed)
	Net.room_closed.connect(on_room_closed)
	if not Net.is_in_room():
		status_label.text = "Open or join a room first."
		return
	if Net.is_host:
		ready_players[multiplayer.get_unique_id()] = true
		start_when_everyone_ready()
		status_label.text = "Waiting for the other players..."
	else:
		tell_host_ready.rpc_id(1)
		status_label.text = "Waiting for the host..."


func _exit_tree() -> void:
	Net.roster_changed.disconnect(on_roster_changed)
	Net.room_closed.disconnect(on_room_closed)


# Docs: https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html#remote-procedure-calls
@rpc("any_peer", "reliable")
func tell_host_ready() -> void:
	if Net.is_host:
		ready_players[multiplayer.get_remote_sender_id()] = true
		start_when_everyone_ready()


func start_when_everyone_ready() -> void:
	if phase != Phase.WAITING or not Net.is_host or not Net.can_start():
		return
	var peer_ids: Array[int] = []
	for peer_id in Net.roster.keys():
		peer_ids.append(int(peer_id))
	peer_ids.sort()
	for peer_id in peer_ids:
		if not ready_players.has(peer_id):
			return
	start_picking.rpc(peer_ids)


# Picking secret numbers

@rpc("authority", "reliable", "call_local")
func start_picking(peer_ids: Array) -> void:
	players.clear()
	team_of.clear()
	for peer_id in peer_ids:
		players.append(int(peer_id))
		team_of[int(peer_id)] = Net.team_of(int(peer_id))
	phase = Phase.PICKING
	action_button.text = "Lock In"
	your_number_label.text = team_prefix() + "Your number: not picked yet"
	if i_am_captain():
		action_button.disabled = false
		status_label.text = "Pick a number for %s to guess." % opponent_label()
	else:
		action_button.disabled = true
		your_number_label.text = team_prefix().trim_suffix(" · ")
		status_label.text = "%s picks your team's number." % name_of(captain_of(my_team()))


func lock_in_secret() -> void:
	my_secret = dial_number
	action_button.disabled = true
	your_number_label.text = team_prefix() + "Your number: %d" % my_secret
	status_label.text = "Waiting for %s to pick..." % opponent_label()
	if Net.is_host:
		store_secret(multiplayer.get_unique_id(), my_secret)
	else:
		send_secret.rpc_id(1, my_secret)


@rpc("any_peer", "reliable")
func send_secret(secret_number: int) -> void:
	if Net.is_host:
		store_secret(multiplayer.get_remote_sender_id(), secret_number)


# Host: only a team's captain sets its number. Once both teams have one, a random player goes first.
func store_secret(peer_id: int, secret_number: int) -> void:
	if phase != Phase.PICKING or not players.has(peer_id):
		return
	var team: int = team_of[peer_id]
	if captain_of(team) != peer_id or secret_numbers.has(team):
		return
	secret_numbers[team] = clampi(secret_number, 1, GuessRules.MAX_NUMBER)
	if secret_numbers.size() == 2:
		start_guessing.rpc(randi() % players.size())


# Taking turns

@rpc("authority", "reliable", "call_local")
func start_guessing(first_turn: int) -> void:
	phase = Phase.GUESSING
	turn_index = first_turn
	action_button.text = "Guess"
	show_turn()


func show_turn() -> void:
	var current: int = players[turn_index]
	var my_turn := current == multiplayer.get_unique_id()
	action_button.disabled = not my_turn
	if my_turn:
		status_label.text = "Your turn: guess %s's number." % opponent_label()
	elif team_of[current] == my_team():
		status_label.text = "%s is guessing for your team..." % name_of(current)
	else:
		status_label.text = "%s is guessing your number..." % name_of(current)


func send_guess_to_host() -> void:
	if Net.is_host:
		judge_guess(multiplayer.get_unique_id(), dial_number)
	else:
		send_guess.rpc_id(1, dial_number)


@rpc("any_peer", "reliable")
func send_guess(guess: int) -> void:
	if Net.is_host:
		judge_guess(multiplayer.get_remote_sender_id(), guess)


# Host only. A guess out of turn is ignored.
func judge_guess(peer_id: int, guess: int) -> void:
	var player_index := players.find(peer_id)
	if phase != Phase.GUESSING or player_index != turn_index:
		return
	guess = clampi(guess, 1, GuessRules.MAX_NUMBER)
	var team: int = team_of[peer_id]
	var hint := GuessRules.judge(guess, secret_numbers[1 - team])
	announce_guess.rpc(player_index, guess, int(hint))
	if hint == GuessRules.Hint.CORRECT:
		finish_game.rpc(team, secret_numbers[0], secret_numbers[1])


@rpc("authority", "reliable", "call_local")
func announce_guess(player_index: int, guess: int, hint: int) -> void:
	var line := "%d  %s" % [guess, GuessRules.hint_text(hint as GuessRules.Hint)]
	if team_of[players[player_index]] == my_team():
		my_guesses.append(line)
		my_guesses_label.text = last_lines(my_guesses)
	else:
		their_guesses.append(line)
		their_guesses_label.text = last_lines(their_guesses)
	if hint != GuessRules.Hint.CORRECT:
		turn_index = (player_index + 1) % players.size()
		show_turn()


func last_lines(lines: PackedStringArray) -> String:
	return "\n".join(lines.slice(maxi(lines.size() - HISTORY_LINES, 0)))


# Ending the game

@rpc("authority", "reliable", "call_local")
func finish_game(winning_team: int, team_0_secret: int, team_1_secret: int) -> void:
	# Never count a game twice.
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	action_button.disabled = true
	var won := my_team() == winning_team
	var xp_before := Profile.xp
	Profile.record_game_played(won)
	var secrets := [team_0_secret, team_1_secret]
	var is_one_v_one := players.size() == 2
	if won:
		result_title_label.text = "You win!"
		winner_label.text = "You found their number." if is_one_v_one else "Your team found it."
	else:
		result_title_label.text = "You lose"
		winner_label.text = "They found your number." if is_one_v_one else "The other team found it."
	secret_label.text = "Yours: %d   ·   Theirs: %d" % [secrets[my_team()], secrets[1 - my_team()]]
	show_result_popup(won, xp_before)


# The result popup
# Docs: https://docs.godotengine.org/en/4.5/classes/class_tween.html

# Win and lose get different colors. The popup scales in, the title pops, then the XP counts up.
func show_result_popup(won: bool, xp_before: int) -> void:
	var title_color := Color(1, 0.87, 0.35) if won else Color(0.95, 0.45, 0.45)
	result_title_label.add_theme_color_override("font_color", title_color)
	xp_label.text = "+0 XP"
	xp_bar.value = Profile.progress_for(xp_before)
	bar_level_label.text = "LEVEL %d" % Profile.level_for(xp_before)
	level_up_label.modulate.a = 0.0
	result_panel.visible = true
	# Scale around the middle of the card.
	result_card.pivot_offset = result_card.size / 2.0
	result_card.scale = Vector2(0.6, 0.6)
	result_card.modulate.a = 0.0
	result_dim.modulate.a = 0.0
	result_title_label.pivot_offset = result_title_label.size / 2.0
	var intro := create_tween().set_parallel(true)
	intro.tween_property(result_dim, "modulate:a", 1.0, 0.25)
	intro.tween_property(result_card, "modulate:a", 1.0, 0.25)
	intro.tween_property(result_card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await intro.finished
	await pop(result_title_label, 1.3 if won else 1.1)
	if is_inside_tree():
		animate_xp(xp_before, Profile.xp)


# Makes a control grow a little and settle back.
func pop(node: Control, amount: float) -> void:
	node.pivot_offset = node.size / 2.0
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2(amount, amount), 0.12)
	tween.tween_property(node, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tween.finished


# Counts XP from the old to the new amount. The bar fills and rolls over when the level goes up.
func animate_xp(from_xp: int, to_xp: int) -> void:
	var shown_level := Profile.level_for(from_xp)
	var tween := create_tween()
	tween.tween_method(func(current_xp: float) -> void:
		xp_label.text = "+%d XP" % int(round(current_xp - from_xp))
		xp_bar.value = Profile.progress_for(current_xp)
		var level_now := Profile.level_for(current_xp)
		bar_level_label.text = "LEVEL %d" % level_now
		if level_now > shown_level:
			shown_level = level_now
			flash_level_up(),
		float(from_xp), float(to_xp), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	xp_label.text = "+%d XP" % (to_xp - from_xp)


# The extra label stays in the layout and only fades, so the card never changes size.
func flash_level_up() -> void:
	level_up_label.modulate.a = 1.0
	pop(level_up_label, 1.4)
	pop(xp_bar, 1.08)


# Disconnects

# Someone left mid-game, so the host sends everyone back to the lobby.
func on_roster_changed() -> void:
	if players.is_empty() or Net.roster.size() >= players.size() or phase == Phase.OVER:
		return
	phase = Phase.OVER
	action_button.disabled = true
	status_label.text = "A player left."
	if Net.is_host:
		get_tree().create_timer(2.0).timeout.connect(go_to_lobby_everywhere)


func on_room_closed(reason: String) -> void:
	phase = Phase.OVER
	action_button.disabled = true
	status_label.text = reason
	get_tree().create_timer(2.0).timeout.connect(go_to_main_menu)


func go_to_lobby_everywhere() -> void:
	if is_inside_tree():
		Net.go_to_scene("res://scenes/lobby.tscn")


func go_to_main_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func name_of(peer_id: int) -> String:
	return str(Net.roster.get(peer_id, "A player"))


# 1v1 only: the one other player.
func opponent_name() -> String:
	for peer_id in players:
		if peer_id != multiplayer.get_unique_id():
			return name_of(peer_id)
	return "the other player"


# A name in 1v1, or "the other team" in 2v2.
func opponent_label() -> String:
	if players.size() <= 2:
		return opponent_name()
	return "the other team"


func my_team() -> int:
	return team_of.get(multiplayer.get_unique_id(), 0)


# The captain is the first player on the team, so the host captains team 0.
func captain_of(team: int) -> int:
	for peer_id in players:
		if team_of[peer_id] == team:
			return peer_id
	return 0


func i_am_captain() -> bool:
	return captain_of(my_team()) == multiplayer.get_unique_id()


# "Team A · " in 2v2, and nothing in 1v1.
func team_prefix() -> String:
	if players.size() <= 2:
		return ""
	return "Team %s · " % "AB"[my_team()]


# Buttons

func change_dial(amount: int) -> void:
	# Docs: https://docs.godotengine.org/en/4.5/classes/class_@globalscope.html#class-globalscope-method-clampi
	dial_number = clampi(dial_number + amount, 1, GuessRules.MAX_NUMBER)
	number_label.text = str(dial_number)


func on_action_button_pressed() -> void:
	if phase == Phase.PICKING:
		lock_in_secret()
	elif phase == Phase.GUESSING:
		send_guess_to_host()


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
