extends StaticBody2D

class_name BbModPlayer

const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")
const PORTAL_SHADER : Shader = preload("res://Assets/Shaders/portal.gdshader")

@onready var rail: Sprite2D = $Rail
@onready var paddle: Node2D = $Paddle
@onready var paddle_visual: Sprite2D = $Paddle/PaddleVisual
@onready var ball_spawner: Sprite2D = $Paddle/BallSpawner
@onready var trajectory: Trajectory = $Paddle/Trajectory
@onready var rail_width : float = (rail.texture.get_width() * rail.scale.x)
@onready var half_paddle_width : float = (paddle_visual.texture.get_width() * paddle_visual.scale.x)/2
@onready var global : Globals = Global

var _portal_mat : ShaderMaterial = null
var _portal_state : int = 0
var _portal_tween : Tween = null

func _ready() -> void:
	paddle.modulate = global._choose_color()
	_portal_mat = ShaderMaterial.new()
	_portal_mat.shader = PORTAL_SHADER
	_portal_mat.set_shader_parameter("rim_color", global._choose_color())
	ball_spawner.material = _portal_mat
	ball_spawner.visible = false
	ball_spawner.scale = Vector2.ZERO
	DropShadowHelper.attach(paddle_visual, Vector2(4.0, 6.0), 0.16)
	var style_id : int = ProgressionManager.get_selected("paddle_style")
	if style_id > 0:
		var mat : ShaderMaterial = ShaderMaterial.new()
		mat.shader = PADDLE_STYLE_SHADER
		mat.set_shader_parameter("style_id", style_id)
		paddle_visual.material = mat

func set_portal_state(state : int) -> void:
	if state == _portal_state:
		return
	_portal_state = state
	if _portal_tween != null and _portal_tween.is_valid():
		_portal_tween.kill()
	if state == 0:
		_portal_tween = create_tween()
		_portal_tween.tween_property(ball_spawner, "scale", Vector2.ZERO, 0.15).set_ease(Tween.EASE_IN)
		_portal_tween.tween_callback(ball_spawner.hide)
	else:
		_portal_mat.set_shader_parameter("flow_dir", float(state))
		ball_spawner.show()
		_portal_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_portal_tween.tween_property(ball_spawner, "scale", Vector2(0.8, 0.8), 0.15)

func _get_max_pos() -> float:
	return rail_width - half_paddle_width - 5

var _paddle_tween : Tween

func _move_paddle(pos_x: float) -> void:
	var clamped_position : float = clampf(pos_x, GameConfig.PADDLE_MIN_X, _get_max_pos())
	if _paddle_tween and _paddle_tween.is_valid():
		_paddle_tween.kill()
	_paddle_tween = create_tween()
	_paddle_tween.tween_property(paddle, "global_position:x", clamped_position, 0.25)
