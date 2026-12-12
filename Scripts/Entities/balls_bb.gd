extends Node2D

class_name BallsBb

signal all_balls_spawned

@onready var timer: Timer = $"../BallSpawnTimer"
@onready var bb_mod_player: BbModPlayer = get_tree().get_first_node_in_group(GameConfig.GROUP_BB_MOD_PLAYER)
@onready var level : LevelBbModern = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_BB_MODERN)

var global : Globals = Global
@onready var audio_manager : Audio = AudioManager

enum BB_STATES {Move,Stop}

const MIN_BOUNDS : Vector2 = Vector2(0,150)
const MAX_BOUNDS : Vector2 = Vector2(1000,1950)
const INITIAL_POOL : int = 256
const MAX_POOL : int = 10000
const OFFSCREEN_TRANSFORM : Transform2D = Transform2D(0.0, Vector2(-10000.0, -10000.0))

var _base_speed : int = 900
var speed_multiplier : float = 1.0

var ball_positions : Array[Vector2] = []
var ball_velocities : Array[Vector2] = []
var ball_masks : Array[int] = []
var ball_states : Array[BB_STATES] = []
var ball_wall_bounces : Array[int] = []
var _active_count : int = 0
var _probe : CharacterBody2D
var _multimesh : MultiMesh
var _ball_multi_mesh_node : MultiMeshInstance2D

var _balls_to_spawn : int = 0
var _spawn_pos : Vector2 = Vector2.ZERO
var _spawn_dir : Vector2 = Vector2.ZERO
var _spawn_index : int = 0

var new_pad_x_pos : int
var get_pad_pos : bool = false
var got_pad_pos : bool = false
var move_paddle : bool = false

func _ready() -> void:
	modulate = global._choose_color()
	_probe = $Probe
	_probe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball_multi_mesh_node = $BallMultiMesh
	_ball_multi_mesh_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_setup_multimesh()
	timer.timeout.connect(_on_spawn_timer_timeout)

func _current_speed() -> int:
	return int(_base_speed * speed_multiplier)

func set_speed_multiplier(value: float) -> void:
	speed_multiplier = maxf(value, 0.1)

func _setup_multimesh() -> void:
	var mm : MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	var mesh : ArrayMesh = ArrayMesh.new()
	var arrays : Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([
		Vector2(-10.0, -10.0),
		Vector2(10.0, -10.0),
		Vector2(10.0, 10.0),
		Vector2(-10.0, 10.0),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mm.mesh = mesh
	mm.instance_count = INITIAL_POOL
	for i : int in INITIAL_POOL:
		mm.set_instance_transform_2d(i, OFFSCREEN_TRANSFORM)
	mm.visible_instance_count = 0
	_ball_multi_mesh_node.multimesh = mm
	_ball_multi_mesh_node.texture = preload("res://Assets/Ball/ball.png")
	_multimesh = mm

func _physics_process(delta: float) -> void:
	if _active_count == 0:
		return
	var steps : int = maxi(1, ceili(speed_multiplier))
	var sub_delta : float = (delta * speed_multiplier) / float(steps)
	for _s : int in steps:
		var i : int = _active_count - 1
		while i >= 0:
			if ball_states[i] == BB_STATES.Move:
				_step_moving_ball(i, sub_delta)
			elif ball_states[i] == BB_STATES.Stop:
				_step_returning_ball(i, sub_delta)
			i -= 1
	_update_multimesh()
	if move_paddle and got_pad_pos:
		bb_mod_player._move_paddle(new_pad_x_pos)
		move_paddle = false
		got_pad_pos = false

func _step_moving_ball(i : int, delta : float) -> void:
	_probe.global_position = ball_positions[i]
	_probe.collision_mask = ball_masks[i]
	var remaining : Vector2 = ball_velocities[i] * delta
	var hits : int = 0
	while hits < 3:
		var collision : KinematicCollision2D = _probe.move_and_collide(remaining)
		if not collision:
			break
		hits += 1
		global.vibrate(5, 0.1)
		var body : Node2D = collision.get_collider()
		if body is BbModPlayer:
			ball_states[i] = BB_STATES.Stop
			ball_masks[i] = 0
			break
		if body.is_in_group(GameConfig.GROUP_BRICK):
			level._reduce_block_hp(body)
			ball_wall_bounces[i] = 0
			ball_velocities[i] = ball_velocities[i].bounce(collision.get_normal()).normalized() * _base_speed
		else:
			ball_wall_bounces[i] += 1
			ball_velocities[i] = ball_velocities[i].bounce(collision.get_normal()).normalized() * _base_speed
			_apply_wall_anti_stall(i)
		remaining = collision.get_remainder().bounce(collision.get_normal())
		if remaining.length() < 1.0:
			break
	ball_positions[i] = _probe.global_position
	_clamp_bounds(i)

func _apply_wall_anti_stall(i : int) -> void:
	var vel : Vector2 = ball_velocities[i]
	var speed : float = float(_base_speed)
	var min_y : float = speed * sin(deg_to_rad(GameConfig.BB_MIN_WALL_BOUNCE_ANGLE_DEG))
	if absf(vel.y) < min_y:
		var y_sign : float = 1.0 if vel.y >= 0.0 else -1.0
		var x_sign : float = 1.0 if vel.x >= 0.0 else -1.0
		vel.y = y_sign * min_y
		vel.x = x_sign * sqrt(maxf(speed * speed - vel.y * vel.y, 0.0))
	if ball_wall_bounces[i] >= GameConfig.BB_WALL_STALL_BOUNCE_LIMIT:
		var nudge_rad : float = deg_to_rad(GameConfig.BB_WALL_STALL_NUDGE_DEG)
		var rot : float = nudge_rad if vel.x >= 0.0 else -nudge_rad
		var nudged : Vector2 = vel.rotated(rot)
		if (vel.x >= 0.0 and nudged.x > 0.0) or (vel.x < 0.0 and nudged.x < 0.0):
			vel = nudged
	ball_velocities[i] = vel.normalized() * speed

func _step_returning_ball(i : int, delta : float) -> void:
	var target : Vector2 = bb_mod_player.trajectory.global_position
	var dir : Vector2 = ball_positions[i].direction_to(target)
	ball_velocities[i] = lerp(ball_velocities[i], dir * _base_speed, clampf(5.0 * delta, 0.0, 1.0))
	ball_positions[i] += ball_velocities[i] * delta
	if get_pad_pos:
		new_pad_x_pos = int(ball_positions[i].x)
		get_pad_pos = false
		got_pad_pos = true
	if ball_positions[i].distance_to(target) < 20.0:
		_return_to_pool(i)
	else:
		_clamp_bounds(i)

func _clamp_bounds(idx: int) -> void:
	if ball_positions[idx].x < MIN_BOUNDS.x:
		ball_positions[idx].x = MIN_BOUNDS.x
		ball_velocities[idx].x = abs(ball_velocities[idx].x)
	elif ball_positions[idx].x > MAX_BOUNDS.x:
		ball_positions[idx].x = MAX_BOUNDS.x
		ball_velocities[idx].x = -abs(ball_velocities[idx].x)
	if ball_positions[idx].y < MIN_BOUNDS.y:
		ball_positions[idx].y = MIN_BOUNDS.y
		ball_velocities[idx].y = abs(ball_velocities[idx].y)
	elif ball_positions[idx].y > MAX_BOUNDS.y:
		ball_positions[idx].y = MAX_BOUNDS.y
		ball_velocities[idx].y = -abs(ball_velocities[idx].y)

func _update_multimesh() -> void:
	if _active_count > _multimesh.instance_count:
		var old_count : int = _multimesh.instance_count
		_multimesh.instance_count = mini(MAX_POOL, maxi(_active_count, old_count * 2))
		for i : int in range(old_count, _multimesh.instance_count):
			_multimesh.set_instance_transform_2d(i, OFFSCREEN_TRANSFORM)
	for i : int in _active_count:
		_multimesh.set_instance_transform_2d(i, Transform2D(0, ball_positions[i]))
	_multimesh.visible_instance_count = _active_count

func _make_balls(num_of_balls: int, pos : Vector2, dir : Vector2) -> void:
	audio_manager.ball_spawn.play()
	_balls_to_spawn = num_of_balls
	_spawn_pos = pos
	_spawn_dir = dir
	_spawn_index = 0
	get_pad_pos = true
	_spawn_next_ball()

func _on_spawn_timer_timeout() -> void:
	_spawn_next_ball()

func _spawn_next_ball() -> void:
	if _spawn_index >= _balls_to_spawn:
		return
	var idx : int = _get_pooled_ball()
	if idx == -1:
		return
	ball_positions[idx] = _spawn_pos
	ball_velocities[idx] = _spawn_dir.normalized() * _base_speed
	ball_masks[idx] = GameConfig.MASK_ALL
	ball_states[idx] = BB_STATES.Move
	ball_wall_bounces[idx] = 0
	_active_count += 1
	_spawn_index += 1
	if _spawn_index == _balls_to_spawn:
		move_paddle = true
		all_balls_spawned.emit()
	if _spawn_index < _balls_to_spawn:
		timer.start()

func _get_pooled_ball() -> int:
	if _active_count >= MAX_POOL:
		return -1
	if _active_count >= ball_positions.size():
		ball_positions.append(Vector2.ZERO)
		ball_velocities.append(Vector2.ZERO)
		ball_masks.append(GameConfig.MASK_ALL)
		ball_states.append(BB_STATES.Move)
		ball_wall_bounces.append(0)
	return _active_count

func retrieve_all_balls() -> void:
	for i : int in _active_count:
		ball_masks[i] = 0
		ball_states[i] = BB_STATES.Stop
		ball_velocities[i] = ball_positions[i].direction_to(bb_mod_player.trajectory.global_position) * _base_speed

func _return_to_pool(idx: int) -> void:
	ball_positions[idx] = Vector2(-1000, -1000)
	ball_velocities[idx] = Vector2.ZERO
	_active_count -= 1
	if idx < _active_count:
		ball_positions[idx] = ball_positions[_active_count]
		ball_velocities[idx] = ball_velocities[_active_count]
		ball_masks[idx] = ball_masks[_active_count]
		ball_states[idx] = ball_states[_active_count]
		ball_wall_bounces[idx] = ball_wall_bounces[_active_count]
	if _active_count < _multimesh.instance_count:
		_multimesh.set_instance_transform_2d(_active_count, OFFSCREEN_TRANSFORM)
	if _active_count == 0:
		_multimesh.visible_instance_count = 0

func is_empty() -> bool:
	return _active_count == 0 and _spawn_index >= _balls_to_spawn

func cancel_spawning() -> void:
	_balls_to_spawn = 0
	_spawn_index = 0
	timer.stop()

func clean_up() -> void:
	cancel_spawning()
	for i : int in range(_active_count - 1, -1, -1):
		_return_to_pool(i)
