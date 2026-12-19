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
@onready var audio_manager : Audio = AudioManager
@onready var global : Globals = Global
@onready var ad_manager : AdManagerApi = AdManager

var is_win : bool = false
var allow_name_entry : bool = false
var game_kind : int = SaveManager.GameKind.PONG
var score : int = 0
var name_suffix : String = ""
var score_label_text : String = ""
var _coins_earned : int = 0
var _double_coins_btn : Button = null

func _ready() -> void:
	ad_manager.record_match_completed()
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
	lose_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lose_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_append_progression_summary()
	home_button.pressed.connect(_on_home_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	ButtonTweenHelper.bind_subtree(self)

func _append_progression_summary() -> void:
	var summary : Dictionary = ProgressionManager.last_match_summary
	if summary.is_empty():
		return
	ProgressionManager.last_match_summary = {}
	_coins_earned = int(summary.get("coins_earned", 0))
	var parts : Array[String] = [
		"+%d XP" % int(summary.get("xp_earned", 0)),
		"+%d Coins" % _coins_earned,
	]
	var leveled_up : bool = bool(summary.get("leveled_up", false))
	if leveled_up:
		parts.append("Level Up!")
		audio_manager.play_level_up()
		global.vibrate(25, 0.5)
		_show_level_up_banner()
	var done_quests : Array = summary.get("completed_quests", []) as Array
	if not done_quests.is_empty():
		parts.append("%d Quest(s) Done!" % done_quests.size())
	var medal : String = str(summary.get("medal", ""))
	if not medal.is_empty():
		parts.append("Daily %s Medal!" % medal.capitalize())
	var line : String = "\n".join(parts)
	if lose_text.visible and not lose_text.text.is_empty():
		lose_text.text += "\n" + line
	else:
		lose_text.text = line
		lose_text.visible = true
	if _coins_earned > 0 and ad_manager.is_rewarded_ready():
		_add_double_coins_button()

func _add_double_coins_button() -> void:
	_double_coins_btn = Button.new()
	_double_coins_btn.text = "2x Coins (+%d)" % _coins_earned
	_double_coins_btn.custom_minimum_size = Vector2(0, 88)
	_double_coins_btn.add_theme_font_size_override("font_size", 34)
	_double_coins_btn.pressed.connect(_on_double_coins_pressed)
	var main_vbox : VBoxContainer = $Panel/MarginContainer/MainVBox
	var hbox : HBoxContainer = $Panel/MarginContainer/MainVBox/HBoxContainer
	main_vbox.add_child(_double_coins_btn)
	main_vbox.move_child(_double_coins_btn, hbox.get_index())

func _on_double_coins_pressed() -> void:
	if _double_coins_btn == null or _coins_earned <= 0:
		return
	_double_coins_btn.disabled = true
	var bonus : int = _coins_earned
	var shown : bool = ad_manager.show_rewarded(
		AdConfig.RewardPlacement.DOUBLE_MATCH_COINS,
		func() -> void:
			ProgressionManager.add_coins(bonus)
			audio_manager.play_bonus()
			if is_instance_valid(_double_coins_btn):
				_double_coins_btn.text = "Claimed! (+%d)" % bonus
				_double_coins_btn.disabled = true
	)
	if not shown and is_instance_valid(_double_coins_btn):
		_double_coins_btn.disabled = false

func _show_level_up_banner() -> void:
	var banner : Label = Label.new()
	banner.text = "LEVEL UP! (+30 Coins)"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 40)
	banner.modulate = global._choose_color()
	var main_vbox : VBoxContainer = $Panel/MarginContainer/MainVBox
	main_vbox.add_child(banner)
	main_vbox.move_child(banner, 0)
	banner.pivot_offset = Vector2(200.0, 24.0)
	banner.scale = Vector2(0.5, 0.5)
	var tween : Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(banner, "scale", Vector2.ONE, 0.35)

func _on_home_pressed() -> void:
	home_button.disabled = true
	restart_button.disabled = true
	if line_edit.is_inside_tree() and line_edit.has_focus():
		line_edit.release_focus()
	ad_manager.try_show_interstitial(func() -> void:
		fade._change_scene(fade.main_menu)
	)

func _on_restart_pressed() -> void:
	home_button.disabled = true
	restart_button.disabled = true
	if line_edit.is_inside_tree() and line_edit.has_focus():
		line_edit.release_focus()
	ad_manager.try_show_interstitial(func() -> void:
		fade._unpause_game()
		get_tree().reload_current_scene()
	)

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
