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

const BALL_SKIN_SHADER : Shader = preload("res://Assets/Shaders/ball_skin.gdshader")
const BALL_TRAIL_DOT_SHADER : Shader = preload("res://Assets/Shaders/ball_trail_dot.gdshader")
const TRAIL_SEGMENTS : int = 4
const TRAIL_SCALES : Array[float] = [0.86, 0.70, 0.54, 0.38]
const BASE_SPAWN_INTERVAL : float = 0.05

var _base_speed : int = 900
var speed_multiplier : float = 1.0

var ball_positions : Array[Vector2] = []
var ball_prev_positions : Array[Vector2] = []
var ball_velocities : Array[Vector2] = []
var ball_states : Array[BB_STATES] = []
var ball_wall_bounces : Array[int] = []
var _active_count : int = 0
var _probe : CharacterBody2D
var _multimesh : MultiMesh
var _ball_multi_mesh_node : MultiMeshInstance2D
var _trail_multimesh : MultiMesh = null
var _trail_node : MultiMeshInstance2D = null
var _trail_id : int = 0
var _trail_history : PackedVector2Array = PackedVector2Array()
var _ball_buf : PackedFloat32Array = PackedFloat32Array()
var _trail_buf : PackedFloat32Array = PackedFloat32Array()
var _trail_tick : int = 0

var _balls_to_spawn : int = 0
var _spawn_pos : Vector2 = Vector2.ZERO
var _spawn_dir : Vector2 = Vector2.ZERO
var _spawn_index : int = 0
var _spawn_accum : float = 0.0

var new_pad_x_pos : int
var get_pad_pos : bool = false
var got_pad_pos : bool = false
var move_paddle : bool = false

func _ready() -> void:
	modulate = global._choose_color()
	_probe = $Probe
	_probe.collision_mask = GameConfig.MASK_ALL
	_probe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball_multi_mesh_node = $BallMultiMesh
	_ball_multi_mesh_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin_id : int = ProgressionManager.get_selected("ball_skin")
	if skin_id > 0:
		var mat : ShaderMaterial = ShaderMaterial.new()
		mat.shader = BALL_SKIN_SHADER
		mat.set_shader_parameter("skin_id", skin_id)
		_ball_multi_mesh_node.material = mat
	_setup_multimesh()
	_setup_trail_multimesh()

func _spawn_interval() -> float:
	return BASE_SPAWN_INTERVAL * 2.0 if _trail_id > 0 else BASE_SPAWN_INTERVAL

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
	mm.custom_aabb = AABB(Vector3(-100.0, -100.0, -10.0), Vector3(1200.0, 2300.0, 20.0))
	_ball_buf = _resize_mm_buffer(PackedFloat32Array(), INITIAL_POOL)
	mm.buffer = _ball_buf
	mm.visible_instance_count = 0
	_ball_multi_mesh_node.multimesh = mm
	_ball_multi_mesh_node.texture = preload("res://Assets/Ball/ball.png")
	_multimesh = mm
	if global.shadows_enabled and not SaveManager.amoled_mode:
		var shadow_node : MultiMeshInstance2D = MultiMeshInstance2D.new()
		shadow_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		shadow_node.position = Vector2(3.0, 5.0)
		shadow_node.texture = _ball_multi_mesh_node.texture
		shadow_node.modulate = Color(0.0, 0.0, 0.0, 0.14)
		shadow_node.multimesh = _multimesh
		add_child(shadow_node)
		move_child(shadow_node, 0)

func _setup_trail_multimesh() -> void:
	_trail_id = ProgressionManager.get_selected("ball_trail")
	if _trail_id <= 0:
		return
	_trail_node = MultiMeshInstance2D.new()
	_trail_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trail_node.texture = preload("res://Assets/Ball/ball.png")
	_trail_node.modulate = ShopCatalog.get_trail_color(_trail_id, global._choose_color())
	_trail_node.modulate.a = 0.72 if _trail_id == 4 or _trail_id == 5 else (0.50 if _trail_id == 2 else 0.65)
	var tmat : ShaderMaterial = ShaderMaterial.new()
	tmat.shader = BALL_TRAIL_DOT_SHADER
	tmat.set_shader_parameter("trail_id", _trail_id)
	_trail_node.material = tmat
	var mm : MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.mesh = _multimesh.mesh
	mm.instance_count = INITIAL_POOL * TRAIL_SEGMENTS
	mm.custom_aabb = AABB(Vector3(-100.0, -100.0, -10.0), Vector3(1200.0, 2300.0, 20.0))
	_trail_buf = _resize_mm_buffer(PackedFloat32Array(), INITIAL_POOL * TRAIL_SEGMENTS)
	mm.buffer = _trail_buf
	mm.visible_instance_count = 0
	_trail_node.multimesh = mm
	_trail_multimesh = mm
	add_child(_trail_node)
	move_child(_trail_node, 0)

func _resize_mm_buffer(buf : PackedFloat32Array, new_instances : int) -> PackedFloat32Array:
	buf.resize(new_instances * 8)
	return buf

var _hit_this_tick : bool = false

func _process(_delta: float) -> void:
	if _active_count > 0:
		_update_multimesh()

func _physics_process(delta: float) -> void:
	if _active_count == 0 and _spawn_index >= _balls_to_spawn:
		bb_mod_player.set_portal_state(0)
		return
	_hit_this_tick = false
	for k : int in _active_count:
		ball_prev_positions[k] = ball_positions[k]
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
	if _spawn_index < _balls_to_spawn:
		_spawn_accum += delta
		var interval : float = _spawn_interval()
		while _spawn_accum >= interval and _spawn_index < _balls_to_spawn:
			_spawn_accum -= interval
			_spawn_next_ball(_spawn_accum)
	if _trail_multimesh != null:
		_trail_tick += 1
		var shift_interval : int = 3 if _trail_id == 3 else 2
		if (_trail_tick % shift_interval) == 0:
			for i : int in _active_count:
				var h_base : int = i * TRAIL_SEGMENTS
				for s : int in range(TRAIL_SEGMENTS - 1, 0, -1):
					_trail_history[h_base + s] = _trail_history[h_base + s - 1]
				_trail_history[h_base] = ball_positions[i]
	if _hit_this_tick:
		global.vibrate(5, 0.1)
	if move_paddle and got_pad_pos:
		bb_mod_player._move_paddle(new_pad_x_pos)
		move_paddle = false
		got_pad_pos = false
	_update_portal_state()

func _update_portal_state() -> void:
	if _spawn_index < _balls_to_spawn:
		bb_mod_player.set_portal_state(1)
		return
	for i : int in _active_count:
		if ball_states[i] == BB_STATES.Stop:
			bb_mod_player.set_portal_state(-1)
			return
	bb_mod_player.set_portal_state(0)

func _step_moving_ball(i : int, delta : float) -> void:
	var cur_pos : Vector2 = ball_positions[i]
	var step_vec : Vector2 = ball_velocities[i] * delta
	var next_pos : Vector2 = cur_pos + step_vec
	if cur_pos.x > 30.0 and cur_pos.x < 970.0 and cur_pos.y > 180.0 and cur_pos.y < 1900.0 \
			and next_pos.x > 30.0 and next_pos.x < 970.0 and next_pos.y > 180.0 and next_pos.y < 1900.0 \
			and not level.brick_field.has_brick_near(next_pos):
		ball_positions[i] = next_pos
		return
	_probe.global_position = cur_pos
	var remaining : Vector2 = step_vec
	var hits : int = 0
	while hits < 3:
		var collision : KinematicCollision2D = _probe.move_and_collide(remaining)
		if not collision:
			break
		hits += 1
		_hit_this_tick = true
		var body : Node2D = collision.get_collider()
		if body is BbModPlayer:
			ball_states[i] = BB_STATES.Stop
			break
		if body.is_in_group(GameConfig.GROUP_BRICK):
			level._reduce_block_hp(body)
			ball_wall_bounces[i] = 0
			ball_velocities[i] = ball_velocities[i].bounce(collision.get_normal()).normalized() * _base_speed
		else:
			var normal : Vector2 = collision.get_normal()
			ball_velocities[i] = ball_velocities[i].bounce(normal).normalized() * _base_speed
			if absf(normal.x) > 0.5 and ball_velocities[i].y >= 0.0:
				ball_wall_bounces[i] += 1
			else:
				ball_wall_bounces[i] = 0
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
	if vel.y >= 0.0 and ball_wall_bounces[i] >= GameConfig.BB_WALL_STALL_BOUNCE_LIMIT:
		var shallow_y : float = speed * sin(deg_to_rad(GameConfig.BB_WALL_STALL_SHALLOW_DEG))
		if absf(vel.y) < shallow_y:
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
		var new_count : int = mini(MAX_POOL, maxi(_active_count, _multimesh.instance_count * 2))
		_multimesh.instance_count = new_count
		_ball_buf = _resize_mm_buffer(_ball_buf, new_count)
	var frac : float = Engine.get_physics_interpolation_fraction()
	for i : int in _active_count:
		var p : Vector2 = ball_prev_positions[i].lerp(ball_positions[i], frac)
		var b : int = i * 8
		_ball_buf[b] = 1.0
		_ball_buf[b + 1] = 0.0
		_ball_buf[b + 2] = 0.0
		_ball_buf[b + 3] = p.x
		_ball_buf[b + 4] = 0.0
		_ball_buf[b + 5] = 1.0
		_ball_buf[b + 6] = 0.0
		_ball_buf[b + 7] = p.y
	_multimesh.visible_instance_count = _active_count
	_multimesh.buffer = _ball_buf
	if _trail_multimesh != null:
		var active_segs : int = 4 if _active_count < 100 else (2 if _active_count <= 250 else 1)
		var needed : int = _active_count * active_segs
		if needed > _trail_multimesh.instance_count:
			var new_t : int = mini(MAX_POOL * TRAIL_SEGMENTS, maxi(needed, _trail_multimesh.instance_count * 2))
			_trail_multimesh.instance_count = new_t
			_trail_buf = _resize_mm_buffer(_trail_buf, new_t)
		var scale_mult : float = 1.2 if (_trail_id == 4 or _trail_id == 2) else (0.95 if _trail_id == 5 else 1.0)
		for i : int in _active_count:
			var h_base : int = i * TRAIL_SEGMENTS
			for s : int in active_segs:
				var sc : float = TRAIL_SCALES[s] * scale_mult
				var hp : Vector2 = _trail_history[h_base + s]
				var tb : int = (i * active_segs + s) * 8
				_trail_buf[tb] = sc
				_trail_buf[tb + 1] = 0.0
				_trail_buf[tb + 2] = 0.0
				_trail_buf[tb + 3] = hp.x
				_trail_buf[tb + 4] = 0.0
				_trail_buf[tb + 5] = sc
				_trail_buf[tb + 6] = 0.0
				_trail_buf[tb + 7] = hp.y
		_trail_multimesh.visible_instance_count = needed
		_trail_multimesh.buffer = _trail_buf

func _make_balls(num_of_balls: int, pos : Vector2, dir : Vector2) -> void:
	audio_manager.ball_spawn.play()
	_balls_to_spawn = num_of_balls
	_spawn_pos = pos
	_spawn_dir = dir.normalized()
	_spawn_index = 0
	_spawn_accum = 0.0
	get_pad_pos = true
	_spawn_next_ball(0.0)

func _spawn_next_ball(overshoot_sec : float = 0.0) -> void:
	if _spawn_index >= _balls_to_spawn:
		return
	var idx : int = _get_pooled_ball()
	if idx == -1:
		return
	var start_pos : Vector2 = _spawn_pos + _spawn_dir * (float(_base_speed) * overshoot_sec)
	ball_positions[idx] = start_pos
	ball_prev_positions[idx] = start_pos - _spawn_dir * (float(_base_speed) / 60.0)
	var h_base : int = idx * TRAIL_SEGMENTS
	for s : int in TRAIL_SEGMENTS:
		_trail_history[h_base + s] = start_pos
	ball_velocities[idx] = _spawn_dir * _base_speed
	ball_states[idx] = BB_STATES.Move
	ball_wall_bounces[idx] = 0
	_active_count += 1
	_spawn_index += 1
	if _spawn_index == _balls_to_spawn:
		move_paddle = true
		all_balls_spawned.emit()

func _get_pooled_ball() -> int:
	if _active_count >= MAX_POOL:
		return -1
	if _active_count >= ball_positions.size():
		ball_positions.append(Vector2.ZERO)
		ball_prev_positions.append(Vector2.ZERO)
		ball_velocities.append(Vector2.ZERO)
		ball_states.append(BB_STATES.Move)
		ball_wall_bounces.append(0)
		var old_len : int = _trail_history.size()
		_trail_history.resize(old_len + TRAIL_SEGMENTS)
		for s : int in TRAIL_SEGMENTS:
			_trail_history[old_len + s] = Vector2.ZERO
	return _active_count

func retrieve_all_balls() -> void:
	for i : int in _active_count:
		ball_states[i] = BB_STATES.Stop
		ball_velocities[i] = ball_positions[i].direction_to(bb_mod_player.trajectory.global_position) * _base_speed

func _return_to_pool(idx: int) -> void:
	ball_positions[idx] = Vector2(-1000, -1000)
	ball_velocities[idx] = Vector2.ZERO
	_active_count -= 1
	if idx < _active_count:
		ball_positions[idx] = ball_positions[_active_count]
		ball_prev_positions[idx] = ball_prev_positions[_active_count]
		ball_velocities[idx] = ball_velocities[_active_count]
		ball_states[idx] = ball_states[_active_count]
		ball_wall_bounces[idx] = ball_wall_bounces[_active_count]
		var dst : int = idx * TRAIL_SEGMENTS
		var src : int = _active_count * TRAIL_SEGMENTS
		for s : int in TRAIL_SEGMENTS:
			_trail_history[dst + s] = _trail_history[src + s]
	if _active_count == 0:
		_multimesh.visible_instance_count = 0
		if _trail_multimesh != null:
			_trail_multimesh.visible_instance_count = 0

func is_empty() -> bool:
	return _active_count == 0 and _spawn_index >= _balls_to_spawn

func cancel_spawning() -> void:
	_balls_to_spawn = 0
	_spawn_index = 0
	_spawn_accum = 0.0
	timer.stop()

func clean_up() -> void:
	cancel_spawning()
	for i : int in range(_active_count - 1, -1, -1):
		_return_to_pool(i)
