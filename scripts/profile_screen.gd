# Shows the player's name, ID, level and game counts.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
# To rewrite this yourself: grab the labels with @onready, fill them from Profile in one function, and call it again when Profile.changed fires.
extends Control

@onready var name_label: Label = $Margin/Content/NameCard/Box/NameLabel
@onready var id_label: Label = $Margin/Content/NameCard/Box/IdLabel
@onready var games_label: Label = $Margin/Content/StatsCard/Box/GamesLabel
@onready var level_label: Label = $Margin/Content/LevelCard/Box/LevelLabel
@onready var xp_bar: ProgressBar = $Margin/Content/LevelCard/Box/XpBar
@onready var xp_label: Label = $Margin/Content/LevelCard/Box/ComingSoonLabel
@onready var status_label: Label = $Margin/Content/StatusLabel


func _ready() -> void:
	show_stats()
	Profile.changed.connect(show_stats)


func _exit_tree() -> void:
	Profile.changed.disconnect(show_stats)


func show_stats() -> void:
	if Profile.has_name():
		name_label.text = Profile.username
	else:
		name_label.text = "No name yet"
	id_label.text = "ID #%s" % Profile.player_id
	games_label.text = "Played %d  ·  Won %d" % [Profile.games_played, Profile.games_won]
	level_label.text = "Level %d" % Profile.level()
	xp_bar.max_value = 1.0
	xp_bar.value = Profile.level_progress()
	xp_label.text = "%d / %d XP" % [Profile.xp, Profile.xp_for_next_level()]
	if Profile.is_loaded and not Profile.is_online:
		status_label.text = "No internet, so nothing is saved."


func on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
