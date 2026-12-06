extends Node

class_name Globals

signal accent_color_changed(new_color : Color)

const COLOR_NAMES : Array[String] = ["Teal", "Cyan", "Emerald", "Charcoal", "Crimson"]
const BASE_VIEWPORT_SIZE : Vector2 = Vector2(1000.0, 2100.0)

var _panel_style : StyleBoxFlat = preload("res://Themes/Panel.tres")
var _hud_panel_style : StyleBoxFlat = preload("res://Themes/InGameUiPanel.tres")
var _btn_normal_style : StyleBoxFlat = preload("res://Themes/normal_button.tres")
var _btn_hover_style : StyleBoxFlat = preload("res://Themes/hover_button.tres")
var _btn_pressed_style : StyleBoxFlat = preload("res://Themes/pressed_button.tres")
var _input_normal_style : StyleBoxFlat = preload("res://Themes/line_edit_normal.tres")
var _input_focus_style : StyleBoxFlat = preload("res://Themes/line_edit_focus.tres")

@export var color_a : Color
@export var color_b : Color
@export var color_c : Color
@export var color_d : Color
@export var color_e : Color

enum colors {color_a,color_b,color_c,color_d,color_e}

@export var chosen_color : colors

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
	chosen_color = clampi(SaveManager.color_index, 0, colors.size() - 1) as colors
	AudioServer.set_bus_mute(0, not SaveManager.sfx_enabled)
	_apply_theme_accent(_choose_color())
	var camera : Camera2D = Camera2D.new()
	camera.name = "PlayfieldCamera"
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.position = BASE_VIEWPORT_SIZE * 0.5
	add_child(camera)
	camera.make_current()
	camera.reset_physics_interpolation()
	call_deferred("_check_scene_groups")

static func get_playfield_padding(viewport : Viewport) -> Vector2:
	if viewport == null:
		return Vector2.ZERO
	var extra : Vector2 = (viewport.get_visible_rect().size - BASE_VIEWPORT_SIZE).max(Vector2.ZERO)
	return extra * 0.5

func set_color_index(idx : int) -> void:
	chosen_color = clampi(idx, 0, colors.size() - 1) as colors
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
	AudioServer.set_bus_mute(0, not enabled)
	SaveManager.save_settings()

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
