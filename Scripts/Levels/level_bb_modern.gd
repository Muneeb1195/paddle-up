extends LevelBb

class_name LevelBbModern

@export_group("Ball")

@onready var balls: BallsBb = $BallsBB
@onready var bb_mod_player: BbModPlayer = $BBModPlayer
@onready var trajectory_line : Trajectory = bb_mod_player.trajectory
@onready var level_timer: Timer = $LevelTimer
@onready var bb_modern_in_game_ui: BBModInGameUi = $BBModernInGameUI

var _level : int = 1
var level : int :
	get :
		return _level
	set(value):
		_level = value
		bb_modern_in_game_ui.level.text = "%2d" % [_level]
		_animate_level_label()
var num_of_balls : int = 1
var _level_started : bool = false
var level_started : bool :
	get:
		return _level_started
	set(value):
		_level_started = value
		if value == false:
			_next_level()
		else:
			_shoot()
var _level_transitioning : bool = false
var _match_quest_reported : bool = false
var time : float = 0.0
var _last_displayed_second : int = -1

func _ready() -> void:
	super._ready()
	balls.all_balls_spawned.connect(_on_all_balls_spawned)
	brick_field.brick_broken.connect(_on_brick_broken)
	brick_field.lose_row_y = GameConfig.LOSE_ROW_Y_MODERN
	if global.daily_seed != 0:
		brick_field.set_seed(global.daily_seed)
		brick_field.setup_initial_field()
	elif save_manager.bb_mod_dict.has("bb_mod_stats") and save_manager.bb_mod_dict.has("bb_mod_bricks"):
		_load()
	else:
		brick_field.setup_initial_field()
		_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		ProgressionManager.save_if_dirty()
		if not level_started and not _level_transitioning and not brick_field.has_reached_lose_row():
			_save()

func _exit_tree() -> void:
	ProgressionManager.save_if_dirty()

var _volley_combo : int = 0

func _on_brick_broken() -> void:
	_volley_combo += 1
	ProgressionManager.record_progress(SaveManagerApi.GameKind.BB_MODERN, {"bb_modern_bricks": 1}, false)
	if _volley_combo >= 3:
		VfxHelper.show_combo(self, _volley_combo, global._choose_color())
	if brick_field.is_empty():
		VfxHelper.celebrate_clear(self, Vector2(500.0, 900.0), global._choose_color(), "ALL CLEAR!")
		global.camera_kick(6.0)
		global.hit_stop(0.03)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.is_pressed() and not level_started:
			_limit_shooting_angle()
		elif event.is_released() and trajectory_line.visible and not level_started:
			level_started = true
	if event is InputEventScreenDrag and not level_started:
		_limit_shooting_angle()

func _process(delta: float) -> void:
	_time(delta)
	if balls.is_empty() and not trajectory_line.visible and level_started:
		level_started = false

func _time(delta : float) -> void:
	time += delta
	var total_sec : int = int(time)
	var current_second : int = total_sec % 60
	if current_second != _last_displayed_second:
		_last_displayed_second = current_second
		var hours : int = int(float(total_sec) / 3600.0)
		var minutes : int = int(float(total_sec) / 60.0) % 60
		if hours > 0:
			bb_modern_in_game_ui.time.text = "%dh %02dm" % [hours, minutes]
		else:
			bb_modern_in_game_ui.time.text = "%02d : %02d" % [minutes, current_second]

func _shoot() -> void:
	_volley_combo = 0
	trajectory_line.hide()
	balls._make_balls(num_of_balls,trajectory_line.global_position,trajectory_line.get_forward_direction())

func _on_all_balls_spawned() -> void:
	if level_started:
		level_timer.start()

func _limit_shooting_angle() -> void:
	if trajectory_line.is_aim_valid() and not trajectory_line.visible:
		trajectory_line.show()
	elif not trajectory_line.is_aim_valid() and trajectory_line.visible:
		trajectory_line.hide()

func _next_level() -> void:
	if _level_transitioning:
		return
	_level_transitioning = true
	balls.clean_up()
	balls.speed_multiplier = 1.0
	if bb_modern_in_game_ui.retrieve_balls.visible:
		bb_modern_in_game_ui.retrieve_balls.hide()
		if bb_modern_in_game_ui._pulse_tween:
			bb_modern_in_game_ui._pulse_tween.kill()
			bb_modern_in_game_ui.retrieve_balls.scale = Vector2.ONE
	if level_timer.time_left:
		level_timer.stop()
	set_process_input(false)
	trajectory_line.hide()
	var tween : Tween = brick_field.advance_row()
	await tween.finished
	if not is_inside_tree():
		return
	if brick_field.has_reached_lose_row():
		if global.daily_seed == 0:
			save_manager.delete_save(SaveManager.GameKind.BB_MODERN)
		await brick_field.explode_all_bricks()
		if not is_inside_tree():
			return
		ProgressionManager.record_match_end(SaveManagerApi.GameKind.BB_MODERN, {
			"bricks_for_xp": brick_field.bricks_broken_this_run,
			"bb_modern_level": level,
			"bb_modern_matches": 0 if _match_quest_reported else 1,
		})
		bb_modern_in_game_ui._on_lose()
		_level_transitioning = false
		return
	num_of_balls += GameConfig.SCORE_INCREMENT
	level += GameConfig.SCORE_INCREMENT
	var prog : Dictionary = {"bb_modern_level": level}
	if not _match_quest_reported:
		_match_quest_reported = true
		prog["bb_modern_matches"] = 1
	ProgressionManager.record_progress(SaveManagerApi.GameKind.BB_MODERN, prog, true)
	ProgressionManager.save_if_dirty()
	_save()
	set_process_input(true)
	_level_transitioning = false

func _save() -> void:
	if global.daily_seed != 0:
		return
	save_manager.bb_mod_dict = {"bb_mod_stats": _save_stats(), "bb_mod_bricks" : brick_field.serialize()}
	save_manager.save_dict(SaveManager.GameKind.BB_MODERN, save_manager.bb_mod_dict)

func _load() -> void:
	var stats_dict : Dictionary = save_manager.bb_mod_dict["bb_mod_stats"]
	brick_field.deserialize(save_manager.bb_mod_dict["bb_mod_bricks"], int(stats_dict["brick_hp"]))
	_load_stats(stats_dict)

func _save_stats() -> Dictionary:
	return {
		"level" : level,
		"num_of_balls" : num_of_balls,
		"brick_hp": brick_field.block_hp,
		"paddle_pos_x" : bb_mod_player.paddle.global_position.x,
		"time" : time,
	}

func _load_stats(stats_dict : Dictionary) -> void:
	num_of_balls = stats_dict["num_of_balls"]
	level = stats_dict["level"]
	time = float(stats_dict.get("time", 0.0))
	_last_displayed_second = -1
	bb_mod_player._move_paddle(stats_dict["paddle_pos_x"])


func _on_level_timer_timeout() -> void:
	balls.set_speed_multiplier(GameConfig.BB_MODERN_SPEED_UP_MULT)
	bb_modern_in_game_ui.retrieve_balls.disabled = false
	bb_modern_in_game_ui.retrieve_balls.show()
	_pulse_retrieve_button()

func _animate_level_label() -> void:
	var label : Label = bb_modern_in_game_ui.level
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2(1.5, 1.5)
	label.modulate = Color(1, 0.8, 0.2)
	var tween : Tween = create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(label, "modulate", Color.WHITE, 0.3)

func _pulse_retrieve_button() -> void:
	var btn : Button = bb_modern_in_game_ui.retrieve_balls
	if bb_modern_in_game_ui._pulse_tween:
		bb_modern_in_game_ui._pulse_tween.kill()
	btn.pivot_offset = btn.size / 2.0
	var tween : Tween = create_tween().set_loops()
	tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	bb_modern_in_game_ui._pulse_tween = tween
