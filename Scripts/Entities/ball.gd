extends Entity

class_name Ball

signal collided(collider : Node2D)

var original_position : Vector2 = Vector2.ZERO
var player : Player
var _last_collider_id : int = 0

func _physics_process(delta: float) -> void:
	collision_info = move_and_collide(velocity * delta)
	if collision_info:
		global.vibrate(5, 0.3)
		var collider : Node2D = collision_info.get_collider() as Node2D
		if collider != null and collider.get_instance_id() != _last_collider_id:
			_last_collider_id = collider.get_instance_id()
			_move()
			collided.emit(collider)
	else:
		_last_collider_id = 0

func _move() -> void:
	direction = (direction.bounce(collision_info.get_normal())).normalized()
	velocity = direction * speed
