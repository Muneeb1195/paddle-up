extends Control

class_name HighScores

@onready var v_box: VBoxContainer = $Panel/MarginContainer/MainVBox/VBoxContainer
@onready var back_button: Button = $Panel/MarginContainer/MainVBox/BackButton
@onready var save_manager : SaveManagerApi = SaveManager
@onready var global : Globals = Global
@onready var pong: Button = $Panel/MarginContainer/MainVBox/TabRow/Pong
@onready var twin_paddles: Button = $Panel/MarginContainer/MainVBox/TabRow/TwinPaddles
@onready var ricochet: Button = $Panel/MarginContainer/MainVBox/TabRow/Ricochet
@onready var brick_breaker: Button = $Panel/MarginContainer/MainVBox/TabRow2/BrickBreaker
@onready var ball_breaker: Button = $Panel/MarginContainer/MainVBox/TabRow2/BallBreaker

var _shared_settings : LabelSettings = LabelSettings.new()
var _muted_settings : LabelSettings = LabelSettings.new()
var _active_kind : int = SaveManager.GameKind.PONG
var _active_tween : Tween

func _ready() -> void:
	_shared_settings.font_size = 38
	_shared_settings.font_color = Color(0.227451, 0.227451, 0.227451, 1)
	_muted_settings.font_size = 34
	_muted_settings.font_color = Color(0.45, 0.5, 0.52, 1)
	v_box.add_theme_constant_override("separation", 14)
	_apply_amoled_colors(save_manager.amoled_mode)
	global.amoled_mode_changed.connect(_apply_amoled_colors)
	ButtonTweenHelper.bind_subtree(self)
	visibility_changed.connect(_on_visibility_changed)
	global.accent_color_changed.connect(_on_accent_color_changed)
	_select_tab(SaveManager.GameKind.PONG)

func _apply_amoled_colors(enabled : bool) -> void:
	_shared_settings.font_color = Color(0.93, 0.94, 0.96, 1.0) if enabled else Color(0.227451, 0.227451, 0.227451, 1.0)
	_muted_settings.font_color = Color(0.65, 0.70, 0.74, 1.0) if enabled else Color(0.45, 0.5, 0.52, 1.0)

func _on_accent_color_changed(_new_color : Color) -> void:
	_update_tab_highlights()

func _on_visibility_changed() -> void:
	if visible:
		_select_tab(_active_kind)

func _on_pong_pressed() -> void:
	_select_tab(SaveManager.GameKind.PONG)

func _on_brick_breaker_pressed() -> void:
	_select_tab(SaveManager.GameKind.BB_CLASSIC)

func _on_ball_breaker_pressed() -> void:
	_select_tab(SaveManager.GameKind.BB_MODERN)

func _on_twin_paddles_pressed() -> void:
	_select_tab(SaveManager.GameKind.TWIN_PADDLES)

func _on_ricochet_pressed() -> void:
	_select_tab(SaveManager.GameKind.RICOCHET)

func _select_tab(kind : int) -> void:
	_active_kind = kind
	_update_tab_highlights()
	_display_scores(save_manager.get_high_scores(kind as SaveManager.GameKind))

func _update_tab_highlights() -> void:
	var active_tint : Color = global._choose_color()
	pong.modulate = active_tint if _active_kind == SaveManager.GameKind.PONG else Color.WHITE
	brick_breaker.modulate = active_tint if _active_kind == SaveManager.GameKind.BB_CLASSIC else Color.WHITE
	ball_breaker.modulate = active_tint if _active_kind == SaveManager.GameKind.BB_MODERN else Color.WHITE
	twin_paddles.modulate = active_tint if _active_kind == SaveManager.GameKind.TWIN_PADDLES else Color.WHITE
	ricochet.modulate = active_tint if _active_kind == SaveManager.GameKind.RICOCHET else Color.WHITE

func _display_scores(score_array : Array) -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	for child : Node in v_box.get_children():
		child.queue_free()

	if score_array.is_empty():
		var empty_label : Label = Label.new()
		empty_label.text = "No scores yet — play a round!"
		empty_label.label_settings = _muted_settings
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v_box.add_child(empty_label)
		return

	_active_tween = create_tween().set_parallel(true)
	for i : int in score_array.size():
		var h_s_arr : Array = score_array[i] as Array
		if h_s_arr.size() < 2:
			continue
		var row : HBoxContainer = _create_score_row(i + 1, str(h_s_arr[0]), int(h_s_arr[1]))
		v_box.add_child(row)
		_active_tween.tween_property(row, "modulate:a", 1.0, 0.18).set_delay(i * 0.04)

func _create_score_row(rank : int, player_name : String, score_val : int) -> HBoxContainer:
	var row : HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(560, 48)
	row.add_theme_constant_override("separation", 16)
	row.modulate.a = 0.0

	var rank_label : Label = Label.new()
	rank_label.text = "#%d" % rank
	rank_label.custom_minimum_size = Vector2(64, 0)
	rank_label.label_settings = _shared_settings

	var name_label : Label = Label.new()
	name_label.text = player_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.label_settings = _shared_settings

	var score_label : Label = Label.new()
	score_label.text = "%02d" % score_val
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.custom_minimum_size = Vector2(110, 0)
	score_label.label_settings = _shared_settings

	row.add_child(rank_label)
	row.add_child(name_label)
	row.add_child(score_label)
	return row
