extends Node2D

class_name LevelRicochet

const BALL_SCENE : PackedScene = preload("res://Scenes/Entities/Ball/ball.tscn")
const TARGET_SCENE : PackedScene = preload("res://Scenes/Brick/circle_brick.tscn")
const SQUARE_BUMPER_SCENE : PackedScene = preload("res://Scenes/Brick/square_brick.tscn")
const TRIANGLE_BUMPER_SCENE : PackedScene = preload("res://Scenes/Brick/triangle_brick.tscn")
const BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")

const SHOT_SPEED : float = 1100.0
const SHOT_TIMEOUT_SEC : float = 6.0
const MIN_CELL_SPACING : float = 160.0

@onready var bb_mod_player: BbModPlayer = $BBModPlayer
@onready var trajectory_line: Trajectory = bb_mod_player.trajectory
@onready var arena_objects: Node2D = $ArenaObjects
@onready var ui: RicochetUI = $RicochetInGameUI
@onready var global : Globals = Global

var _score : int = 0
var score : int :
	get:
		return _score
	set(value):
		_score = value
		if is_instance_valid(ui):
			ui.score.text = "%d" % _score

var _round_num : int = 1
var round_num : int :
	get:
		return _round_num
	set(value):
		_round_num = value
		if is_instance_valid(ui):
			ui.round_label.text = "Rd %d" % _round_num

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

var _active_ball : Ball = null
var _shot_active : bool = false
var _shot_elapsed : float = 0.0
var _bank_count : int = 0
var _targets_left : int = 0
var _ended : bool = false
var _round_clearing : bool = false

func _ready() -> void:
	_setup_round()

func _input(event: InputEvent) -> void:
	if _ended or _shot_active or _round_clearing:
		return
	if event is InputEventScreenTouch:
		if event.is_pressed():
			_update_aim()
		elif event.is_released() and trajectory_line.visible:
			_fire_shot()
	elif event is InputEventScreenDrag:
		_update_aim()
	elif event is InputEventMouseMotion and Input.is_action_pressed(&"HoldnShoot"):
		_update_aim()
	elif event is InputEventMouseButton and event.is_action_released(&"HoldnShoot") and trajectory_line.visible:
		_fire_shot()

func _update_aim() -> void:
	if trajectory_line.is_aim_valid():
		if not trajectory_line.visible:
			trajectory_line.show()
	elif trajectory_line.visible:
		trajectory_line.hide()

func _physics_process(delta: float) -> void:
	if _ended or not _shot_active:
		return
	_shot_elapsed += delta
	if _shot_elapsed >= SHOT_TIMEOUT_SEC:
		_finish_shot_miss()

func _setup_round() -> void:
	for child : Node in arena_objects.get_children():
		child.queue_free()

	var num_targets : int = 1 if round_num <= 3 else (2 if round_num <= 7 else 3)
	var num_bumpers : int = mini(1 + int(round_num / 2), 6)

	var placed : Array[Vector2] = []
	_targets_left = 0
	for _t : int in num_targets:
		var pos : Vector2 = _pick_free_pos(placed)
		placed.append(pos)
		var target : StaticBody2D = TARGET_SCENE.instantiate() as StaticBody2D
		target.position = pos
		target.add_to_group(&"RicochetTarget")
		arena_objects.add_child(target)
		target.reset_physics_interpolation()
		var sprite : Sprite2D = target.get_child(0) as Sprite2D
		var label : Label = target.get_child(1) as Label
		sprite.modulate = Color(1.0, 0.25, 0.35)
		label.hide()
		_targets_left += 1

	var rotations : Array[int] = [0, 90, 180, 270]
	for b : int in num_bumpers:
		var pos : Vector2 = _pick_free_pos(placed)
		placed.append(pos)
		var use_tri : bool = (b % 2 == 1)
		var bumper_scene : PackedScene = TRIANGLE_BUMPER_SCENE if use_tri else SQUARE_BUMPER_SCENE
		var bumper : StaticBody2D = bumper_scene.instantiate() as StaticBody2D
		bumper.position = pos
		arena_objects.add_child(bumper)
		bumper.reset_physics_interpolation()
		var sprite : Sprite2D = bumper.get_child(0) as Sprite2D
		var label : Label = bumper.get_child(1) as Label
		sprite.modulate = Color(0.28, 0.32, 0.35)
		label.hide()
		if use_tri:
			var rot_rad : float = deg_to_rad(float(rotations.pick_random()))
			sprite.rotate(rot_rad)
			var coll : Node2D = bumper.get_child(2) as Node2D
			if coll:
				coll.rotate(rot_rad)

func _pick_free_pos(placed : Array[Vector2]) -> Vector2:
	for _attempt : int in 30:
		var candidate : Vector2 = Vector2(randf_range(160.0, 840.0), randf_range(350.0, 1350.0))
		var ok : bool = true
		for other : Vector2 in placed:
			if candidate.distance_to(other) < MIN_CELL_SPACING:
				ok = false
				break
		if ok:
			return candidate
	return Vector2(randf_range(160.0, 840.0), randf_range(350.0, 1350.0))

func _fire_shot() -> void:
	var aim_dir : Vector2 = trajectory_line.get_forward_direction()
	trajectory_line.hide()
	launch_shot(aim_dir)

func launch_shot(aim_dir : Vector2) -> void:
	if _shot_active or _ended:
		return
	_shot_active = true
	_shot_elapsed = 0.0
	_bank_count = 0

	var ball : Ball = BALL_SCENE.instantiate() as Ball
	ball.collision_mask = GameConfig.MASK_BALL
	ball.global_position = trajectory_line.global_position
	ball.speed = SHOT_SPEED
	ball.direction = aim_dir.normalized()
	ball.velocity = ball.direction * ball.speed
	add_child(ball)
	ball.reset_physics_interpolation()
	ball.collided.connect(_on_ball_collided.bind(ball))
	_active_ball = ball

func _on_ball_collided(collider : Node2D, ball : Ball) -> void:
	if _ended or not _shot_active or not is_instance_valid(ball):
		return
	if collider is BbModPlayer:
		_finish_shot_miss()
		return
	if collider.is_in_group(&"RicochetTarget"):
		var target : StaticBody2D = collider as StaticBody2D
		var mult : int = _bank_count + 1
		var pts : int = 10 * mult
		score += pts
		_targets_left -= 1
		_shatter_target(target)
		if mult > 1:
			ui.show_feedback("+%d (x%d!)" % [pts, mult], global._choose_color())
		else:
			ui.show_feedback("+%d" % pts, global._choose_color())
		if _targets_left <= 0:
			_finish_round_clear()
		return
	# Wall or bumper bounce increments the bank-shot multiplier
	_bank_count += 1

func _finish_round_clear() -> void:
	_shot_active = false
	_round_clearing = true
	if is_instance_valid(_active_ball):
		_active_ball.queue_free()
		_active_ball = null
	ui.show_feedback("Clear!", global._choose_color())
	await get_tree().create_timer(0.55).timeout
	if _ended:
		return
	round_num += 1
	_setup_round()
	_round_clearing = false

func _finish_shot_miss() -> void:
	_shot_active = false
	if is_instance_valid(_active_ball):
		_active_ball.queue_free()
		_active_ball = null
	lives -= 1
	if not _ended:
		ui.show_feedback("Miss!", Color(1.0, 0.25, 0.35))

func _shatter_target(target : StaticBody2D) -> void:
	target.collision_layer = 0
	target.collision_mask = 0
	var sprite : Sprite2D = target.get_child(0) as Sprite2D
	var mat : ShaderMaterial = ShaderMaterial.new()
	mat.shader = BREAK_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	sprite.material = mat
	var tween : Tween = create_tween()
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(target.queue_free)
