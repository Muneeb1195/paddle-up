extends Node2D

class_name Trajectory

@export var FORCE : float = 900
const TRAJECTORY_MASK : int = GameConfig.MASK_ALL
const BALL_RADIUS : float = GameConfig.BALL_DIAMETER * 0.5
const STEP_SPACING : float = 56.0
const MAX_BOUNCES : int = 3
const MAX_SEGMENT_LEN : float = 1800.0
const REFINE_LEN : float = 28.0
const SAFE_MARGIN : float = 0.08

var img : CompressedTexture2D = preload("res://Assets/Ball/ball_outline.png")

var _ball_shape : CircleShape2D = CircleShape2D.new()
var _probe : CharacterBody2D
var _cached_points : PackedVector2Array = PackedVector2Array()
var _needs_update : bool = false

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
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_needs_update = true

func _input(event: InputEvent) -> void:
	if (event is InputEventScreenDrag or event is InputEventMouseMotion) and visible:
		_needs_update = true

func _physics_process(_delta: float) -> void:
	if _needs_update:
		_needs_update = false
		_calculate_trajectory()
		queue_redraw()

func _draw() -> void:
	var ball_half : Vector2 = Vector2(BALL_RADIUS, BALL_RADIUS)
	for point : Vector2 in _cached_points:
		draw_texture(img, (point - ball_half).round())

func get_forward_direction() -> Vector2:
	var dir : Vector2 = global_position.direction_to(get_global_mouse_position())
	if dir == Vector2.ZERO:
		return Vector2.UP
	var clamped_angle : float = clampf(dir.angle(), -deg_to_rad(GameConfig.MAX_AIM_ANGLE), -deg_to_rad(GameConfig.MIN_AIM_ANGLE))
	return Vector2.from_angle(clamped_angle)

func is_aim_valid() -> bool:
	return get_global_mouse_position().y < global_position.y

func _calculate_trajectory(override_dir : Vector2 = Vector2.ZERO) -> void:
	_cached_points.clear()
	var dir : Vector2 = override_dir.normalized() if override_dir != Vector2.ZERO else get_forward_direction()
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

	for _bounce : int in MAX_BOUNCES:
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
