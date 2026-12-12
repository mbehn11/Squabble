# Main menu. Shows the username and level bar at the top right and leads to creating or joining a room.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var name_label: Label = $PlayerCard/Box/NameLabel
@onready var xp_bar: ProgressBar = $PlayerCard/Box/XpBar
@onready var level_label: Label = $PlayerCard/Box/XpBar/LevelLabel
@onready var status_label: Label = $Margin/Content/StatusLabel


func _ready() -> void:
	# A name is required, so anyone without one picks it first.
	if Profile.is_ready and not Profile.has_name():
		get_tree().change_scene_to_file.call_deferred("res://scenes/login.tscn")
		return
	Profile.is_changing_name = false
	show_profile()
	Profile.changed.connect(show_profile)
	$PlayerCard.gui_input.connect(on_player_card_gui_input)


func _exit_tree() -> void:
	if Profile.changed.is_connected(show_profile):
		Profile.changed.disconnect(show_profile)


# The profile arrives a moment after start.
func show_profile() -> void:
	name_label.text = Profile.username
	xp_bar.max_value = 1.0
	xp_bar.value = Profile.level_progress()
	level_label.text = "LEVEL %d" % Profile.level()
	if Profile.is_loaded and not Profile.is_online:
		status_label.text = "No internet: progress won't be saved."


# Clicking the card in the corner opens the login screen to change the name.
func on_player_card_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Profile.is_changing_name = true
		get_tree().change_scene_to_file("res://scenes/login.tscn")


func on_create_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/create_room.tscn")


func on_join_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/join_room.tscn")


func on_profile_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/profile.tscn")


func on_quit_button_pressed() -> void:
	get_tree().quit()
