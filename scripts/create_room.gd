# Opens a named room and goes to the lobby.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var room_name_input: LineEdit = $Margin/Content/RoomNameInput
@onready var status_label: Label = $Margin/Content/StatusLabel
@onready var open_button: Button = $Margin/Content/OpenButton


func _ready() -> void:
	room_name_input.max_length = Net.MAX_ROOM_NAME_LENGTH
	room_name_input.grab_focus()
	room_name_input.text_submitted.connect(on_room_name_submitted)


func on_open_button_pressed() -> void:
	if Net.clean_room_name(room_name_input.text) == "":
		status_label.text = "Give your room a name."
		return
	open_button.disabled = true
	var error := Net.host_room(room_name_input.text)
	if error != OK:
		status_label.text = "Could not open a room. Is another window already hosting?"
		open_button.disabled = false
		return
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")


# Enter works like Open Room.
func on_room_name_submitted(_room_name: String) -> void:
	on_open_button_pressed()


func on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
