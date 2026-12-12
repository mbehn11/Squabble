# Login screen. The player picks a username that nobody else has.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
extends Control

@onready var name_input: LineEdit = $Margin/Content/NameInput
@onready var continue_button: Button = $Margin/Content/ContinueButton
@onready var back_button: Button = $Margin/Content/BackButton
@onready var status_label: Label = $Margin/Content/StatusLabel


func _ready() -> void:
	name_input.max_length = Profile.MAX_NAME_LENGTH
	status_label.text = Profile.login_notice
	Profile.login_notice = ""
	if status_label.text == "" and Profile.is_loaded and not Profile.is_online:
		status_label.text = "No internet. This name lasts until you close the game."
	if Profile.is_changing_name:
		$Margin/Content/TitleLabel.text = "NEW NAME"
		$Margin/Content/SubtitleLabel.text = "Choose a different username"
		name_input.text = Profile.username
		name_input.select_all()
	name_input.grab_focus()


func on_continue_button_pressed() -> void:
	if continue_button.disabled:
		return
	continue_button.disabled = true
	back_button.disabled = true
	status_label.text = "Checking the name..."
	var problem := await Profile.claim_username(name_input.text)
	if not is_inside_tree():
		return
	if problem == "":
		Profile.is_changing_name = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return
	status_label.text = problem
	continue_button.disabled = false
	back_button.disabled = false
	name_input.grab_focus()


# Pressing Enter does the same as the button.
func on_name_submitted(_new_text: String) -> void:
	on_continue_button_pressed()


func on_back_button_pressed() -> void:
	if Profile.is_changing_name:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
