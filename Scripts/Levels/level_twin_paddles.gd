extends Node2D

class_name LevelTwinPaddles

const BALL_SCENE : PackedScene = preload("res://Scenes/Entities/Ball/ball.tscn")
const TARGET_SCENE : PackedScene = preload("res://Scenes/Brick/circle_brick.tscn")
const BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")

const PADDLE_MIN_X : float = 100.0
const PADDLE_MAX_X : float = 900.0
const INITIAL_BALL_SPEED : float = 650.0
const MAX_BALL_SPEED : float = 1200.0
const MAX_BALLS : int = 5
const MAX_TARGETS : int = 3
const BALL_SPAWN_INTERVAL : float = 10.0
const TARGET_SPAWN_INTERVAL : float = 5.0
const MIN_OUT_Y : float = 140.0
const MAX_OUT_Y : float = 1960.0

@onready var pong_table: PongTable = $PongTable
@onready var bottom_paddle: CharacterBody2D = $BottomPaddle
@onready var top_paddle: CharacterBody2D = $TopPaddle
@onready var balls_container: Node2D = $BallsContainer
@onready var targets_container: Node2D = $TargetsContainer
@onready var ui: TwinPaddlesUI = $TwinPaddlesInGameUI
@onready var global : Globals = Global

var _score : int = 0
var score : int :
	get:
		return _score
	set(value):
		_score = value
		if is_instance_valid(ui):
			ui.score.text = "%d" % _score

var _lives : int = 3
var lives : int :
	get:
		return _lives
	set(value):
		_lives = value
		if is_instance_valid(ui):
			ui.lives.text = "%d" % _lives
		if _lives <= 0 and not _ended:
			_ended = true
			ui.show_end(_score)

var _balls : Array[Ball] = []
var _targets : Array[StaticBody2D] = []
var _ball_timer : float = 0.0
var _target_timer : float = 0.0
var _ended : bool = false
var _countdown_active : bool = false

func _ready() -> void:
	_apply_accent_color(global._choose_color())
	global.accent_color_changed.connect(_apply_accent_color)
	_start_countdown()

func _start_countdown() -> void:
	_countdown_active = true
	if is_instance_valid(ui):
		ui.balls_label.text = "Balls: 0"
		ui.show_countdown("3")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.show_countdown("2")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.show_countdown("1")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.hide_countdown()
	_countdown_active = false
	_spawn_ball()
	_spawn_target()

func _apply_accent_color(accent : Color) -> void:
	pong_table.wall.modulate = accent
	bottom_paddle.modulate = accent
	top_paddle.modulate = accent

func _physics_process(delta: float) -> void:
	if _ended:
		return

	# Mirrored paddle steering: finger steers bottom paddle, top paddle mirrors horizontally.
	if Input.is_action_pressed(&"HoldnShoot"):
		var target_x : float = clampf(get_global_mouse_position().x, PADDLE_MIN_X, PADDLE_MAX_X)
		bottom_paddle.global_position.x = lerpf(bottom_paddle.global_position.x, target_x, clampf(12.0 * delta, 0.0, 1.0))
		top_paddle.global_position.x = 1000.0 - bottom_paddle.global_position.x

	if _countdown_active:
		return

	_ball_timer += delta
	if _ball_timer >= BALL_SPAWN_INTERVAL and _balls.size() < MAX_BALLS:
		_ball_timer = 0.0
		_spawn_ball()

	_target_timer += delta
	if _target_timer >= TARGET_SPAWN_INTERVAL and _targets.size() < MAX_TARGETS:
		_target_timer = 0.0
		_spawn_target()

	var i : int = _balls.size() - 1
	while i >= 0:
		var ball : Ball = _balls[i]
		if not is_instance_valid(ball):
			_balls.remove_at(i)
			_update_balls_label()
		elif ball.global_position.y < MIN_OUT_Y or ball.global_position.y > MAX_OUT_Y:
			_balls.remove_at(i)
			ball.queue_free()
			_update_balls_label()
			lives -= 1
			if _ended:
				return
			if _balls.is_empty():
				_ball_timer = BALL_SPAWN_INTERVAL - 0.8
		i -= 1

func _spawn_ball() -> void:
	var ball : Ball = BALL_SCENE.instantiate() as Ball
	ball.collision_mask = GameConfig.LAYER_WALLS | GameConfig.LAYER_PLAYER | GameConfig.LAYER_ENEMY | GameConfig.LAYER_BLOCK
	ball.global_position = Vector2(500.0, 1050.0)
	ball.speed = INITIAL_BALL_SPEED
	var angle : float = randf_range(-deg_to_rad(35.0), deg_to_rad(35.0))
	var dir : Vector2 = Vector2(sin(angle), cos(angle)).normalized()
	if randf() < 0.5:
		dir.y = -dir.y
	ball.direction = dir
	ball.velocity = dir * ball.speed
	balls_container.add_child(ball)
	ball.reset_physics_interpolation()
	ball.collided.connect(_on_ball_collided.bind(ball))
	_balls.append(ball)
	_update_balls_label()

func _spawn_target() -> void:
	var target : StaticBody2D = TARGET_SCENE.instantiate() as StaticBody2D
	target.add_to_group(&"TwinTarget")
	var pos : Vector2 = Vector2(randf_range(180.0, 820.0), randf_range(550.0, 1550.0))
	target.position = pos
	targets_container.add_child(target)
	target.reset_physics_interpolation()
	var sprite : Sprite2D = target.get_child(0) as Sprite2D
	var label : Label = target.get_child(1) as Label
	sprite.modulate = global._choose_color()
	label.text = "+5"
	_targets.append(target)

func _on_ball_collided(collider : Node2D, ball : Ball) -> void:
	if _ended or not is_instance_valid(ball):
		return
	if collider == bottom_paddle:
		if ball.direction.y > -0.35:
			ball.direction.y = -0.35
			ball.direction.x = signf(ball.direction.x if ball.direction.x != 0.0 else 1.0) * sqrt(maxf(0.0, 1.0 - ball.direction.y * ball.direction.y))
			ball.direction = ball.direction.normalized()
		ball.speed = minf(ball.speed + 12.0, MAX_BALL_SPEED)
		ball.velocity = ball.direction * ball.speed
		score += 1
	elif collider == top_paddle:
		if ball.direction.y < 0.35:
			ball.direction.y = 0.35
			ball.direction.x = signf(ball.direction.x if ball.direction.x != 0.0 else 1.0) * sqrt(maxf(0.0, 1.0 - ball.direction.y * ball.direction.y))
			ball.direction = ball.direction.normalized()
		ball.speed = minf(ball.speed + 12.0, MAX_BALL_SPEED)
		ball.velocity = ball.direction * ball.speed
		score += 1
	elif collider.is_in_group(&"TwinTarget"):
		var target : StaticBody2D = collider as StaticBody2D
		_targets.erase(target)
		score += 5
		_shatter_target(target)

func _shatter_target(target : StaticBody2D) -> void:
	target.collision_layer = 0
	target.collision_mask = 0
	var sprite : Sprite2D = target.get_child(0) as Sprite2D
	var label : Label = target.get_child(1) as Label
	label.hide()
	var mat : ShaderMaterial = ShaderMaterial.new()
	mat.shader = BREAK_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	sprite.material = mat
	var tween : Tween = create_tween()
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(target.queue_free)

func _update_balls_label() -> void:
	if is_instance_valid(ui):
		ui.balls_label.text = "Balls: %d" % _balls.size()
