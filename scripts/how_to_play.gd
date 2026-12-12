# How to play screen: the rules in a few short lines.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
# To rewrite this yourself: add a Label for each entry in STEPS inside a VBoxContainer, and a Back button.
extends Control

# Each entry is a heading and one short line that fits on a single row. Edit this list to change the rules.
const STEPS := [
	["Pick", "A secret from 1 to 100."],
	["Guess", "Take turns guessing."],
	["Hints", "Too low or too high."],
	["Win", "First to find it wins."],
	["Teams", "With 4, it is 2 vs 2."],
]

@onready var rows: VBoxContainer = $Margin/Content/RulesCard/Rows


func _ready() -> void:
	for entry in STEPS:
		rows.add_child(make_label(entry[0], "HintLabel", 20, 28, 1))
		rows.add_child(make_label(entry[1], "", 26, 44, 1))
		rows.add_child(make_spacer())


func make_label(text: String, variation: String, font_size: int, height: int, lines: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(0, height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	if variation != "":
		label.theme_type_variation = variation
	return label


func make_spacer() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	return spacer


func on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")
