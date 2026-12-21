extends Node

class_name Globals

signal accent_color_changed(new_color : Color)
signal amoled_mode_changed(enabled : bool)

const COLOR_NAMES : Array[String] = ["Teal", "Cyan", "Emerald", "Charcoal", "Crimson", "Amber", "Violet", "Coral", "Slate", "Rose"]
const UNLOCKABLE_COLORS : Array[Color] = [Color("#F59E0B"), Color("#8B5CF6"), Color("#F97316"), Color("#475569"), Color("#EC4899")]
const BASE_VIEWPORT_SIZE : Vector2 = Vector2(1000.0, 2100.0)

var _panel_style : StyleBoxFlat = preload("res://Themes/Panel.tres")
var _hud_panel_style : StyleBoxFlat = preload("res://Themes/InGameUiPanel.tres")
var _btn_normal_style : StyleBoxFlat = preload("res://Themes/normal_button.tres")
var _btn_hover_style : StyleBoxFlat = preload("res://Themes/hover_button.tres")
var _btn_pressed_style : StyleBoxFlat = preload("res://Themes/pressed_button.tres")
var _input_normal_style : StyleBoxFlat = preload("res://Themes/line_edit_normal.tres")
var _input_focus_style : StyleBoxFlat = preload("res://Themes/line_edit_focus.tres")
var _font_theme : Theme = preload("res://Themes/FontTheme.tres")
var _heading_settings : LabelSettings = preload("res://Themes/Heading.tres")
var _toast_queue : Array[String] = []
var _toast_active : bool = false

@export var color_a : Color
@export var color_b : Color
@export var color_c : Color
@export var color_d : Color
@export var color_e : Color

enum colors {color_a,color_b,color_c,color_d,color_e}

@export var chosen_color : colors
var daily_seed : int = 0
var shadows_enabled : bool = true
var _camera : Camera2D = null
var _kick_tween : Tween = null
var _last_kick_ms : int = 0
var _hit_stop_active : bool = false

const SCENE_GROUPS : Dictionary = {
	"MainMenuUi" : [GameConfig.GROUP_MAIN_MENU_UI],
	"LevelPong" : [GameConfig.GROUP_LEVEL_PONG, GameConfig.GROUP_PLAYER, GameConfig.GROUP_BALL, GameConfig.GROUP_CPU],
	"LevelBbClassic" : [GameConfig.GROUP_LEVEL_BB_CLASSIC, GameConfig.GROUP_PLAYER, GameConfig.GROUP_BALL, GameConfig.GROUP_BRICK],
	"LevelBbModern" : [GameConfig.GROUP_LEVEL_BB_MODERN, GameConfig.GROUP_BB_MOD_PLAYER, GameConfig.GROUP_BRICK],
}

# group -> accepted class_name list (group may contain subclass instances)
const GROUP_SCRIPT_TYPES : Dictionary = {
	GameConfig.GROUP_BALL : [&"Ball", &"BallPong", &"BallBbClassic"],
}

# scene class_name -> {entity class_name : (collision_layer, collision_mask)}
const SCENE_COLLISIONS : Dictionary = {
	"LevelPong" : {
		"BallPong" : [GameConfig.LAYER_BALL, GameConfig.MASK_PONG_BALL],
		"CPU" : [GameConfig.LAYER_ENEMY, GameConfig.MASK_WALL],
		"Player" : [GameConfig.LAYER_PLAYER, 0],
	},
	"LevelBbClassic" : {
		"BallBbClassic" : [GameConfig.LAYER_BALL, GameConfig.MASK_BB_CLASSIC_BALL],
		"Player" : [GameConfig.LAYER_PLAYER, GameConfig.MASK_PLAYER],
	},
	"LevelBbModern" : {
		"BbModPlayer" : [GameConfig.LAYER_BB_MOD_PLAYER, GameConfig.MASK_BB_MOD_PLAYER],
	},
}

func _ready() -> void:
	chosen_color = clampi(SaveManager.color_index, 0, COLOR_NAMES.size() - 1) as colors
	_apply_theme_accent(_choose_color())
	_apply_amoled_mode(SaveManager.amoled_mode)
	SaveManager.save_boot_splash_override(SaveManager.amoled_mode)
	Engine.max_fps = 0 if SaveManager.high_refresh_rate else 60
	_camera = Camera2D.new()
	_camera.name = "PlayfieldCamera"
	_camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(_camera)
	_camera.make_current()
	_update_camera_position()
	get_viewport().size_changed.connect(_update_camera_position)
	call_deferred("_check_scene_groups")
	_prewarm_shaders()
	ProgressionManager.quest_completed.connect(_on_quest_completed)

func _on_quest_completed(quest : Dictionary) -> void:
	_toast_queue.append("Quest Complete: %s (+15 Coins)" % str(quest.get("title", "")))
	if not _toast_active:
		_show_next_toast()

func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_active = false
		return
	_toast_active = true
	var msg : String = _toast_queue.pop_front()
	var am : Audio = get_node_or_null("/root/AudioManager") as Audio
	if am != null:
		am.play_bonus()
	var layer : CanvasLayer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)

	var vp : Viewport = get_viewport()
	var vp_w : float = vp.get_visible_rect().size.x if vp != null else BASE_VIEWPORT_SIZE.x
	var toast_w : float = minf(680.0, vp_w - 64.0)
	var start_x : float = (vp_w - toast_w) * 0.5
	var target_y : float = 166.0

	var panel : Panel = Panel.new()
	panel.custom_minimum_size = Vector2(toast_w, 84)
	panel.size = Vector2(toast_w, 84)
	panel.position = Vector2(start_x, -110.0)
	panel.add_theme_stylebox_override("panel", _panel_style)
	layer.add_child(panel)

	var margin : MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	panel.add_child(margin)

	var lbl : Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.text = msg
	margin.add_child(lbl)

	var tween : Tween = create_tween()
	tween.tween_property(panel, "position:y", target_y, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(2.0)
	tween.tween_property(panel, "position:y", -110.0, 0.22).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		layer.queue_free()
		_show_next_toast()
	)

func _prewarm_shaders() -> void:
	var shaders : Array[Shader] = [
		preload("res://Assets/Shaders/break.gdshader"),
		preload("res://Assets/Shaders/danger_vignette.gdshader"),
		preload("res://Assets/Shaders/ball_skin.gdshader"),
		preload("res://Assets/Shaders/ball_trail.gdshader"),
		preload("res://Assets/Shaders/ball_trail_dot.gdshader"),
		preload("res://Assets/Shaders/paddle_style.gdshader"),
		preload("res://Assets/Shaders/portal.gdshader"),
	]
	var layer : CanvasLayer = CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var tex : Texture2D = preload("res://Assets/Ball/ball.png")
	for sh : Shader in shaders:
		var sp : Sprite2D = Sprite2D.new()
		sp.texture = tex
		sp.position = Vector2(2.0, 2.0)
		sp.scale = Vector2(0.1, 0.1)
		sp.modulate = Color(1.0, 1.0, 1.0, 0.01)
		var mat : ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		sp.material = mat
		layer.add_child(sp)
	await get_tree().process_frame
	if is_instance_valid(layer):
		layer.queue_free()

static func get_playfield_padding(viewport : Viewport) -> Vector2:
	if viewport == null:
		return Vector2.ZERO
	var extra : Vector2 = (viewport.get_visible_rect().size - BASE_VIEWPORT_SIZE).max(Vector2.ZERO)
	return extra * 0.5

static func get_safe_top_inset(viewport : Viewport) -> float:
	if viewport == null:
		return 0.0
	var win_size : Vector2i = DisplayServer.window_get_size()
	if win_size.y <= 0:
		return 0.0
	var safe_rect : Rect2i = DisplayServer.get_display_safe_area()
	var scale_y : float = viewport.get_visible_rect().size.y / float(win_size.y)
	return maxf(float(safe_rect.position.y) * scale_y, 0.0)

static func get_safe_bottom_inset(viewport : Viewport) -> float:
	if viewport == null:
		return 0.0
	var win_size : Vector2i = DisplayServer.window_get_size()
	if win_size.y <= 0:
		return 0.0
	var safe_rect : Rect2i = DisplayServer.get_display_safe_area()
	var bottom_px : float = float(win_size.y - safe_rect.end.y)
	var scale_y : float = viewport.get_visible_rect().size.y / float(win_size.y)
	return maxf(bottom_px * scale_y, 0.0)

static func get_playfield_offset(viewport : Viewport) -> Vector2:
	return Vector2(get_playfield_padding(viewport).x, 0.0)

static func get_top_cutout_rect(viewport : Viewport) -> Rect2:
	if viewport == null:
		return Rect2()
	var win_size : Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return Rect2()
	var vp_size : Vector2 = viewport.get_visible_rect().size
	var scale_x : float = vp_size.x / float(win_size.x)
	var scale_y : float = vp_size.y / float(win_size.y)
	for raw : Rect2 in DisplayServer.get_display_cutouts():
		var r : Rect2 = Rect2(
			raw.position.x * scale_x,
			raw.position.y * scale_y,
			raw.size.x * scale_x,
			raw.size.y * scale_y
		)
		if r.size.x > 0.0 and r.size.y > 0.0 and r.position.y < vp_size.y * 0.25:
			return r
	var safe_top : float = get_safe_top_inset(viewport)
	if safe_top > 0.0:
		return Rect2(vp_size.x * 0.5 - 55.0, 0.0, 110.0, safe_top)
	return Rect2()

func _update_camera_position() -> void:
	if _camera == null:
		return
	var pad : Vector2 = get_playfield_padding(get_viewport())
	_camera.position = BASE_VIEWPORT_SIZE * 0.5 + Vector2(0.0, pad.y)
	_camera.reset_physics_interpolation()

func camera_kick(strength : float = 6.0, dir : Vector2 = Vector2.ZERO) -> void:
	if _camera == null:
		return
	var now : int = Time.get_ticks_msec()
	if now - _last_kick_ms < 45:
		return
	_last_kick_ms = now
	var kick_dir : Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
	if _kick_tween != null and _kick_tween.is_valid():
		_kick_tween.kill()
	_camera.offset = kick_dir * strength
	_kick_tween = create_tween()
	_kick_tween.tween_property(_camera, "offset", Vector2.ZERO, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func reset_camera_effects() -> void:
	if _kick_tween != null and _kick_tween.is_valid():
		_kick_tween.kill()
		_kick_tween = null
	if _camera != null:
		_camera.offset = Vector2.ZERO
	Engine.time_scale = 1.0
	_hit_stop_active = false

func _notification(what : int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		reset_camera_effects()

func hit_stop(duration_sec : float = 0.025) -> void:
	if _hit_stop_active or get_tree().paused:
		return
	_hit_stop_active = true
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0
	_hit_stop_active = false

func set_amoled_mode(enabled : bool) -> void:
	SaveManager.amoled_mode = enabled
	SaveManager.save_settings()
	_apply_amoled_mode(enabled)
	amoled_mode_changed.emit(enabled)

func set_high_refresh_rate(enabled : bool) -> void:
	SaveManager.high_refresh_rate = enabled
	SaveManager.save_settings()
	Engine.max_fps = 0 if enabled else 60

func _apply_amoled_mode(enabled : bool) -> void:
	RenderingServer.set_default_clear_color(Color.BLACK if enabled else Color(0.996078, 0.996078, 0.996078, 1.0))
	var panel_bg : Color = Color(0.035, 0.035, 0.045, 0.95) if enabled else Color(0.996078, 0.996078, 0.996078, 0.92)
	var btn_bg : Color = Color(0.06, 0.06, 0.075, 0.96) if enabled else Color(0.996078, 0.996078, 0.996078, 0.95)
	var hov_bg : Color = Color(0.10, 0.10, 0.12, 0.98) if enabled else Color(0.996078, 0.996078, 0.996078, 1.0)
	var text_col : Color = Color(0.93, 0.94, 0.96, 1.0) if enabled else Color(0.227451, 0.227451, 0.227451, 1.0)

	_panel_style.bg_color = panel_bg
	_hud_panel_style.bg_color = panel_bg
	_btn_normal_style.bg_color = btn_bg
	_btn_hover_style.bg_color = hov_bg
	_input_normal_style.bg_color = btn_bg
	_input_focus_style.bg_color = hov_bg

	_font_theme.set_color("font_color", "Label", text_col)
	_font_theme.set_color("font_color", "Button", text_col)
	_font_theme.set_color("font_hover_color", "Button", text_col)
	_font_theme.set_color("font_color", "LineEdit", text_col)
	_font_theme.set_color("font_placeholder_color", "LineEdit", Color(text_col, 0.6))
	_heading_settings.font_color = text_col

func set_color_index(idx : int) -> void:
	chosen_color = clampi(idx, 0, COLOR_NAMES.size() - 1) as colors
	SaveManager.color_index = int(chosen_color)
	SaveManager.save_settings()
	var accent : Color = _choose_color()
	_apply_theme_accent(accent)
	accent_color_changed.emit(accent)

func get_color_name() -> String:
	var idx : int = clampi(int(chosen_color), 0, COLOR_NAMES.size() - 1)
	return COLOR_NAMES[idx]

func _apply_theme_accent(accent : Color) -> void:
	_panel_style.border_color = accent
	_hud_panel_style.border_color = accent

	_btn_normal_style.border_color = accent
	_btn_normal_style.shadow_color = Color(accent, 0.25)

	_btn_hover_style.border_color = accent
	_btn_hover_style.shadow_color = Color(accent, 0.4)

	_btn_pressed_style.bg_color = accent
	_btn_pressed_style.border_color = accent.darkened(0.22)
	_btn_pressed_style.shadow_color = Color(accent, 0.15)

	_input_normal_style.border_color = accent
	_input_normal_style.shadow_color = Color(accent, 0.2)

	_input_focus_style.border_color = accent
	_input_focus_style.shadow_color = Color(accent, 0.35)

func set_sfx_enabled(enabled : bool) -> void:
	SaveManager.sfx_enabled = enabled
	SaveManager.save_settings()
	var am : Audio = get_node_or_null("/root/AudioManager") as Audio
	if am != null:
		am.set_sfx_enabled(enabled)

func set_music_enabled(enabled : bool) -> void:
	SaveManager.music_enabled = enabled
	SaveManager.save_settings()
	var am : Audio = get_node_or_null("/root/AudioManager") as Audio
	if am != null:
		am.set_music_enabled(enabled)

func set_haptics_enabled(enabled : bool) -> void:
	SaveManager.haptics_enabled = enabled
	SaveManager.save_settings()

var _last_vibrate_ms : int = 0
const _VIBRATE_COOLDOWN_MS : int = 35

func vibrate(duration_ms : int, amplitude : float = -1.0) -> void:
	if not SaveManager.haptics_enabled:
		return
	var now : int = Time.get_ticks_msec()
	if now - _last_vibrate_ms < _VIBRATE_COOLDOWN_MS:
		return
	_last_vibrate_ms = now
	Input.vibrate_handheld(duration_ms, amplitude)

func _check_scene_groups() -> void:
	var scene_root : Node = get_tree().current_scene
	if scene_root == null:
		return
	var scene_type : StringName = &""
	if scene_root.get_script() != null:
		var scene_script : Script = scene_root.get_script() as Script
		scene_type = scene_script.get_global_name()
	var expected : Array = SCENE_GROUPS.get(scene_type, [])
	for group : StringName in expected:
		var node : Node = get_tree().get_first_node_in_group(group)
		if node == null:
			push_warning("Group '" + group + "' has no nodes in scene " + scene_type)
			continue
		var script : Script = node.get_script()
		if script != null:
			var class_type : StringName = script.get_global_name()
			var allowed : Array = GROUP_SCRIPT_TYPES.get(group, [group])
			if not class_type in allowed:
				push_warning("Group '" + group + "' node '" + node.name + "' does not match class_name " + group)
		_check_entity_collision(node, script, scene_type)

func _check_entity_collision(node : Node, script : Script, scene_type : StringName) -> void:
	if script == null:
		return
	var class_type : StringName = script.get_global_name()
	var scene_entities : Dictionary = SCENE_COLLISIONS.get(scene_type, {})
	if not scene_entities.has(class_type):
		return
	var expected : Array = scene_entities[class_type]
	var coll : CollisionObject2D = node as CollisionObject2D
	if coll == null:
		return
	if coll.collision_layer != expected[0] or coll.collision_mask != expected[1]:
		push_warning("Entity '" + class_type + "' node '" + node.name + "' has collision_layer/mask " + str(coll.collision_layer) + "/" + str(coll.collision_mask) + ", expected " + str(expected[0]) + "/" + str(expected[1]))

func _choose_color() -> Color:
	var idx : int = int(chosen_color)
	if idx >= 5 and idx - 5 < UNLOCKABLE_COLORS.size():
		return UNLOCKABLE_COLORS[idx - 5]
	match chosen_color:
		colors.color_a:
			return color_a
		colors.color_b:
			return color_b
		colors.color_c:
			return color_c
		colors.color_d:
			return color_d
		colors.color_e:
			return color_e
		_:
			return Color.ALICE_BLUE
