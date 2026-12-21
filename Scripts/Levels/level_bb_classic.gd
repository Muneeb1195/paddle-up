extends LevelBb

class_name LevelBbClassic

@onready var player : Player = $Player
@onready var trajectory_line : Trajectory = $Player/Trajectory
@onready var ball: BallBbClassic = $Ball
@onready var bb_classic_in_game_ui: BBClassicInGameUi = $BBClassicInGameUI
@onready var audio_manager : Audio = AudioManager

var _level : int = 1
var level : int :
	get :
		return _level
	set(value):
		_level = value
		bb_classic_in_game_ui.score.text = "%2d" % [_level]
var _ball_launched : bool = false
var ball_launched : bool :
	get :
		return _ball_launched
	set(value):
		_ball_launched = value
		set_physics_process(not value)
		if is_instance_valid(player):
			player.full_touch_area = value
var _is_losing : bool = false
var _advancing_row : bool = false
var _match_quest_reported : bool = false

var _lives : int = 3
var lives : int :
	get :
		return _lives
	set(value):
		_lives = value
		bb_classic_in_game_ui.lives.text = "%2d" % [_lives]
		if _lives <= 0:
			_trigger_lose()

func _ready() -> void:
	super._ready()
	player.full_touch_area = false
	brick_field.brick_broken.connect(_on_brick_broken)
	brick_field.hp_variance = 1
	if global.daily_seed != 0:
		brick_field.set_seed(global.daily_seed)
		brick_field.setup_initial_field()
	elif save_manager.bb_clas_dict:
		_load()
	else:
		brick_field.setup_initial_field()
		_save()
	trajectory_line.modulate = global._choose_color()
	ball.paddle_hit_progress.connect(bb_classic_in_game_ui.update_hits_left)
	ball.reset_hit_counter(_hits_for_level(level))

func _hits_for_level(lvl : int) -> int:
	return clampi(6 + int(float(lvl) / 3.0), 6, 18)

func _hp_for_level(lvl : int) -> int:
	return 1 + int(float(lvl) / 3.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		ProgressionManager.save_if_dirty()
		if not ball_launched and not _is_losing and lives > 0:
			_save()

func _exit_tree() -> void:
	ProgressionManager.save_if_dirty()

var _volley_combo : int = 0

func _on_brick_broken() -> void:
	_volley_combo += 1
	ProgressionManager.record_progress(SaveManagerApi.GameKind.BB_CLASSIC, {"bb_classic_bricks": 1}, false)
	if _volley_combo >= 3:
		VfxHelper.show_combo(self, _volley_combo, global._choose_color())
	if brick_field.is_empty():
		VfxHelper.celebrate_clear(self, Vector2(500.0, 900.0), global._choose_color(), "ALL CLEAR!")
		global.camera_kick(6.0)
		global.hit_stop(0.03)

func _physics_process(_delta: float) -> void:
	if not ball_launched and is_instance_valid(ball):
		ball.position.x = player.position.x

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.is_released() and trajectory_line.visible and not ball_launched:
			_shoot()
	elif event is InputEventScreenDrag and not ball_launched:
		_limit_shooting_angle()
	elif event is InputEventMouse:
		if event.is_action_released(&"HoldnShoot") and trajectory_line.visible and not ball_launched:
			_shoot()
		elif event is InputEventMouseMotion and not ball_launched:
			_limit_shooting_angle()

func _shoot() -> void:
	if not is_instance_valid(ball):
		return
	ball._set_direction_move(trajectory_line.get_forward_direction())
	ball_launched = true
	trajectory_line.hide()
	player.set_physics_process(true)

func _limit_shooting_angle() -> void:
	if trajectory_line.is_aim_valid() and not trajectory_line.visible:
		trajectory_line.show()
		player.set_physics_process(false)
	elif not trajectory_line.is_aim_valid() and trajectory_line.visible:
		trajectory_line.hide()
		player.set_physics_process(true)

func _reset() -> void:
	if lives > 0:
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree() or not is_instance_valid(ball):
			return
		ball.set_physics_process(true)
		ball_launched = false
		ball.show()

func _save() -> void:
	if global.daily_seed != 0:
		return
	save_manager.bb_clas_dict = {"bb_clas_stats" : _save_stats(), "bb_clas_bricks" : brick_field.serialize()}
	save_manager.save_dict(SaveManager.GameKind.BB_CLASSIC, save_manager.bb_clas_dict)

func _load() -> void:
	var stats_dict : Dictionary = save_manager.bb_clas_dict["bb_clas_stats"]
	brick_field.deserialize(save_manager.bb_clas_dict["bb_clas_bricks"], int(stats_dict["brick_hp"]))
	_load_stats(stats_dict)
	if brick_field.get_brick_count() == 0:
		brick_field.advance_row()

func _save_stats() -> Dictionary:
	return {
		"level" : level,
		"lives" : lives,
		"brick_hp" : brick_field.block_hp,
		"paddle_pos_x" : player.position.x
	}

func _load_stats(stats_dict : Dictionary) -> void:
	level = stats_dict["level"]
	lives = stats_dict["lives"]
	player.position.x = stats_dict["paddle_pos_x"]

func _reduce_block_hp(block : StaticBody2D) -> void:
	super._reduce_block_hp(block)
	if not _is_losing and not _advancing_row and brick_field.get_brick_count() == 0:
		_on_ball_bb_classic_next_level()

func _on_ball_bb_classic_next_level() -> void:
	if _is_losing or _advancing_row:
		return
	_advancing_row = true
	var next_level : int = level + GameConfig.SCORE_INCREMENT
	var tween : Tween = brick_field.advance_row(_hp_for_level(next_level))
	await tween.finished
	if not is_inside_tree():
		return
	if brick_field.has_reached_lose_row():
		_advancing_row = false
		await _trigger_lose()
		return
	level = next_level
	var prog : Dictionary = {"bb_classic_level": level}
	if not _match_quest_reported:
		_match_quest_reported = true
		prog["bb_classic_matches"] = 1
	ProgressionManager.record_progress(SaveManagerApi.GameKind.BB_CLASSIC, prog, true)
	ProgressionManager.save_if_dirty()
	if is_instance_valid(ball):
		ball.reset_hit_counter(_hits_for_level(level))
	if level % 5 == 0 and lives < 3:
		lives += 1
		audio_manager.play_bonus()
	_save()
	_advancing_row = false

func _trigger_lose() -> void:
	if _is_losing:
		return
	_is_losing = true
	set_process_input(false)
	trajectory_line.hide()
	if is_instance_valid(ball):
		ball.queue_free()
	if global.daily_seed == 0:
		save_manager.delete_save(SaveManager.GameKind.BB_CLASSIC)
	await brick_field.explode_all_bricks()
	if not is_inside_tree():
		return
	ProgressionManager.record_match_end(SaveManagerApi.GameKind.BB_CLASSIC, {
		"bricks_for_xp": brick_field.bricks_broken_this_run,
		"bb_classic_level": level,
		"bb_classic_matches": 0 if _match_quest_reported else 1,
	})
	bb_classic_in_game_ui._on_lose()

func _on_floor_body_entered(body: Node2D) -> void:
	if body is Ball:
		lives -= 1
		if not is_instance_valid(ball):
			return
		ball.hide()
		ball.set_physics_process(false)
		ball.velocity = Vector2.ZERO
		ball.global_position = ball.original_position
		ball.reset_physics_interpolation()
		_reset()
