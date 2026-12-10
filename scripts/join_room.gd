# Lists the rooms that are open on this computer or Wi-Fi. Pressing a room joins it.
# There are four fixed room slots; empty ones stay in place but are hidden, so nothing moves.
# Generated with Claude Code (Claude Haiku 5.5)
extends Control

var room_finder := RoomFinder.new()
var shown_rooms: Array = []

@onready var subtitle_label: Label = $Margin/Content/SubtitleLabel
@onready var room_buttons: Array[Node] = $Margin/Content/RoomsCard/Box.get_children()
@onready var status_label: Label = $Margin/Content/StatusLabel

# Generated with Claude Code (Claude Haiku 5.5)
func _ready() -> void:
	Net.joined_room.connect(on_joined_room)
	Net.connection_failed.connect(on_connection_failed)
	if not room_finder.start_listening():
		status_label.text = "Another window is already looking for rooms."
	show_rooms()


func _process(_delta: float) -> void:
	if room_finder.check_for_rooms():
		show_rooms()


func _exit_tree() -> void:
	room_finder.stop_listening()
	Net.joined_room.disconnect(on_joined_room)
	Net.connection_failed.disconnect(on_connection_failed)


# Generated with Claude Code (Claude Haiku 5.5)
func show_rooms() -> void:
	shown_rooms = room_finder.sorted_rooms()
	if shown_rooms.is_empty():
		subtitle_label.text = "Looking for rooms..."
	else:
		subtitle_label.text = "Pick a room to join."
	for slot in room_buttons.size():
		show_room_in_slot(room_buttons[slot], slot)


# An empty slot is made invisible instead of hidden, so the list never changes size.
# Generated with Claude Code (Claude Haiku 5.5)
func show_room_in_slot(button: Button, slot: int) -> void:
	if slot >= shown_rooms.size():
		button.text = ""
		button.disabled = true
		button.modulate.a = 0.0
		return
	var room: Dictionary = shown_rooms[slot]
	var is_full: bool = room["players"] >= Net.MAX_PLAYERS
	if is_full:
		button.text = "%s   Full" % room["name"]
	else:
		button.text = "%s   %d/%d" % [room["name"], room["players"], Net.MAX_PLAYERS]
	button.disabled = is_full
	button.modulate.a = 1.0


# Generated with Claude Code (Claude Haiku 5.5)
func on_room_button_pressed(slot: int) -> void:
	if slot >= shown_rooms.size():
		return
	status_label.text = "Joining %s..." % shown_rooms[slot]["name"]
	if Net.join_room(shown_rooms[slot]) != OK:
		status_label.text = "Could not join that room."


func on_joined_room() -> void:
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")


func on_connection_failed(reason: String) -> void:
	status_label.text = reason


func on_back_button_pressed() -> void:
	Net.close()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
