extends Entity

class_name Ball

signal collided(collider : Node2D)

const BALL_SKIN_SHADER : Shader = preload("res://Assets/Shaders/ball_skin.gdshader")
const BALL_TRAIL_SHADER : Shader = preload("res://Assets/Shaders/ball_trail.gdshader")
const TRAIL_MAX_POINTS : int = 26
const PADDLE_HALF_WIDTH : float = 80.0
const MAX_PADDLE_BOUNCE_DEG : float = 65.0

var original_position : Vector2 = Vector2.ZERO
var player : Player
var enforce_min_vertical : bool = true
var _last_collider_id : int = 0
var _last_normal : Vector2 = Vector2.ZERO
var _trail : Line2D = null
var _trail_id : int = 0
var _trail_max_points : int = TRAIL_MAX_POINTS

func _ready() -> void:
	super._ready()
	var skin_id : int = ProgressionManager.get_selected("ball_skin")
	var sprite : Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		DropShadowHelper.attach(sprite, Vector2(3.0, 5.0), 0.16)
		if skin_id > 0:
			var mat : ShaderMaterial = ShaderMaterial.new()
			mat.shader = BALL_SKIN_SHADER
			mat.set_shader_parameter("skin_id", skin_id)
			sprite.material = mat
	_trail_id = ProgressionManager.get_selected("ball_trail")
	if _trail_id > 0:
		_trail = Line2D.new()
		_trail.top_level = true
		_trail.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
		_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
		match _trail_id:
			1:
				_trail.width = 20.0
				_trail_max_points = 32
			2:
				_trail.width = 26.0
				_trail_max_points = 30
			3:
				_trail.width = 18.0
				_trail_max_points = 28
			4:
				_trail.width = 32.0
				_trail_max_points = 24
			5:
				_trail.width = 16.0
				_trail_max_points = 22
			6:
				_trail.width = 20.0
				_trail_max_points = 24
			7:
				_trail.width = 24.0
				_trail_max_points = 26
			8:
				_trail.width = 26.0
				_trail_max_points = 26
			9:
				_trail.width = 22.0
				_trail_max_points = 30
			_:
				_trail.width = 20.0
				_trail_max_points = TRAIL_MAX_POINTS
		var curve : Curve = Curve.new()
		curve.add_point(Vector2(0.0, 0.15 if _trail_id == 8 or _trail_id == 3 else 0.05))
		curve.add_point(Vector2(1.0, 1.0))
		_trail.width_curve = curve
		_trail.default_color = ShopCatalog.get_trail_color(_trail_id, global._choose_color())
		var tmat : ShaderMaterial = ShaderMaterial.new()
		tmat.shader = BALL_TRAIL_SHADER
		tmat.set_shader_parameter("trail_id", _trail_id)
		_trail.material = tmat
		add_child(_trail)

func _physics_process(delta: float) -> void:
	if _trail != null:
		if _trail.get_point_count() > 0:
			var last_pt : Vector2 = _trail.get_point_position(_trail.get_point_count() - 1)
			if last_pt.distance_to(global_position) > 120.0:
				_trail.clear_points()
		_trail.add_point(global_position)
		while _trail.get_point_count() > _trail_max_points:
			_trail.remove_point(0)
	var remaining : Vector2 = velocity * delta
	for _step : int in 2:
		collision_info = move_and_collide(remaining)
		if collision_info == null:
			if _step == 0:
				_last_collider_id = 0
				_last_normal = Vector2.ZERO
			break
		var collider : Node2D = collision_info.get_collider() as Node2D
		if collider == null:
			break
		var normal : Vector2 = collision_info.get_normal()
		var col_id : int = collider.get_instance_id()
		var is_new_hit : bool = (col_id != _last_collider_id) or (normal.dot(_last_normal) < 0.5)
		if collider is Player:
			if is_new_hit:
				_last_collider_id = col_id
				_last_normal = normal
				global.vibrate(5, 0.3)
				_bounce_off_paddle(collider as Player)
				collided.emit(collider)
			else:
				_separate_from_paddle(collider as Player)
				break
		else:
			if collision_info.get_depth() > 0.0:
				global_position += normal * collision_info.get_depth()
			if is_new_hit or velocity.dot(normal) < 0.0:
				_move()
			if is_new_hit:
				_last_collider_id = col_id
				_last_normal = normal
				global.vibrate(5, 0.3)
				collided.emit(collider)
		var rem_len : float = maxf(remaining.length() - collision_info.get_travel().length(), 0.0)
		if rem_len < 0.5:
			break
		remaining = direction * rem_len

func _move() -> void:
	direction = (direction.bounce(collision_info.get_normal())).normalized()
	if enforce_min_vertical and abs(direction.y) < 0.12:
		var y_sign : float = signf(direction.y)
		if y_sign == 0.0:
			y_sign = 1.0
		direction.y = y_sign * 0.12
		var x_sign : float = signf(direction.x)
		if x_sign == 0.0:
			x_sign = 1.0
		direction.x = x_sign * sqrt(maxf(0.0, 1.0 - direction.y * direction.y))
		direction = direction.normalized()
	velocity = direction * speed

func _bounce_off_paddle(paddle : Player) -> void:
	_separate_from_paddle(paddle)
	var hit_offset : float = clampf((global_position.x - paddle.global_position.x) / PADDLE_HALF_WIDTH, -1.0, 1.0)
	var bounce_angle : float = hit_offset * deg_to_rad(MAX_PADDLE_BOUNCE_DEG)
	direction = Vector2(sin(bounce_angle), -cos(bounce_angle)).normalized()
	velocity = direction * speed
	VfxHelper.squash_paddle(paddle)
	VfxHelper.spawn_ring(get_parent(), global_position, global._choose_color(), 42.0, 0.18, 3.0)

func _separate_from_paddle(paddle : Player) -> void:
	var min_top_y : float = paddle.global_position.y - 22.0
	if global_position.y > min_top_y:
		global_position.y = min_top_y
	else:
		global_position += collision_info.get_normal() * (collision_info.get_depth() + 1.0)
