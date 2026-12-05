extends Ball

class_name BallPong

signal pong_rally_hit
signal player_paddle_hit(predicted_x : float)

var predicted_x_position : float

func _ready() -> void:
	super._ready()
	original_position = global_position
	collided.connect(_on_collided)

func _pong_start(serve_up : bool = false) -> void:
	var spread : float = deg_to_rad(45.0)
	var angle : float = randf_range(-spread, spread)
	direction = Vector2(sin(angle), cos(angle)).normalized()
	if serve_up:
		direction.y = -direction.y
	if abs(direction.y) < 0.35:
		direction.y = sign(direction.y) * 0.35
		direction.x = sign(direction.x) * sqrt(maxf(0.0, 1.0 - direction.y * direction.y))
		direction = direction.normalized()
	velocity = direction * speed
	if serve_up:
		_predict_ball_pos()
		player_paddle_hit.emit(predicted_x_position)
	else:
		predicted_x_position = global_position.x

func _on_collided(collider : Node2D) -> void:
	if collider is Player:
		_predict_ball_pos()
		player_paddle_hit.emit(predicted_x_position)
	if collider is Player or collider is CPU:
		pong_rally_hit.emit()

func _predict_ball_pos() -> void:
	if abs(direction.y) < 0.0001:
		return
	var predicted_x : float = global_position.x + (GameConfig.CPU_PADDLE_Y - global_position.y) / direction.y * direction.x
	predicted_x = pingpong(predicted_x, GameConfig.TABLE_WIDTH - GameConfig.BALL_DIAMETER)
	predicted_x_position = predicted_x
