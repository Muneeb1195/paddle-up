extends Ball

class_name BallBbClassic

signal bb_classic_next_level
signal paddle_hit_progress(hits_left : int)

var level : LevelBbClassic
var hits_per_row : int = 6

# Increments on every paddle hit; triggers level-up every hits_per_row hits.
var _num_of_coll_player : int = 0
var num_of_coll_player : int :
	get:
		return _num_of_coll_player
	set(value):
		_num_of_coll_player = value
		if _num_of_coll_player >= hits_per_row:
			_num_of_coll_player = 0
			bb_classic_next_level.emit()
		else:
			paddle_hit_progress.emit(hits_per_row - _num_of_coll_player)

func reset_hit_counter(new_hits_per_row : int) -> void:
	hits_per_row = maxi(1, new_hits_per_row)
	_num_of_coll_player = 0
	paddle_hit_progress.emit(hits_per_row)

func _ready() -> void:
	super._ready()
	player = get_tree().get_first_node_in_group(GameConfig.GROUP_PLAYER)
	level = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_BB_CLASSIC)
	original_position.y = global_position.y
	collided.connect(_on_collided)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_instance_valid(player):
		original_position.x = player.position.x

func _set_direction_move(aim_direction : Vector2) -> void:
	direction = aim_direction.normalized()
	velocity = direction * speed

func _on_collided(collider : Node2D) -> void:
	if collider is Player:
		num_of_coll_player += 1
	elif collider is StaticBody2D and collider.is_in_group(GameConfig.GROUP_BRICK):
		level._reduce_block_hp(collider as StaticBody2D)
