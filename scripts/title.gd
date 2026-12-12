# Title screen.
extends Control

@onready var play_button: Button = $Margin/Content/PlayButton


func _ready() -> void:
	play_button.grab_focus()


# New players pick a username first. Players with a saved name go straight to the menu.
func on_play_button_pressed() -> void:
	play_button.disabled = true
	await Profile.wait_until_loaded()
	if not is_inside_tree():
		return
	if Profile.has_name():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/login.tscn")


func on_how_to_play_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/how_to_play.tscn")
