extends CanvasLayer

class_name Fader

@export var pong : PackedScene
@export var bb_classic : PackedScene
@export var bb_modern : PackedScene
@export var twin_paddles : PackedScene
@export var ricochet : PackedScene
@export var main_menu : PackedScene

@onready var color_rect: ColorRect = $ColorRect

var _changing_scene : bool = false

func _ready() -> void:
	color_rect.modulate.a = 0.0

func _fade_to_black() -> void:
	layer = 10
	var tween : Tween = create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(color_rect,"modulate:a",1.0,0.5).from_current()

func _fade_half() -> void:
	layer = 1
	var tween : Tween = create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(color_rect,"modulate:a",0.5,0.5).from_current()

func _fade_to_normal() -> void:
	var tween : Tween = create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(color_rect,"modulate:a",0.0,0.5).from_current()

func _reset_effects() -> void:
	var g : Globals = get_node_or_null("/root/Global") as Globals
	if g != null:
		g.reset_camera_effects()

func _unpause_game() -> void:
	_reset_effects()
	get_tree().paused = false
	_fade_to_normal()

func _change_scene(scene : PackedScene) -> void:
	if _changing_scene or scene == null:
		return
	_changing_scene = true
	_reset_effects()
	if get_tree().paused:
		get_tree().paused = false
	_fade_to_black()
	await get_tree().create_timer(0.5).timeout
	get_tree().change_scene_to_packed(scene)
	await get_tree().process_frame
	_fade_to_normal()
	_changing_scene = false
