extends Node2D

class_name LevelPong

enum DIFFICULTY {Easy,Medium,Hard}
@export var difficulty : DIFFICULTY

@onready var pong_table: PongTable = $PongTable
@onready var player: Player = $Player
@onready var ball: BallPong = $Ball
@onready var enemy: CPU = $Enemy
@onready var global : Globals = Global
@onready var audio_manager : Audio = AudioManager
@onready var pong_in_game_ui: PongUI = $PongInGameUI

var _cpu_points : int = 0
var cpu_points : int:
	get :
		return _cpu_points
	set(value):
		_cpu_points = value
		pong_in_game_ui.cpu_points.text = "CPU: %2d" % [_cpu_points]
		_flash_score(true)
		if _cpu_points >= GameConfig.MAX_POINTS:
			ProgressionManager.record_match_end(SaveManagerApi.GameKind.PONG, {
				"won": false,
				"pong_wins": 0,
				"pong_max_rally": _max_rally,
				"difficulty": int(difficulty),
			})
			pong_in_game_ui._display_lose_screen()
var _player_points : int = 0
var player_points : int :
	get :
		return _player_points
	set(value):
		_player_points = value
		pong_in_game_ui.player_points.text = "You: %2d" % [_player_points]
		_flash_score(false)
		if _player_points >= GameConfig.MAX_POINTS:
			ProgressionManager.record_match_end(SaveManagerApi.GameKind.PONG, {
				"won": true,
				"pong_wins": 1,
				"pong_max_rally": _max_rally,
				"difficulty": int(difficulty),
			})
			pong_in_game_ui._display_win_screen()

var _base_starting_speed : int
var ball_starting_speed : int
var _rally_count : int = 0
var _max_rally : int = 0
var _base_speed_mod : int = 0
var _countdown_active : bool = false

func _ready() -> void:
	pong_table.wall.modulate = global._choose_color()
	pong_table.player_scored.connect(_increase_player_point)
	pong_table.cpu_scored.connect(_increase_cpu_point)
	enemy.ball = ball
	pong_in_game_ui.difficulty_menu.easy.pressed.connect(_on_easy_pressed)
	pong_in_game_ui.difficulty_menu.medium.pressed.connect(_on_medium_pressed)
	pong_in_game_ui.difficulty_menu.hard.pressed.connect(_on_hard_pressed)
	ball.pong_rally_hit.connect(_on_rally_hit)
	ball.player_paddle_hit.connect(enemy.set_target_x)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		ProgressionManager.save_if_dirty()

func _exit_tree() -> void:
	ProgressionManager.save_if_dirty()

func _on_easy_pressed() -> void:
	difficulty = DIFFICULTY.Easy
	_set_difficulty_state()

func _on_medium_pressed() -> void:
	difficulty = DIFFICULTY.Medium
	_set_difficulty_state()

func _on_hard_pressed() -> void:
	difficulty = DIFFICULTY.Hard
	_set_difficulty_state()

func _set_difficulty_state() -> void:
	if _countdown_active:
		return
	match difficulty:
		DIFFICULTY.Easy:
			_base_starting_speed = GameConfig.STARTING_SPEEDS[0]
			_base_speed_mod = GameConfig.BASE_SPEED_MODS[0]
		DIFFICULTY.Medium:
			_base_starting_speed = GameConfig.STARTING_SPEEDS[1]
			_base_speed_mod = GameConfig.BASE_SPEED_MODS[1]
		DIFFICULTY.Hard:
			_base_starting_speed = GameConfig.STARTING_SPEEDS[2]
			_base_speed_mod = GameConfig.BASE_SPEED_MODS[2]
	_start_countdown()

func _apply_score_adjustments() -> void:
	ball_starting_speed = _base_starting_speed
	var diff : int = _player_points - _cpu_points
	if diff <= -5:
		ball_starting_speed -= 50
	elif diff <= -3:
		ball_starting_speed -= 25

func _start_countdown() -> void:
	_countdown_active = true
	_apply_score_adjustments()
	ball.hide()
	ball.set_physics_process(false)
	ball.velocity = Vector2.ZERO
	ball.global_position = ball.original_position
	ball.reset_physics_interpolation()
	enemy.configure(int(difficulty), _rally_count)

	pong_in_game_ui.show_countdown("3")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree():
		return
	pong_in_game_ui.show_countdown("2")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree():
		return
	pong_in_game_ui.show_countdown("1")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree():
		return
	pong_in_game_ui.hide_countdown()
	_countdown_active = false

	ball.show()
	ball.set_physics_process(true)
	ball.speed = ball_starting_speed
	await get_tree().create_timer(GameConfig.SERVE_DELAY, false).timeout
	if not is_inside_tree():
		return
	ball._pong_start(randf() < 0.5)

func _on_rally_hit() -> void:
	_rally_count += 1
	_max_rally = maxi(_max_rally, _rally_count)
	ProgressionManager.record_progress(SaveManagerApi.GameKind.PONG, {"pong_max_rally": _max_rally}, false)
	audio_manager.play_hit_pitch(_rally_count)
	var speed_increase : int = maxi(_base_speed_mod - (_rally_count * 2), 15)
	ball.speed += speed_increase
	enemy.configure(int(difficulty), _rally_count)
	pong_in_game_ui.update_rally(_rally_count)
	pong_in_game_ui.update_speed_indicator(int(ball.speed), ball_starting_speed)
	var ratio : float = float(ball.speed) / float(ball_starting_speed)
	var pulse : float = clampf((ratio - 1.6) / 1.0, 0.0, 1.0)
	VfxHelper.set_edge_pulse(self, pulse, global._choose_color())

func _on_goal_scored(is_cpu : bool) -> void:
	_rally_count = 0
	pong_in_game_ui.update_rally(0)
	pong_in_game_ui.update_speed_indicator(ball_starting_speed, ball_starting_speed)
	VfxHelper.set_edge_pulse(self, 0.0, global._choose_color())
	var goal_col : Color = Color(1.0, 0.2, 0.3) if is_cpu else global._choose_color()
	VfxHelper.spawn_ring(self, ball.global_position, goal_col, 140.0, 0.35, 6.0)
	VfxHelper.spawn_sparks(self, ball.global_position, goal_col, 14, 380.0)
	global.camera_kick(7.0)
	global.hit_stop(0.028)

func _move_ball_back() -> void:
	ball.hide()
	ball.set_physics_process(false)
	ball.velocity = Vector2.ZERO
	ball.global_position = ball.original_position
	ball.reset_physics_interpolation()
	_start_countdown()

func _increase_player_point() -> void:
	_on_goal_scored(false)
	ProgressionManager.record_progress(SaveManagerApi.GameKind.PONG, {"pong_points": 1}, false)
	player_points += GameConfig.SCORE_INCREMENT
	if _player_points < GameConfig.MAX_POINTS:
		_move_ball_back()

func _increase_cpu_point() -> void:
	_on_goal_scored(true)
	cpu_points += GameConfig.SCORE_INCREMENT
	if _cpu_points < GameConfig.MAX_POINTS:
		_move_ball_back()

func _flash_score(cpu_scored : bool) -> void:
	pong_in_game_ui.flash_score(cpu_scored)
