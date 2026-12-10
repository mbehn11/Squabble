# Shows the room name and both players. Only the host can start, and only once the second player is in.
# Generated with Claude Code (Claude Haiku 5.5)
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


# Generated with Claude Code (Claude Haiku 5.5)
func show_room() -> void:
	room_name_label.text = Net.room_name
	player_count_label.text = "Players %d / %d" % [Net.roster.size(), Net.MAX_PLAYERS]
	# Sorted by peer ID so the host (peer 1) is listed first in both windows.
	var peer_ids := Net.roster.keys()
	peer_ids.sort()
	var player_lines: PackedStringArray = []
	for peer_id in peer_ids:
		player_lines.append("%s  #%s" % [Net.roster[peer_id], Net.player_ids.get(peer_id, "??????")])
	player_list_label.text = "\n".join(player_lines)
	start_button.disabled = not (Net.is_host and Net.is_full())
	if not Net.is_host:
		status_label.text = "Waiting for the host to start."
	elif Net.is_full():
		status_label.text = "Both players are here."
	else:
		status_label.text = "Waiting for the second player..."


# Generated with Claude Code (Claude Haiku 5.5)
func on_room_closed(reason: String) -> void:
	status_label.text = reason
	start_button.disabled = true
	get_tree().create_timer(2.0).timeout.connect(go_to_main_menu)


func go_to_main_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func on_start_button_pressed() -> void:
	if Net.is_host and Net.is_full():
		Net.go_to_scene("res://scenes/guess_game.tscn")


func on_leave_button_pressed() -> void:
	Net.close()
	go_to_main_menu()
