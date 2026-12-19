extends CanvasLayer

class_name InGameUI

enum OverlayState { PLAYING, PAUSED, ENDED }

signal gameplay_input_locked(locked : bool)

@export var pause_menu_scene : PackedScene
@export var end_screen_scene : PackedScene

@onready var margin_container: MarginContainer = $MarginContainer
@onready var panel : Panel = $Panel
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager
@onready var fade : Fader = Fade
@onready var pause: Button = $MarginContainer/VBox/Pause
@onready var hud_hbox : HBoxContainer = $MarginContainer/VBox

var overlay_state : OverlayState = OverlayState.PLAYING
var _active_pause_menu : PauseMenu = null
var _hud_items : Array[Control] = []
var _left_zone : HBoxContainer = null
var _right_zone : HBoxContainer = null
var _cutout_gap : Control = null

func _ready() -> void:
	_update_playfield_frame()
	get_viewport().size_changed.connect(_update_playfield_frame)
	_apply_accent_color(global._choose_color())
	global.accent_color_changed.connect(_apply_accent_color)
	_show_initial_overlay()
	ButtonTweenHelper.bind_subtree(self)
	pause.mouse_entered.connect(_on_pause_hover_changed.bind(true))
	pause.mouse_exited.connect(_on_pause_hover_changed.bind(false))

func _update_playfield_frame() -> void:
	if _hud_items.is_empty():
		for child : Node in hud_hbox.get_children():
			var ctrl : Control = child as Control
			if ctrl != null:
				_hud_items.append(ctrl)
	var vp : Viewport = get_viewport()
	var pad : Vector2 = Globals.get_playfield_padding(vp)
	var vp_size : Vector2 = vp.get_visible_rect().size if vp != null else Globals.BASE_VIEWPORT_SIZE
	var vp_w : float = vp_size.x
	var extra_y : float = maxf(vp_size.y - Globals.BASE_VIEWPORT_SIZE.y, 0.0)
	var safe_top : float = Globals.get_safe_top_inset(vp)
	var cutout : Rect2 = Globals.get_top_cutout_rect(vp)

	panel.offset_left = pad.x + 10.0
	panel.offset_right = -(pad.x + 10.0)
	panel.offset_top = 10.0
	panel.offset_bottom = 150.0

	var top_radius : int = clampi(int(safe_top * 1.12), 56, 114) if safe_top > 0.0 else 50
	var bot_radius : int = mini(30, 140 - top_radius) if safe_top > 0.0 else 50
	var sb : StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.corner_radius_top_left = top_radius
		sb.corner_radius_top_right = top_radius
		sb.corner_radius_bottom_left = bot_radius
		sb.corner_radius_bottom_right = bot_radius

	margin_container.offset_left = pad.x
	margin_container.offset_right = -pad.x
	margin_container.offset_top = 10.0
	margin_container.offset_bottom = -extra_y

	var base_side : int = maxi(26, int(float(top_radius) * 0.48))
	var left_m : int = base_side
	var right_m : int = base_side
	var need_center_split : bool = false
	if cutout.size.x > 0.0 and cutout.end.y > 10.0:
		var cx : float = cutout.position.x + cutout.size.x * 0.5
		if cx < vp_w * 0.35:
			left_m = maxi(left_m, int(cutout.end.x - pad.x + 16.0))
		elif cx > vp_w * 0.65:
			right_m = maxi(right_m, int((vp_w - cutout.position.x) - pad.x + 16.0))
		else:
			need_center_split = true
	margin_container.add_theme_constant_override("margin_left", left_m)
	margin_container.add_theme_constant_override("margin_right", right_m)

	if need_center_split:
		var hud_left_x : float = pad.x + float(left_m)
		var hud_right_x : float = vp_w - pad.x - float(right_m)
		var gap_left : float = cutout.position.x - 20.0
		var gap_right : float = cutout.end.x + 20.0
		var left_w : float = maxf(gap_left - hud_left_x, 0.0)
		var right_w : float = maxf(hud_right_x - gap_right, 0.0)
		var gap_w : float = maxf(gap_right - gap_left, 0.0)

		if _left_zone == null:
			_left_zone = HBoxContainer.new()
			_left_zone.name = "LeftZone"
			_left_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_left_zone.add_theme_constant_override("separation", 16)
			_cutout_gap = Control.new()
			_cutout_gap.name = "CutoutGap"
			_cutout_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_right_zone = HBoxContainer.new()
			_right_zone.name = "RightZone"
			_right_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_right_zone.add_theme_constant_override("separation", 16)
			hud_hbox.add_child(_left_zone)
			hud_hbox.add_child(_cutout_gap)
			hud_hbox.add_child(_right_zone)

		hud_hbox.add_theme_constant_override("separation", 0)
		_left_zone.visible = true
		_cutout_gap.visible = true
		_right_zone.visible = true
		_left_zone.custom_minimum_size = Vector2(left_w, 0.0)
		_cutout_gap.custom_minimum_size = Vector2(gap_w, 0.0)
		_right_zone.custom_minimum_size = Vector2(right_w, 0.0)

		var split_idx : int = 3 if _hud_items.size() >= 5 else mini(2, _hud_items.size())
		for i : int in _hud_items.size():
			var item : Control = _hud_items[i]
			var target_parent : HBoxContainer = _left_zone if i < split_idx else _right_zone
			if item.get_parent() != target_parent:
				item.reparent(target_parent, false)
	else:
		hud_hbox.add_theme_constant_override("separation", 20)
		for item : Control in _hud_items:
			if item.get_parent() != hud_hbox:
				item.reparent(hud_hbox, false)
		if _left_zone != null:
			_left_zone.visible = false
			_cutout_gap.visible = false
			_right_zone.visible = false

func _animate_countdown(lbl : Label, text : String) -> void:
	lbl.text = text
	lbl.visible = true
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2(2.0, 2.0)
	lbl.modulate = Color(1, 0.09, 0.267)
	lbl.modulate.a = 0.0
	var tween : Tween = create_tween().set_parallel(true)
	tween.tween_property(lbl, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(lbl, "modulate:a", 1.0, 0.15)
	tween.tween_interval(0.5)
	tween.chain().tween_property(lbl, "modulate:a", 0.0, 0.15)

func _clear_countdown(lbl : Label) -> void:
	lbl.text = ""
	lbl.visible = false

func _show_initial_overlay() -> void:
	_tween_menu(margin_container, null)

func _apply_accent_color(accent : Color) -> void:
	pause.modulate = accent

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			toggle_pause()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if is_node_ready() and overlay_state == OverlayState.PLAYING:
				open_pause.call_deferred()

func toggle_pause() -> void:
	if overlay_state == OverlayState.PAUSED:
		close_pause()
	elif overlay_state == OverlayState.PLAYING:
		open_pause()

func open_pause() -> void:
	if overlay_state != OverlayState.PLAYING:
		return
	overlay_state = OverlayState.PAUSED
	gameplay_input_locked.emit(true)
	var pause_menu : PauseMenu = pause_menu_scene.instantiate()
	pause_menu.hide()
	add_child(pause_menu)
	_active_pause_menu = pause_menu
	_tween_menu(pause_menu, margin_container)
	pause_menu.resume.pressed.connect(close_pause)
	_set_paused(true)

func close_pause() -> void:
	if overlay_state != OverlayState.PAUSED:
		return
	overlay_state = OverlayState.PLAYING
	var closing_menu : PauseMenu = _active_pause_menu
	_active_pause_menu = null
	_set_paused(false)
	gameplay_input_locked.emit(false)
	if is_instance_valid(closing_menu):
		var tween : Tween = _tween_menu(margin_container, closing_menu)
		tween.finished.connect(closing_menu.queue_free)
	else:
		_tween_menu(margin_container, null)

func show_end_screen(opts : Dictionary = {}) -> EndScreen:
	if overlay_state == OverlayState.ENDED:
		return null
	overlay_state = OverlayState.ENDED
	gameplay_input_locked.emit(true)
	var end_screen : EndScreen = end_screen_scene.instantiate()
	end_screen.is_win = bool(opts.get("is_win", false))
	end_screen.allow_name_entry = bool(opts.get("allow_name_entry", false))
	end_screen.game_kind = int(opts.get("game_kind", SaveManager.GameKind.PONG))
	end_screen.score = int(opts.get("score", 0))
	end_screen.name_suffix = str(opts.get("name_suffix", ""))
	end_screen.score_label_text = str(opts.get("score_label_text", ""))
	end_screen.hide()
	add_child(end_screen)
	_tween_menu(end_screen, margin_container)
	_set_paused(true)
	return end_screen

func _display_lose_screen() -> void:
	show_end_screen()

func _on_pause_pressed() -> void:
	open_pause()

func _on_pause_hover_changed(hovered : bool) -> void:
	if overlay_state == OverlayState.PLAYING:
		gameplay_input_locked.emit(hovered)

func _set_paused(paused : bool) -> void:
	get_tree().paused = paused
	if paused:
		fade._fade_half()
	else:
		fade._fade_to_normal()

func _tween_menu(s_node : Control, h_node : Control) -> Tween:
	var tween : Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD).set_parallel(true)
	tween.tween_callback(s_node.show)
	tween.tween_property(s_node, "modulate:a", 1.0, 0.22).from(0.0)
	if h_node != null:
		tween.tween_property(h_node, "modulate:a", 0.0, 0.22).from(1.0)
		tween.chain().tween_callback(h_node.hide)
	return tween
