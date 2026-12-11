# Shows the room and players. Only the host can start, with 2 players (1v1) or 4 (2v2).
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var status_label: Label = $Margin/Content/StatusLabel
@onready var room_name_label: Label = $Margin/Content/RoomCard/Box/RoomNameLabel
@onready var player_count_label: Label = $Margin/Content/RoomCard/Box/PlayerCountLabel
@onready var player_list_label: Label = $Margin/Content/RosterCard/Box/PlayerListLabel
@onready var start_button: Button = $Margin/Content/StartButton


func _ready() -> void:
	Net.roster_changed.connect(show_room)
	Net.room_closed.connect(on_room_closed)
	show_room()


func _exit_tree() -> void:
	Net.roster_changed.disconnect(show_room)
	Net.room_closed.disconnect(on_room_closed)


func show_room() -> void:
	room_name_label.text = Net.room_name
	player_count_label.text = "Players %d / %d" % [Net.roster.size(), Net.MAX_PLAYERS]
	# Host (peer 1) is listed first.
	var peer_ids := Net.roster.keys()
	peer_ids.sort()
	var player_lines: PackedStringArray = []
	for peer_id in peer_ids:
		var line := "%s  #%s" % [Net.roster[peer_id], Net.player_ids.get(peer_id, "??????")]
		# Teams are only final once all four are in.
		if Net.roster.size() == 4:
			line = "%s  %s" % ["AB"[Net.team_of(int(peer_id))], line]
		player_lines.append(line)
	player_list_label.text = "\n".join(player_lines)
	start_button.disabled = not (Net.is_host and Net.can_start())
	if not Net.is_host:
		status_label.text = "Waiting for the host to start."
	elif Net.roster.size() == 2:
		status_label.text = "Ready for 1 vs 1, or add 2 more."
	elif Net.roster.size() == 4:
		status_label.text = "Ready for 2 vs 2."
	else:
		status_label.text = "Waiting for players. Start with 2 or 4."


func on_room_closed(reason: String) -> void:
	status_label.text = reason
	start_button.disabled = true
	get_tree().create_timer(2.0).timeout.connect(go_to_main_menu)


func go_to_main_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func on_start_button_pressed() -> void:
	if Net.is_host and Net.can_start():
		Net.go_to_scene("res://scenes/guess_game.tscn")


func on_leave_button_pressed() -> void:
	Net.close()
	go_to_main_menu()
