extends Node2D

class_name LevelRicochet

const BALL_SCENE : PackedScene = preload("res://Scenes/Entities/Ball/ball.tscn")
const TARGET_SCENE : PackedScene = preload("res://Scenes/Brick/circle_brick.tscn")
const SQUARE_BUMPER_SCENE : PackedScene = preload("res://Scenes/Brick/square_brick.tscn")
const TRIANGLE_BUMPER_SCENE : PackedScene = preload("res://Scenes/Brick/triangle_brick.tscn")
const BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")

const SHOT_SPEED : float = 1100.0
const SHOT_TIMEOUT_SEC : float = 6.0
const GRID_MIN_COL : int = 1
const GRID_MAX_COL : int = 8
const GRID_MIN_ROW : int = 1
const GRID_MAX_ROW : int = 10

@onready var bb_mod_player: BbModPlayer = $BBModPlayer
@onready var trajectory_line: Trajectory = bb_mod_player.trajectory
@onready var arena_objects: Node2D = $ArenaObjects
@onready var ui: RicochetUI = $RicochetInGameUI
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

var _round_num : int = 1
var round_num : int :
	get:
		return _round_num
	set(value):
		_round_num = value
		if is_instance_valid(ui):
			ui.round_label.text = "Rd %d" % _round_num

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
			ProgressionManager.record_match_end(SaveManagerApi.GameKind.RICOCHET, {
				"ricochet_score": _score,
				"ricochet_max_bounces": _max_bounces,
				"ricochet_rounds": maxi(0, _round_num - 1),
			})
			ui.show_end(_score)

var _active_ball : Ball = null
var _shot_active : bool = false
var _shot_elapsed : float = 0.0
var _bank_count : int = 0
var _targets_left : int = 0
var _ended : bool = false
var _round_clearing : bool = false
var _max_bounces : int = 0
var _rng : RandomNumberGenerator = null

func _ready() -> void:
	if global.daily_seed != 0:
		_rng = RandomNumberGenerator.new()
		_rng.seed = global.daily_seed
	_setup_round()

func _input(event: InputEvent) -> void:
	if _ended or _shot_active or _round_clearing:
		return
	if event is InputEventScreenTouch:
		if event.is_pressed():
			_update_aim()
		elif event.is_released() and trajectory_line.visible:
			_fire_shot()
	elif event is InputEventScreenDrag:
		_update_aim()
	elif event is InputEventMouseMotion and Input.is_action_pressed(&"HoldnShoot"):
		_update_aim()
	elif event is InputEventMouseButton and event.is_action_released(&"HoldnShoot") and trajectory_line.visible:
		_fire_shot()

func _update_aim() -> void:
	if trajectory_line.is_aim_valid():
		if not trajectory_line.visible:
			trajectory_line.show()
	elif trajectory_line.visible:
		trajectory_line.hide()

func _physics_process(delta: float) -> void:
	if _ended or not _shot_active:
		return
	_shot_elapsed += delta
	if _shot_elapsed >= SHOT_TIMEOUT_SEC:
		_finish_shot_miss()

func _grid_to_world(cell : Vector2i) -> Vector2:
	return Vector2(50.0 + float(cell.x) * float(GameConfig.GRID_SIZE), 200.0 + float(cell.y) * float(GameConfig.GRID_SIZE))

func _setup_round() -> void:
	for child : Node in arena_objects.get_children():
		child.queue_free()

	var num_targets : int = 1 if round_num <= 3 else (2 if round_num <= 7 else 3)
	trajectory_line.max_bounces = 4 if num_targets >= 3 else 3
	var occupied : Dictionary = {}
	var reserved_lanes : Dictionary = {}
	var target_cells : Array[Vector2i] = []
	var helper_cells : Array[Vector2i] = []

	_targets_left = 0
	for _t : int in num_targets:
		var t_cell : Vector2i = _pick_target_cell(occupied, target_cells)
		occupied[t_cell] = true
		target_cells.append(t_cell)
		var target : StaticBody2D = TARGET_SCENE.instantiate() as StaticBody2D
		target.position = _grid_to_world(t_cell)
		target.add_to_group(&"RicochetTarget")
		arena_objects.add_child(target)
		target.reset_physics_interpolation()
		var sprite : Sprite2D = target.get_child(0) as Sprite2D
		var label : Label = target.get_child(1) as Label
		sprite.modulate = Color(1.0, 0.25, 0.35)
		label.hide()
		_targets_left += 1

	# Place a purposefully oriented helper TriangleBrick on the same row as each target
	for t_cell : Vector2i in target_cells:
		var left_space : int = t_cell.x - GRID_MIN_COL
		var right_space : int = GRID_MAX_COL - t_cell.x
		var go_left : bool = left_space > right_space if (left_space < 3 or right_space < 3) else ((_rng.randf() if _rng != null else randf()) < 0.5)
		var offset : int = _rng.randi_range(3, 4) if _rng != null else randi_range(3, 4)
		var h_col : int = clampi(t_cell.x - offset if go_left else t_cell.x + offset, GRID_MIN_COL, GRID_MAX_COL)
		var h_cell : Vector2i = Vector2i(h_col, t_cell.y)
		if h_cell == t_cell or occupied.has(h_cell) or not _is_row_lane_free(h_cell, t_cell, occupied):
			continue
		occupied[h_cell] = true
		helper_cells.append(h_cell)
		var min_c : int = mini(h_cell.x, t_cell.x)
		var max_c : int = maxi(h_cell.x, t_cell.x)
		for c : int in range(min_c + 1, max_c):
			reserved_lanes[Vector2i(c, t_cell.y)] = true
		# 90 deg hypotenuse faces bottom-right (upward shot -> RIGHT); 180 deg faces bottom-left (upward shot -> LEFT)
		var rot_deg : int = 90 if h_col < t_cell.x else 180
		_spawn_bumper(TRIANGLE_BUMPER_SCENE, h_cell, Color(0.25, 0.55, 0.65), rot_deg)

	# Place a sightline blocker hindering direct shots at the primary target
	if not target_cells.is_empty():
		var t0 : Vector2i = target_cells[0]
		var b_row : int = clampi(t0.y + (_rng.randi_range(2, 3) if _rng != null else randi_range(2, 3)), 3, GRID_MAX_ROW)
		var frac : float = float(b_row - t0.y) / float(17 - t0.y)
		var b_col : int = clampi(int(round(lerpf(float(t0.x), 5.0, frac))), GRID_MIN_COL, GRID_MAX_COL)
		var b_cell : Vector2i = Vector2i(b_col, b_row)
		if not occupied.has(b_cell) and not reserved_lanes.has(b_cell):
			occupied[b_cell] = true
			_spawn_bumper(SQUARE_BUMPER_SCENE, b_cell, Color(0.28, 0.32, 0.35), 0)

	# Add extra tactical obstacle bumpers on higher rounds without blocking helper lanes
	var extra_bumpers : int = mini(maxi(0, round_num - 2), 4)
	for _b : int in extra_bumpers:
		var e_cell : Vector2i = _pick_bumper_cell(occupied, reserved_lanes, helper_cells)
		if e_cell != Vector2i(-1, -1):
			occupied[e_cell] = true
			_spawn_bumper(SQUARE_BUMPER_SCENE, e_cell, Color(0.28, 0.32, 0.35), 0)

func _spawn_bumper(scene : PackedScene, cell : Vector2i, tint : Color, rot_deg : int) -> void:
	var bumper : StaticBody2D = scene.instantiate() as StaticBody2D
	bumper.position = _grid_to_world(cell)
	arena_objects.add_child(bumper)
	bumper.reset_physics_interpolation()
	var sprite : Sprite2D = bumper.get_child(0) as Sprite2D
	var label : Label = bumper.get_child(1) as Label
	sprite.modulate = tint
	label.hide()
	if rot_deg != 0:
		var rot_rad : float = deg_to_rad(float(rot_deg))
		sprite.rotate(rot_rad)
		var coll : Node2D = bumper.get_child(2) as Node2D
		if coll:
			coll.rotate(rot_rad)

func _is_row_lane_free(a : Vector2i, b : Vector2i, occupied : Dictionary) -> bool:
	var min_c : int = mini(a.x, b.x)
	var max_c : int = maxi(a.x, b.x)
	for c : int in range(min_c + 1, max_c):
		if occupied.has(Vector2i(c, a.y)):
			return false
	return true

func _pick_target_cell(occupied : Dictionary, existing : Array[Vector2i]) -> Vector2i:
	for _attempt : int in 40:
		var candidate : Vector2i = Vector2i(_rng.randi_range(GRID_MIN_COL, GRID_MAX_COL), _rng.randi_range(1, 6)) if _rng != null else Vector2i(randi_range(GRID_MIN_COL, GRID_MAX_COL), randi_range(1, 6))
		if occupied.has(candidate):
			continue
		var spaced : bool = true
		for other : Vector2i in existing:
			if maxi(absi(candidate.x - other.x), absi(candidate.y - other.y)) < 2:
				spaced = false
				break
		if spaced:
			return candidate
	for r : int in range(1, 7):
		for c : int in range(GRID_MIN_COL, GRID_MAX_COL + 1):
			var fallback : Vector2i = Vector2i(c, r)
			if not occupied.has(fallback):
				return fallback
	return Vector2i(5, 3)

func _pick_bumper_cell(occupied : Dictionary, reserved_lanes : Dictionary, helper_cells : Array[Vector2i]) -> Vector2i:
	for _attempt : int in 30:
		var candidate : Vector2i = Vector2i(_rng.randi_range(GRID_MIN_COL, GRID_MAX_COL), _rng.randi_range(2, GRID_MAX_ROW)) if _rng != null else Vector2i(randi_range(GRID_MIN_COL, GRID_MAX_COL), randi_range(2, GRID_MAX_ROW))
		if occupied.has(candidate) or reserved_lanes.has(candidate):
			continue
		var blocks_helper_entry : bool = false
		for h : Vector2i in helper_cells:
			if candidate.x == h.x and candidate.y > h.y:
				blocks_helper_entry = true
				break
		if not blocks_helper_entry:
			return candidate
	return Vector2i(-1, -1)

func _fire_shot() -> void:
	var aim_dir : Vector2 = trajectory_line.get_forward_direction()
	trajectory_line.hide()
	launch_shot(aim_dir)

func launch_shot(aim_dir : Vector2) -> void:
	if _shot_active or _ended:
		return
	_shot_active = true
	_shot_elapsed = 0.0
	_bank_count = 0

	var ball : Ball = BALL_SCENE.instantiate() as Ball
	ball.collision_mask = GameConfig.MASK_BALL
	ball.enforce_min_vertical = false
	ball.global_position = trajectory_line.global_position
	ball.speed = SHOT_SPEED
	ball.direction = aim_dir.normalized()
	ball.velocity = ball.direction * ball.speed
	add_child(ball)
	ball.reset_physics_interpolation()
	ball.collided.connect(_on_ball_collided.bind(ball))
	_active_ball = ball

func _on_ball_collided(collider : Node2D, ball : Ball) -> void:
	if _ended or not _shot_active or not is_instance_valid(ball):
		return
	if collider is BbModPlayer:
		_finish_shot_miss()
		return
	if collider.is_in_group(&"RicochetTarget"):
		audio_manager.play_bonus()
		var target : StaticBody2D = collider as StaticBody2D
		_max_bounces = maxi(_max_bounces, _bank_count)
		var mult : int = _bank_count + 1
		var pts : int = 10 * mult
		score += pts
		_targets_left -= 1
		_shatter_target(target)
		if mult > 1:
			ui.show_feedback("+%d (x%d!)" % [pts, mult], global._choose_color())
		else:
			ui.show_feedback("+%d" % pts, global._choose_color())
		if _targets_left <= 0:
			_finish_round_clear()
		return
	# Wall or bumper bounce increments the bank-shot multiplier
	_bank_count += 1
	audio_manager.play_brick_hit()

func _finish_round_clear() -> void:
	_shot_active = false
	_round_clearing = true
	if is_instance_valid(_active_ball):
		_active_ball.queue_free()
		_active_ball = null
	ui.show_feedback("Clear!", global._choose_color())
	await get_tree().create_timer(0.55).timeout
	if _ended:
		return
	round_num += 1
	_setup_round()
	_round_clearing = false

func _finish_shot_miss() -> void:
	_shot_active = false
	if is_instance_valid(_active_ball):
		_active_ball.queue_free()
		_active_ball = null
	lives -= 1
	if not _ended:
		ui.show_feedback("Miss!", Color(1.0, 0.25, 0.35))

func _shatter_target(target : StaticBody2D) -> void:
	target.collision_layer = 0
	target.collision_mask = 0
	var sprite : Sprite2D = target.get_child(0) as Sprite2D
	var mat : ShaderMaterial = ShaderMaterial.new()
	mat.shader = BREAK_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	sprite.material = mat
	var tween : Tween = create_tween()
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(target.queue_free)
