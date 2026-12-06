extends Entity

class_name Ball

signal collided(collider : Node2D)

var original_position : Vector2 = Vector2.ZERO
var player : Player
var enforce_min_vertical : bool = true
var _last_collider_id : int = 0
var _last_normal : Vector2 = Vector2.ZERO

func _physics_process(delta: float) -> void:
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
	direction = direction.bounce(collision_info.get_normal()).normalized()
	if direction.y > -0.35:
		direction.y = -0.35
		direction.x = sign(direction.x) * sqrt(maxf(0.0, 1.0 - direction.y * direction.y))
		direction = direction.normalized()
	velocity = direction * speed

func _separate_from_paddle(paddle : Player) -> void:
	var min_top_y : float = paddle.global_position.y - 22.0
	if global_position.y > min_top_y:
		global_position.y = min_top_y
	else:
		global_position += collision_info.get_normal() * (collision_info.get_depth() + 1.0)
