# Main menu. A name is required before creating or joining a room.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var name_input: LineEdit = $Margin/Content/NameInput
@onready var status_label: Label = $Margin/Content/StatusLabel


func _ready() -> void:
	name_input.max_length = Profile.MAX_NAME_LENGTH
	show_profile()
	Profile.changed.connect(show_profile)


func _exit_tree() -> void:
	Profile.changed.disconnect(show_profile)


# The profile arrives a moment after start.
func show_profile() -> void:
	if name_input.text == "":
		name_input.text = Profile.username
	if Profile.is_loaded and not Profile.is_online:
		status_label.text = "No internet: progress won't be saved."


func save_name() -> bool:
	if Profile.set_username(name_input.text):
		return true
	status_label.text = "Enter your name first."
	name_input.grab_focus()
	return false


func on_create_button_pressed() -> void:
	if save_name():
		get_tree().change_scene_to_file("res://scenes/create_room.tscn")


func on_join_button_pressed() -> void:
	if save_name():
		get_tree().change_scene_to_file("res://scenes/join_room.tscn")


func on_profile_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/profile.tscn")


func on_quit_button_pressed() -> void:
	get_tree().quit()
