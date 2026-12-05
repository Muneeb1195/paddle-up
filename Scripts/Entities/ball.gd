extends Entity

class_name Ball

signal collided(collider : Node2D)

var original_position : Vector2 = Vector2.ZERO
var player : Player
var _last_collider_id : int = 0

func _physics_process(delta: float) -> void:
	collision_info = move_and_collide(velocity * delta)
	if collision_info:
		var collider : Node2D = collision_info.get_collider() as Node2D
		if collider == null:
			return
		var col_id : int = collider.get_instance_id()
		if col_id != _last_collider_id:
			_last_collider_id = col_id
			global.vibrate(5, 0.3)
			if collider is Player:
				_bounce_off_paddle(collider as Player)
			else:
				_move()
			collided.emit(collider)
		elif collider is Player:
			_separate_from_paddle(collider as Player)
	else:
		_last_collider_id = 0

func _move() -> void:
	direction = (direction.bounce(collision_info.get_normal())).normalized()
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
