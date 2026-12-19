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

var overlay_state : OverlayState = OverlayState.PLAYING
var _active_pause_menu : PauseMenu = null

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
	var vp : Viewport = get_viewport()
	var pf_offset : Vector2 = Globals.get_playfield_offset(vp)
	var extra_y : float = maxf(vp.get_visible_rect().size.y - Globals.BASE_VIEWPORT_SIZE.y, 0.0) if vp != null else 0.0
	var bottom_inset : float = maxf(extra_y - pf_offset.y, 0.0)
	panel.offset_left = pf_offset.x + 10.0
	panel.offset_right = -(pf_offset.x + 10.0)
	panel.offset_top = pf_offset.y
	panel.offset_bottom = pf_offset.y + 140.0
	margin_container.offset_left = pf_offset.x
	margin_container.offset_right = -pf_offset.x
	margin_container.offset_top = pf_offset.y
	margin_container.offset_bottom = -bottom_inset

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
