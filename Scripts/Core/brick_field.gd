extends Node2D

class_name BrickField

signal brick_broken

const _BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")
const _VIGNETTE_SHADER : Shader = preload("res://Assets/Shaders/danger_vignette.gdshader")

@onready var global : Globals = Global
@onready var audio_manager : Audio = AudioManager

var block_hp : int = 1
var hp_variance : int = 0
var lose_row_y : float = GameConfig.LOSE_ROW_Y
var debug_always_show_danger : bool = false

var _brick_scenes : Array[PackedScene] = []
var _bricks : Array[StaticBody2D] = []
var _hps : Array[int] = []
var _index_map : Dictionary = {}
var _block_rotations : Array[int] = [0, 90, 180, 270]
var _origin : Vector2 = Vector2.ZERO
const OCC_COLS : int = 10
const OCC_ROWS : int = 20

var _shake_tween : Tween
var _dirty_bricks : Dictionary = {}
var _pop_sprites : Dictionary = {}
var _occ_grid : PackedByteArray = PackedByteArray()
var _rng : RandomNumberGenerator = null
var bricks_broken_this_run : int = 0
var _danger_layer : CanvasLayer
var _danger_vignette : ColorRect
var _danger_mat : ShaderMaterial
var _danger_tween : Tween

func _ready() -> void:
	_origin = position
	_occ_grid.resize(OCC_COLS * OCC_ROWS)
	_occ_grid.fill(0)
	_setup_danger_vignette()

func _process(delta : float) -> void:
	if not _dirty_bricks.is_empty():
		for id_var : Variant in _dirty_bricks.keys():
			var id : int = int(id_var)
			if _index_map.has(id):
				var idx : int = int(_index_map[id])
				var block : StaticBody2D = _bricks[idx]
				var hp_left : int = _hps[idx]
				var label : Label = block.get_child(1) as Label
				label.text = "%2d" % [hp_left]
				var sprite : Sprite2D = block.get_child(0) as Sprite2D
				_apply_brick_color(sprite, hp_left)
		_dirty_bricks.clear()
	if not _pop_sprites.is_empty():
		var to_erase : Array[Sprite2D] = []
		for sp_var : Variant in _pop_sprites.keys():
			var sp : Sprite2D = sp_var as Sprite2D
			if not is_instance_valid(sp):
				to_erase.append(sp)
				continue
			var s : float = maxf(0.24, float(_pop_sprites[sp]) - 0.30 * delta)
			sp.scale = Vector2(s, s)
			if s <= 0.24:
				to_erase.append(sp)
			else:
				_pop_sprites[sp] = s
		for sp : Sprite2D in to_erase:
			_pop_sprites.erase(sp)

func rebuild_occupancy() -> void:
	_occ_grid.fill(0)
	for brick : StaticBody2D in _bricks:
		if is_instance_valid(brick):
			var c : int = clampi(int(floor(brick.position.x / 100.0)), 0, OCC_COLS - 1)
			var r : int = clampi(int(floor(brick.position.y / 100.0)), 0, OCC_ROWS - 1)
			_occ_grid[r * OCC_COLS + c] = 1

func has_brick_near(pos : Vector2) -> bool:
	var c0 : int = clampi(int(floor(pos.x / 100.0)), 0, OCC_COLS - 1)
	var r0 : int = clampi(int(floor(pos.y / 100.0)), 0, OCC_ROWS - 1)
	var r_min : int = maxi(0, r0 - 1)
	var r_max : int = mini(OCC_ROWS - 1, r0 + 1)
	var c_min : int = maxi(0, c0 - 1)
	var c_max : int = mini(OCC_COLS - 1, c0 + 1)
	for r : int in range(r_min, r_max + 1):
		var row_off : int = r * OCC_COLS
		for c : int in range(c_min, c_max + 1):
			if _occ_grid[row_off + c] != 0:
				return true
	return false

func configure(brick_scenes : Array[PackedScene]) -> void:
	_brick_scenes = brick_scenes

func set_seed(seed_val : int) -> void:
	if seed_val != 0:
		_rng = RandomNumberGenerator.new()
		_rng.seed = seed_val
	else:
		_rng = null

func setup_initial_field() -> void:
	var spawn_pos : Vector2 = GameConfig.BLOCK_START_POS
	for _row : int in GameConfig.STARTING_ROWS:
		_spawn_row_at(spawn_pos)
		spawn_pos.y += GameConfig.GRID_SIZE
	_update_danger_warning()
	rebuild_occupancy()

func advance_row(next_hp : int = -1) -> Tween:
	var tween : Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_parallel(true)
	for brick : StaticBody2D in _bricks:
		if is_instance_valid(brick):
			tween.tween_property(brick, "position:y", brick.position.y + GameConfig.GRID_SIZE, 0.15)
	var count_before : int = _bricks.size()
	if next_hp > 0:
		block_hp = next_hp
	else:
		block_hp += 1
	_spawn_row_at(GameConfig.BLOCK_START_POS)
	for i : int in range(count_before, _bricks.size()):
		var brick : StaticBody2D = _bricks[i]
		var target_y : float = brick.position.y
		brick.position.y -= GameConfig.GRID_SIZE
		brick.reset_physics_interpolation()
		brick.modulate.a = 0.0
		tween.tween_property(brick, "position:y", target_y, 0.15)
		tween.tween_property(brick, "modulate:a", 1.0, 0.15)
	tween.finished.connect(_update_danger_warning)
	tween.finished.connect(rebuild_occupancy)
	rebuild_occupancy()
	return tween

func damage_brick(block : StaticBody2D) -> void:
	var id : int = block.get_instance_id()
	if not _index_map.has(id):
		return
	var idx : int = _index_map[id]
	_hps[idx] -= 1
	var hp_left : int = _hps[idx]
	if hp_left < 1:
		bricks_broken_this_run += 1
		brick_broken.emit()
		audio_manager.play_brick_break()
		_dirty_bricks.erase(id)
		var sprite : Sprite2D = block.get_child(0) as Sprite2D
		_pop_sprites.erase(sprite)
		_bricks.remove_at(idx)
		_hps.remove_at(idx)
		_index_map.erase(id)
		for i : int in range(idx, _bricks.size()):
			_index_map[_bricks[i].get_instance_id()] = i
		rebuild_occupancy()
		_shake()
		if _danger_vignette != null and _danger_vignette.visible and get_lowest_y() < lose_row_y - GameConfig.GRID_SIZE:
			_update_danger_warning()
		_play_break_effect.call_deferred(block)
	else:
		audio_manager.play_brick_hit()
		_dirty_bricks[id] = true
		var sprite : Sprite2D = block.get_child(0) as Sprite2D
		sprite.scale = Vector2(0.27, 0.27)
		_pop_sprites[sprite] = 0.27

func get_lowest_y() -> float:
	var max_y : float = -INF
	for brick : StaticBody2D in _bricks:
		if is_instance_valid(brick) and brick.position.y > max_y:
			max_y = brick.position.y
	return max_y

func has_reached_lose_row() -> bool:
	return get_lowest_y() >= lose_row_y

func explode_all_bricks() -> void:
	if _danger_vignette != null:
		_danger_vignette.visible = false
	if _danger_tween and _danger_tween.is_valid():
		_danger_tween.kill()
	if _bricks.is_empty():
		return
	var to_explode : Array[StaticBody2D] = _bricks.duplicate()
	_bricks.clear()
	_hps.clear()
	_index_map.clear()
	_dirty_bricks.clear()
	_pop_sprites.clear()
	rebuild_occupancy()
	_shake()
	for i : int in to_explode.size():
		var brick : StaticBody2D = to_explode[i]
		if is_instance_valid(brick):
			var delay : float = (float(i) / maxf(1.0, float(to_explode.size()))) * 0.18
			_play_break_effect(brick, delay)
	await get_tree().create_timer(0.48).timeout

func get_brick_count() -> int:
	return _bricks.size()

func serialize() -> Array[Dictionary]:
	var saved : Array[Dictionary] = []
	for i : int in _bricks.size():
		var brick : StaticBody2D = _bricks[i]
		if not is_instance_valid(brick) or not brick.is_inside_tree():
			continue
		var sprite : Sprite2D = brick.get_child(0)
		saved.append({
			"filename" : brick.get_scene_file_path(),
			"parent" : brick.get_parent().get_path(),
			"pos_x" : snappedf(brick.position.x - GameConfig.BLOCK_START_POS.x, GameConfig.GRID_SIZE) + GameConfig.BLOCK_START_POS.x,
			"pos_y" : snappedf(brick.position.y, GameConfig.GRID_SIZE),
			"hp" : _hps[i],
			"rotation" : int(rad_to_deg(sprite.rotation))
		})
	return saved

func deserialize(data : Variant, starting_hp : int = 1) -> void:
	block_hp = starting_hp
	if data is Dictionary:
		var converted : Array[Dictionary] = []
		for key : String in data:
			converted.append(data[key])
		data = converted
	for brick_data : Dictionary in data:
		var block_scene : PackedScene = load(brick_data["filename"])
		var block : StaticBody2D = block_scene.instantiate()
		var hp_val : int = int(brick_data["hp"])
		_bricks.push_back(block)
		_hps.push_back(hp_val)
		_index_map[block.get_instance_id()] = _bricks.size() - 1
		add_child(block)
		var sprite : Sprite2D = block.get_child(0)
		var label : Label = block.get_child(1)
		block.position = Vector2(brick_data["pos_x"], brick_data["pos_y"])
		block.reset_physics_interpolation()
		label.text = "%2d" % [hp_val]
		if brick_data["rotation"] != 0:
			var rot : float = float(brick_data["rotation"])
			var coll_shape : Node2D = block.get_child(2) as Node2D
			sprite.rotate(deg_to_rad(rot))
			if coll_shape:
				coll_shape.rotate(deg_to_rad(rot))
			_align_rotated_label(label, rot)
		_apply_brick_color(sprite, hp_val)
		DropShadowHelper.attach(sprite, Vector2(4.0, 6.0), 0.14)
	_update_danger_warning()
	rebuild_occupancy()

func _spawn_row_at(start_pos : Vector2) -> void:
	if _brick_scenes.is_empty():
		return
	var pos : Vector2 = start_pos
	for _col : int in GameConfig.MAX_COLUMNS:
		var r1 : int = _rng.randi() if _rng != null else randi()
		var type : int = r1 % (_brick_scenes.size() + 1)
		if type < _brick_scenes.size():
			var new_block : StaticBody2D = _brick_scenes[type].instantiate()
			var r2 : int = _rng.randi() if _rng != null else randi()
			var hp : int = block_hp + (r2 % (hp_variance + 1) if hp_variance > 0 else 0)
			new_block.position = pos
			_bricks.push_back(new_block)
			_hps.push_back(hp)
			_index_map[new_block.get_instance_id()] = _bricks.size() - 1
			add_child(new_block)
			var sprite : Sprite2D = new_block.get_child(0)
			var label : Label = new_block.get_child(1)
			_apply_brick_color(sprite, hp)
			label.text = "%2d" % [hp]
			if type == 1:
				var rot : float = float(_block_rotations[_rng.randi() % _block_rotations.size()] if _rng != null else _block_rotations.pick_random())
				var coll_shape : CollisionPolygon2D = new_block.get_child(2)
				sprite.rotate(deg_to_rad(rot))
				coll_shape.rotate(deg_to_rad(rot))
				_align_rotated_label(label, rot)
			DropShadowHelper.attach(sprite, Vector2(4.0, 6.0), 0.14)
		pos.x += GameConfig.GRID_SIZE

func _align_rotated_label(label : Label, rot : float) -> void:
	match rot:
		90.0:
			label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		180.0:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		270.0:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _apply_brick_color(sprite : Sprite2D, hp : int) -> void:
	var base : Color = global._choose_color()
	var darken : float = clampf((hp - 1) * 0.008, 0.0, 0.20)
	sprite.modulate = base.darkened(darken)

func _setup_danger_vignette() -> void:
	_danger_layer = CanvasLayer.new()
	_danger_layer.layer = 1
	add_child(_danger_layer)

	_danger_mat = ShaderMaterial.new()
	_danger_mat.shader = _VIGNETTE_SHADER
	_danger_mat.set_shader_parameter("intensity", 0.0)

	_danger_vignette = ColorRect.new()
	_danger_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_vignette.material = _danger_mat
	_danger_vignette.visible = false
	_danger_layer.add_child(_danger_vignette)
	if debug_always_show_danger:
		_update_danger_warning()

func _update_danger_warning() -> void:
	if _danger_vignette == null or _danger_mat == null:
		return
	var warn_y : float = lose_row_y - GameConfig.GRID_SIZE
	var in_danger : bool = debug_always_show_danger or (get_lowest_y() >= warn_y and not has_reached_lose_row())
	if in_danger and not _danger_vignette.visible:
		global.vibrate(15, 0.25)
		_danger_vignette.visible = true
		_danger_mat.set_shader_parameter("intensity", 0.0)
		if _danger_tween and _danger_tween.is_valid():
			_danger_tween.kill()
		var intro : Tween = create_tween()
		intro.tween_property(_danger_mat, "shader_parameter/intensity", 1.0, 0.35).set_ease(Tween.EASE_OUT)
		intro.tween_callback(_start_vignette_pulse)
	elif not in_danger and _danger_vignette.visible:
		if _danger_tween and _danger_tween.is_valid():
			_danger_tween.kill()
		var outro : Tween = create_tween()
		outro.tween_property(_danger_mat, "shader_parameter/intensity", 0.0, 0.25)
		outro.tween_callback(_danger_vignette.hide)

func _start_vignette_pulse() -> void:
	if not _danger_vignette.visible:
		return
	if _danger_tween and _danger_tween.is_valid():
		_danger_tween.kill()
	_danger_tween = create_tween().set_loops()
	_danger_tween.tween_property(_danger_mat, "shader_parameter/intensity", 0.55, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_danger_tween.tween_property(_danger_mat, "shader_parameter/intensity", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _play_break_effect(block : StaticBody2D, delay : float = 0.0) -> void:
	block.collision_layer = 0
	block.collision_mask = 0
	var sprite : Sprite2D = block.get_child(0)
	var shadow : Sprite2D = sprite.get_node_or_null("DropShadow") as Sprite2D
	if shadow != null:
		shadow.hide()
	var label : Label = block.get_child(1)
	label.hide()
	var mat : ShaderMaterial = ShaderMaterial.new()
	mat.shader = _BREAK_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	sprite.material = mat
	var tween : Tween = create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(block.queue_free)

func _shake() -> void:
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_shake_tween.tween_property(self, "position", _origin + Vector2(randf_range(-4, 4), randf_range(-4, 4)), 0.04)
	_shake_tween.tween_property(self, "position", _origin + Vector2(randf_range(-3, 3), randf_range(-3, 3)), 0.04)
	_shake_tween.tween_property(self, "position", _origin, 0.04)
