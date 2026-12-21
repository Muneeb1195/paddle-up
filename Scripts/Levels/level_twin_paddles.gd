extends Node2D

class_name LevelTwinPaddles

const BALL_SCENE : PackedScene = preload("res://Scenes/Entities/Ball/ball.tscn")
const TARGET_SCENE : PackedScene = preload("res://Scenes/Brick/circle_brick.tscn")
const HEART_TEX : Texture2D = preload("res://Assets/Block/heart.svg")

const PADDLE_MIN_X : float = 100.0
const PADDLE_MAX_X : float = 900.0
const INITIAL_BALL_SPEED : float = 650.0
const MAX_BALL_SPEED : float = 1200.0
const MAX_BALLS : int = 5
const MAX_TARGETS : int = 3
const BALL_SPAWN_INTERVAL : float = 10.0
const TARGET_SPAWN_INTERVAL : float = 5.0
const MIN_OUT_Y : float = 140.0
const MAX_OUT_Y : float = 1960.0

@onready var pong_table: PongTable = $PongTable
@onready var bottom_paddle: CharacterBody2D = $BottomPaddle
@onready var top_paddle: CharacterBody2D = $TopPaddle
@onready var balls_container: Node2D = $BallsContainer
@onready var targets_container: Node2D = $TargetsContainer
@onready var ui: TwinPaddlesUI = $TwinPaddlesInGameUI
@onready var global : Globals = Global
@onready var audio_manager : Audio = AudioManager

var _score : int = 0
var score : int :
	get:
		return _score
	set(value):
		_score = value
		if is_instance_valid(ui):
			ui.score.text = "%d" % _score
		if _score > 0:
			ProgressionManager.record_progress(SaveManagerApi.GameKind.TWIN_PADDLES, {"twin_score": _score}, false)

var _lives : int = 3
var lives : int :
	get:
		return _lives
	set(value):
		_lives = value
		if is_instance_valid(ui):
			ui.lives.text = "%d" % _lives
		if _lives <= 0 and not _ended:
			_ended = true
			ProgressionManager.record_match_end(SaveManagerApi.GameKind.TWIN_PADDLES, {
				"twin_score": _score,
				"twin_matches": 1,
			})
			ui.show_end(_score)

var _balls : Array[Ball] = []
var _targets : Array[StaticBody2D] = []
var _ball_timer : float = 0.0
var _target_timer : float = 0.0
var _ended : bool = false
var _countdown_active : bool = false
var _bonuses_collected : int = 0
var _targets_spawned : int = 0
var _rng : RandomNumberGenerator = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		ProgressionManager.save_if_dirty()

func _exit_tree() -> void:
	ProgressionManager.save_if_dirty()

func _ready() -> void:
	if global.daily_seed != 0:
		_rng = RandomNumberGenerator.new()
		_rng.seed = global.daily_seed
	_apply_accent_color(global._choose_color())
	global.accent_color_changed.connect(_apply_accent_color)
	var style_id : int = ProgressionManager.get_selected("paddle_style")
	for pad_node : CharacterBody2D in [bottom_paddle, top_paddle]:
		VfxHelper.style_paddle(pad_node.get_node_or_null("Sprite2D") as Sprite2D, style_id)
	_start_countdown()

func _start_countdown() -> void:
	_countdown_active = true
	if is_instance_valid(ui):
		ui.balls_label.text = "Balls: 0"
		ui.show_countdown("3")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.show_countdown("2")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.show_countdown("1")
	await get_tree().create_timer(GameConfig.COUNTDOWN_SEC, false).timeout
	if not is_inside_tree() or _ended:
		return
	if is_instance_valid(ui):
		ui.hide_countdown()
	_countdown_active = false
	_spawn_ball()
	_spawn_target()

func _apply_accent_color(accent : Color) -> void:
	pong_table.wall.modulate = accent
	bottom_paddle.modulate = accent
	top_paddle.modulate = accent

func _physics_process(delta: float) -> void:
	if _ended:
		return

	# Mirrored paddle steering: finger steers bottom paddle, top paddle mirrors horizontally.
	if Input.is_action_pressed(&"HoldnShoot") and get_global_mouse_position().y > 220.0:
		var target_x : float = clampf(get_global_mouse_position().x, PADDLE_MIN_X, PADDLE_MAX_X)
		bottom_paddle.global_position.x = lerpf(bottom_paddle.global_position.x, target_x, 1.0 - exp(-26.0 * delta))
		top_paddle.global_position.x = 1000.0 - bottom_paddle.global_position.x

	if _countdown_active:
		return

	_ball_timer += delta
	if _ball_timer >= BALL_SPAWN_INTERVAL and _balls.size() < MAX_BALLS:
		_ball_timer = 0.0
		_spawn_ball()

	_target_timer += delta
	if _target_timer >= TARGET_SPAWN_INTERVAL and _targets.size() < MAX_TARGETS:
		_target_timer = 0.0
		_spawn_target()

	var i : int = _balls.size() - 1
	while i >= 0:
		var ball : Ball = _balls[i]
		if not is_instance_valid(ball):
			_balls.remove_at(i)
			_update_balls_label()
		elif ball.global_position.y < MIN_OUT_Y or ball.global_position.y > MAX_OUT_Y:
			_balls.remove_at(i)
			ball.queue_free()
			_update_balls_label()
			if _balls.is_empty():
				lives -= 1
				if _ended:
					return
				_ball_timer = BALL_SPAWN_INTERVAL - 0.8
		i -= 1

func _spawn_ball() -> void:
	var ball : Ball = BALL_SCENE.instantiate() as Ball
	ball.collision_mask = GameConfig.LAYER_WALLS | GameConfig.LAYER_PLAYER | GameConfig.LAYER_ENEMY | GameConfig.LAYER_BLOCK
	ball.global_position = Vector2(500.0, 1050.0)
	ball.speed = INITIAL_BALL_SPEED
	var angle : float = _rng.randf_range(-deg_to_rad(35.0), deg_to_rad(35.0)) if _rng != null else randf_range(-deg_to_rad(35.0), deg_to_rad(35.0))
	var dir : Vector2 = Vector2(sin(angle), cos(angle)).normalized()
	if (_rng.randf() if _rng != null else randf()) < 0.5:
		dir.y = -dir.y
	ball.direction = dir
	ball.velocity = dir * ball.speed
	balls_container.add_child(ball)
	ball.reset_physics_interpolation()
	ball.collided.connect(_on_ball_collided.bind(ball))
	_balls.append(ball)
	_update_balls_label()

func _pick_grid_target_pos() -> Vector2:
	var pos : Vector2 = GameConfig.BLOCK_START_POS + Vector2(float(GameConfig.GRID_SIZE) * 4.0, float(GameConfig.GRID_SIZE) * 8.0)
	for _attempt : int in 16:
		var col : int = _rng.randi_range(1, 8) if _rng != null else randi_range(1, 8)
		var row : int = _rng.randi_range(4, 13) if _rng != null else randi_range(4, 13)
		pos = Vector2(
			GameConfig.BLOCK_START_POS.x + float(col) * float(GameConfig.GRID_SIZE),
			GameConfig.BLOCK_START_POS.y + float(row) * float(GameConfig.GRID_SIZE)
		)
		var occupied : bool = false
		for existing : StaticBody2D in _targets:
			if is_instance_valid(existing) and existing.position.distance_squared_to(pos) < 100.0:
				occupied = true
				break
		if not occupied:
			return pos
	return pos

func _spawn_target() -> void:
	_targets_spawned += 1
	var target : StaticBody2D = TARGET_SCENE.instantiate() as StaticBody2D
	var is_life : bool = _lives < 3 and (_targets_spawned % 4 == 0)
	target.add_to_group(&"TwinLifeTarget" if is_life else &"TwinTarget")
	target.position = _pick_grid_target_pos()
	targets_container.add_child(target)
	target.reset_physics_interpolation()
	var sprite : Sprite2D = target.get_child(0) as Sprite2D
	var label : Label = target.get_child(1) as Label
	sprite.modulate = Color("#10B981") if is_life else global._choose_color()
	if is_life:
		label.text = "+1"
		label.offset_left -= 14.0
		label.offset_right -= 14.0
		var heart : Sprite2D = Sprite2D.new()
		heart.texture = HEART_TEX
		heart.scale = Vector2(0.42, 0.42)
		heart.position = Vector2(18.0, 0.0)
		target.add_child(heart)
	else:
		label.text = "+5"
	_targets.append(target)

func _on_ball_collided(collider : Node2D, ball : Ball) -> void:
	if _ended or not is_instance_valid(ball):
		return
	if collider == bottom_paddle:
		audio_manager.play_paddle_hit()
		VfxHelper.squash_paddle(collider)
		VfxHelper.spawn_ring(self, ball.global_position, global._choose_color(), 42.0, 0.18, 3.0)
		if ball.direction.y > -0.35:
			ball.direction.y = -0.35
			ball.direction.x = signf(ball.direction.x if ball.direction.x != 0.0 else 1.0) * sqrt(maxf(0.0, 1.0 - ball.direction.y * ball.direction.y))
			ball.direction = ball.direction.normalized()
		ball.speed = minf(ball.speed + 12.0, MAX_BALL_SPEED)
		ball.velocity = ball.direction * ball.speed
		score += 1
	elif collider == top_paddle:
		audio_manager.play_paddle_hit()
		VfxHelper.squash_paddle(collider)
		VfxHelper.spawn_ring(self, ball.global_position, global._choose_color(), 42.0, 0.18, 3.0)
		if ball.direction.y < 0.35:
			ball.direction.y = 0.35
			ball.direction.x = signf(ball.direction.x if ball.direction.x != 0.0 else 1.0) * sqrt(maxf(0.0, 1.0 - ball.direction.y * ball.direction.y))
			ball.direction = ball.direction.normalized()
		ball.speed = minf(ball.speed + 12.0, MAX_BALL_SPEED)
		ball.velocity = ball.direction * ball.speed
		score += 1
	elif collider.is_in_group(&"TwinTarget"):
		audio_manager.play_bonus()
		var target : StaticBody2D = collider as StaticBody2D
		_targets.erase(target)
		_bonuses_collected += 1
		ProgressionManager.record_progress(SaveManagerApi.GameKind.TWIN_PADDLES, {"twin_bonuses": 1}, false)
		score += 5
		VfxHelper.spawn_ring(self, target.global_position, global._choose_color(), 76.0, 0.26, 4.0)
		VfxHelper.spawn_sparks(self, target.global_position, global._choose_color(), 9, 300.0)
		VfxHelper.spawn_popup(self, target.global_position, "+5", global._choose_color(), 38)
		global.camera_kick(4.0)
		_shatter_target(target)
	elif collider.is_in_group(&"TwinLifeTarget"):
		audio_manager.play_level_up()
		var target : StaticBody2D = collider as StaticBody2D
		_targets.erase(target)
		lives = mini(3, _lives + 1)
		VfxHelper.spawn_ring(self, target.global_position, Color("#10B981"), 96.0, 0.30, 5.0)
		VfxHelper.spawn_sparks(self, target.global_position, Color("#10B981"), 12, 340.0)
		VfxHelper.spawn_popup(self, target.global_position, "+1 LIFE", Color("#10B981"), 40)
		global.camera_kick(6.0)
		global.hit_stop(0.025)
		_shatter_target(target)

func _shatter_target(target : StaticBody2D) -> void:
	VfxHelper.shatter_node(target)

func _update_balls_label() -> void:
	if is_instance_valid(ui):
		ui.balls_label.text = "Balls: %d" % _balls.size()
	VfxHelper.set_edge_pulse(self, clampf(float(_balls.size() - 2) * 0.35, 0.0, 1.0), global._choose_color())
