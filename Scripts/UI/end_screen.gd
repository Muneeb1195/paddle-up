extends Control

class_name EndScreen

@onready var home_button: Button = $Panel/MarginContainer/MainVBox/HBoxContainer/HomeButton
@onready var restart_button: Button = $Panel/MarginContainer/MainVBox/HBoxContainer/BackButton
@onready var game_over_label: Label = $Panel/MarginContainer/MainVBox/GameOver
@onready var lose_text: Label = $Panel/MarginContainer/MainVBox/LoseText
@onready var score_input_box: VBoxContainer = $Panel/MarginContainer/MainVBox/ScoreInputBox
@onready var line_edit: LineEdit = $Panel/MarginContainer/MainVBox/ScoreInputBox/LineEdit
@onready var save_button: Button = $Panel/MarginContainer/MainVBox/ScoreInputBox/SaveButton
@onready var save_manager : SaveManagerApi = SaveManager
@onready var fade : Fader = Fade

var is_win : bool = false
var allow_name_entry : bool = false
var game_kind : int = SaveManager.GameKind.PONG
var score : int = 0
var name_suffix : String = ""
var score_label_text : String = ""

func _ready() -> void:
	game_over_label.text = "You Won!" if is_win else "Game Over"
	var show_entry : bool = allow_name_entry or is_win
	score_input_box.visible = show_entry
	if not score_label_text.is_empty():
		var summary : String = score_label_text
		if show_entry and save_manager.is_high_score(game_kind as SaveManager.GameKind, score):
			summary += "\nNew High Score!"
		lose_text.text = summary
		lose_text.visible = true
	else:
		lose_text.visible = not is_win
	home_button.pressed.connect(_on_home_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	ButtonTweenHelper.bind_subtree(self)

func _on_home_pressed() -> void:
	home_button.disabled = true
	restart_button.disabled = true
	if line_edit.is_inside_tree() and line_edit.has_focus():
		line_edit.release_focus()
	fade._change_scene(fade.main_menu)

func _on_restart_pressed() -> void:
	home_button.disabled = true
	restart_button.disabled = true
	if line_edit.is_inside_tree() and line_edit.has_focus():
		line_edit.release_focus()
	fade._unpause_game()
	get_tree().reload_current_scene()

func _on_save_button_pressed() -> void:
	_on_line_edit_text_submitted(line_edit.text)

func _on_line_edit_text_submitted(new_text: String) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	var player_name : String = new_text.strip_edges().to_upper()
	if player_name.is_empty():
		return
	save_manager.add_high_score(game_kind as SaveManager.GameKind, player_name + name_suffix, score)
	line_edit.text = player_name
	line_edit.editable = false
	if line_edit.has_focus():
		line_edit.release_focus()
	save_button.disabled = true
	save_button.text = "Saved!"
