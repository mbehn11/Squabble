# The title screen shown when the game opens. PLAY goes to the main menu.
# Generated with Claude Code (Claude Sonnet 5.5)
extends Control


func _ready() -> void:
	$Margin/Content/PlayButton.grab_focus()


func on_play_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
