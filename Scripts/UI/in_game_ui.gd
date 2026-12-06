extends CanvasLayer

class_name InGameUI

enum OverlayState { PLAYING, PAUSED, ENDED }

signal gameplay_input_locked(locked : bool)

@export var pause_menu_scene : PackedScene
@export var end_screen_scene : PackedScene

@onready var margin_container: MarginContainer = $MarginContainer
@onready var hud_panel: Panel = $Panel
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager
@onready var fade : Fader = Fade
@onready var pause: Button = $MarginContainer/VBox/Pause

var overlay_state : OverlayState = OverlayState.PLAYING
var _active_pause_menu : PauseMenu = null

func _ready() -> void:
	_apply_safe_area()
	_apply_accent_color(global._choose_color())
	global.accent_color_changed.connect(_apply_accent_color)
	_show_initial_overlay()
	ButtonTweenHelper.bind_subtree(self)
	pause.mouse_entered.connect(_on_pause_hover_changed.bind(true))
	pause.mouse_exited.connect(_on_pause_hover_changed.bind(false))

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

func _apply_safe_area() -> void:
	var screen_size : Vector2i = DisplayServer.window_get_size()
	var safe : Rect2i = DisplayServer.get_display_safe_area()
	if screen_size.x <= 0 or screen_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var vp_size : Vector2 = get_viewport().get_visible_rect().size
	var scale_y : float = vp_size.y / float(screen_size.y)
	var top_inset : int = int(ceil(float(safe.position.y) * scale_y))
	var bottom_inset : int = int(ceil(float(screen_size.y - (safe.position.y + safe.size.y)) * scale_y))
	if top_inset > 0:
		margin_container.add_theme_constant_override("margin_top", 20 + top_inset)
		hud_panel.offset_bottom = 140.0 + float(top_inset)
	if bottom_inset > 0:
		margin_container.add_theme_constant_override("margin_bottom", 20 + bottom_inset)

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
