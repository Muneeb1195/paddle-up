extends Node2D

class_name Trajectory

@export var FORCE : float = 900
const TRAJECTORY_MASK : int = GameConfig.MASK_ALL
const BALL_RADIUS : float = GameConfig.BALL_DIAMETER * 0.5
const STEP_SPACING : float = 56.0
const MAX_SEGMENT_LEN : float = 1800.0
const REFINE_LEN : float = 28.0
const SAFE_MARGIN : float = 0.08
const AIM_DEADZONE_RAD : float = 0.00314159 # ~0.18 deg
const FINE_DELTA_RAD : float = 0.0349066 # 2.0 deg
const FAST_DELTA_RAD : float = 0.244346 # 14.0 deg
const MIN_SMOOTH_RATE : float = 7.5
const MAX_SMOOTH_RATE : float = 26.0
const HISTORY_WINDOW_MS : int = 200
const LIFTOFF_LOOKBACK_MS : int = 55
const STEADY_LOOKBACK_MS : int = 140
const STEADY_MAX_DRIFT_RAD : float = 0.020944 # 1.2 deg
const LIFTOFF_SPIKE_MIN_RAD : float = 0.00610865 # 0.35 deg

var max_bounces : int = 3

var img : CompressedTexture2D = preload("res://Assets/Ball/ball_outline.png")

var _ball_shape : CircleShape2D = CircleShape2D.new()
var _probe : CharacterBody2D
var _cached_points : PackedVector2Array = PackedVector2Array()
var _needs_update : bool = false
var _aim_angle : float = -PI * 0.5
var _has_aim : bool = false
var _angle_history_times : PackedInt64Array = PackedInt64Array()
var _angle_history_angles : PackedFloat32Array = PackedFloat32Array()

func _ready() -> void:
	_ball_shape.radius = BALL_RADIUS
	_setup_probe()
	hide()

func _setup_probe() -> void:
	_probe = CharacterBody2D.new()
	_probe.collision_layer = 0
	_probe.collision_mask = TRAJECTORY_MASK
	_probe.safe_margin = SAFE_MARGIN
	_probe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var col_shape : CollisionShape2D = CollisionShape2D.new()
	col_shape.shape = _ball_shape
	_probe.add_child(col_shape)
	add_child(_probe)

	var parent : Node = get_parent()
	while parent:
		if parent is Player:
			_probe.add_collision_exception_with(parent as PhysicsBody2D)
		parent = parent.get_parent()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if visible:
			_aim_angle = _compute_raw_angle()
			_has_aim = true
			_angle_history_times.clear()
			_angle_history_angles.clear()
			_record_angle_sample(Time.get_ticks_msec(), _aim_angle)
			_needs_update = true
		else:
			_cached_points.clear()
			_needs_update = false
			queue_redraw()

func _physics_process(delta: float) -> void:
	if visible:
		var raw_angle : float = _compute_raw_angle()
		var moved : bool = _step_aim(raw_angle, delta, Time.get_ticks_msec())
		if moved:
			_needs_update = true
	if _needs_update:
		_needs_update = false
		_calculate_trajectory()
		queue_redraw()

func _draw() -> void:
	var ball_half : Vector2 = Vector2(BALL_RADIUS, BALL_RADIUS)
	for point : Vector2 in _cached_points:
		draw_texture(img, (point - ball_half).round())

func _compute_raw_angle() -> float:
	var dir : Vector2 = global_position.direction_to(get_global_mouse_position())
	if dir == Vector2.ZERO:
		return -PI * 0.5
	return clampf(dir.angle(), -deg_to_rad(GameConfig.MAX_AIM_ANGLE), -deg_to_rad(GameConfig.MIN_AIM_ANGLE))

func _step_aim(raw_angle : float, delta : float, now_ms : int) -> bool:
	if not _has_aim:
		_aim_angle = raw_angle
		_has_aim = true
		_record_angle_sample(now_ms, _aim_angle)
		return true
	var diff : float = angle_difference(_aim_angle, raw_angle)
	var abs_diff : float = absf(diff)
	if abs_diff < AIM_DEADZONE_RAD:
		_record_angle_sample(now_ms, _aim_angle)
		return false
	var speed_t : float = clampf((abs_diff - FINE_DELTA_RAD) / (FAST_DELTA_RAD - FINE_DELTA_RAD), 0.0, 1.0)
	var smooth_rate : float = lerpf(MIN_SMOOTH_RATE, MAX_SMOOTH_RATE, speed_t)
	var weight : float = 1.0 - exp(-smooth_rate * delta)
	var next_angle : float = lerp_angle(_aim_angle, raw_angle, weight)
	next_angle = clampf(next_angle, -deg_to_rad(GameConfig.MAX_AIM_ANGLE), -deg_to_rad(GameConfig.MIN_AIM_ANGLE))
	var moved : bool = absf(angle_difference(_aim_angle, next_angle)) > 0.0001
	_aim_angle = next_angle
	_record_angle_sample(now_ms, _aim_angle)
	return moved

func _record_angle_sample(now_ms : int, angle : float) -> void:
	_angle_history_times.append(now_ms)
	_angle_history_angles.append(angle)
	while _angle_history_times.size() > 1 and (now_ms - _angle_history_times[0]) > HISTORY_WINDOW_MS:
		_angle_history_times.remove_at(0)
		_angle_history_angles.remove_at(0)

func _sample_angle_at(target_ms : int) -> float:
	if _angle_history_times.is_empty():
		return _aim_angle
	var best_idx : int = 0
	var best_dist : int = absi(_angle_history_times[0] - target_ms)
	for i : int in range(1, _angle_history_times.size()):
		var dist : int = absi(_angle_history_times[i] - target_ms)
		if dist <= best_dist:
			best_dist = dist
			best_idx = i
	return _angle_history_angles[best_idx]

func get_forward_direction(now_ms : int = -1) -> Vector2:
	if not _has_aim:
		return Vector2.from_angle(_compute_raw_angle())
	var t_now : int = now_ms if now_ms >= 0 else Time.get_ticks_msec()
	if _angle_history_times.size() >= 3 and (t_now - _angle_history_times[0]) >= 120:
		var pre_angle : float = _sample_angle_at(t_now - LIFTOFF_LOOKBACK_MS)
		var steady_angle : float = _sample_angle_at(t_now - STEADY_LOOKBACK_MS)
		var was_steady : bool = absf(angle_difference(steady_angle, pre_angle)) < STEADY_MAX_DRIFT_RAD
		var liftoff_spike : bool = absf(angle_difference(pre_angle, _aim_angle)) > LIFTOFF_SPIKE_MIN_RAD
		if was_steady and liftoff_spike:
			return Vector2.from_angle(pre_angle)
	return Vector2.from_angle(_aim_angle)

func is_aim_valid() -> bool:
	return get_global_mouse_position().y < global_position.y

func _calculate_trajectory(override_dir : Vector2 = Vector2.ZERO) -> void:
	_cached_points.clear()
	var dir : Vector2 = override_dir.normalized() if override_dir != Vector2.ZERO else (Vector2.from_angle(_aim_angle) if _has_aim else get_forward_direction())
	var pos : Vector2 = global_position
	var space_state : PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude_rids : Array[RID] = [_probe.get_rid()]

	var parent : Node = get_parent()
	while parent:
		if parent is Player:
			exclude_rids.append((parent as CollisionObject2D).get_rid())
		parent = parent.get_parent()

	var query : PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = _ball_shape
	query.collision_mask = TRAJECTORY_MASK
	query.margin = SAFE_MARGIN
	query.exclude = exclude_rids

	_cached_points.append(Vector2.ZERO)

	for _bounce : int in max_bounces:
		var motion : Vector2 = dir * MAX_SEGMENT_LEN
		query.transform = Transform2D(0.0, pos)
		query.motion = motion
		var cast_res : PackedFloat32Array = space_state.cast_motion(query)
		var safe_frac : float = cast_res[0]

		if safe_frac >= 1.0:
			var end_pos : Vector2 = pos + motion
			if dir.y > 0.0 and end_pos.y > global_position.y:
				end_pos = pos + dir * ((global_position.y - pos.y) / dir.y)
			_append_interpolated_segment(pos, end_pos)
			break

		var coarse_dist : float = maxf(0.0, MAX_SEGMENT_LEN * safe_frac - 2.0)
		var coarse_pos : Vector2 = pos + dir * coarse_dist
		_probe.global_position = coarse_pos
		var col : KinematicCollision2D = _probe.move_and_collide(dir * REFINE_LEN, true)
		if col == null:
			var fallback_end : Vector2 = coarse_pos + dir * REFINE_LEN
			if dir.y > 0.0 and fallback_end.y > global_position.y:
				fallback_end = pos + dir * ((global_position.y - pos.y) / dir.y)
			_append_interpolated_segment(pos, fallback_end)
			break

		var hit_center : Vector2 = coarse_pos + col.get_travel()
		var hit_normal : Vector2 = col.get_normal()
		_append_interpolated_segment(pos, hit_center)

		if col.get_collider() is BbModPlayer:
			break
		if hit_normal == Vector2.ZERO:
			break
		dir = dir.bounce(hit_normal).normalized()
		pos = hit_center + hit_normal * 0.1

	_probe.global_position = global_position

func _append_interpolated_segment(from_world : Vector2, to_world : Vector2) -> void:
	var length : float = from_world.distance_to(to_world)
	if length < 1.0:
		return
	var count : int = maxi(1, int(round(length / STEP_SPACING)))
	for i : int in range(1, count + 1):
		var t : float = float(i) / float(count)
		_cached_points.append(from_world.lerp(to_world, t) - global_position)
