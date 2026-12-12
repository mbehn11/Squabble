# Main menu. Shows the username and level bar at the top right and leads to creating or joining a room.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var name_label: Label = $Margin/Content/Header/PlayerCard/Box/NameLabel
@onready var xp_bar: ProgressBar = $Margin/Content/Header/PlayerCard/Box/XpBar
@onready var level_label: Label = $Margin/Content/Header/PlayerCard/Box/XpBar/LevelLabel
@onready var status_label: Label = $Margin/Content/StatusLabel


func _ready() -> void:
	# A name is required, so anyone without one picks it first.
	if Profile.is_ready and not Profile.has_name():
		get_tree().change_scene_to_file.call_deferred("res://scenes/login.tscn")
		return
	show_profile()
	Profile.changed.connect(show_profile)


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


func on_create_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/create_room.tscn")


func on_join_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/join_room.tscn")


func on_profile_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/profile.tscn")


func on_quit_button_pressed() -> void:
	get_tree().quit()
