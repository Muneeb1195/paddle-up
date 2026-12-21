class_name VfxHelper

const BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")
const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")

const MAX_RINGS : int = 8
const MAX_SPARKS : int = 64

static var _active_rings : int = 0
static var _active_sparks : int = 0

class _ShockwaveRing extends Node2D:
	var color : Color = Color.WHITE
	var max_radius : float = 64.0
	var duration : float = 0.22
	var line_width : float = 4.0
	var _t : float = 0.0

	func _process(delta : float) -> void:
		_t += delta / maxf(duration, 0.01)
		if _t >= 1.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var ease_t : float = 1.0 - pow(1.0 - _t, 3.0)
		var rad : float = lerpf(8.0, max_radius, ease_t)
		var col : Color = Color(color.r, color.g, color.b, (1.0 - _t) * 0.85)
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 32, col, line_width * (1.0 - _t * 0.5), true)

	func _enter_tree() -> void:
		VfxHelper._active_rings += 1

	func _exit_tree() -> void:
		VfxHelper._active_rings = maxi(0, VfxHelper._active_rings - 1)

class _SparkBurst extends Node2D:
	var color : Color = Color.WHITE
	var _positions : PackedVector2Array = PackedVector2Array()
	var _velocities : PackedVector2Array = PackedVector2Array()
	var _sizes : PackedFloat32Array = PackedFloat32Array()
	var _count : int = 0
	var _t : float = 0.0
	var _duration : float = 0.34

	func setup(cnt : int, speed : float, col : Color) -> void:
		color = col
		_count = cnt
		_positions.resize(cnt)
		_velocities.resize(cnt)
		_sizes.resize(cnt)
		for i : int in cnt:
			var ang : float = (TAU * float(i) / float(cnt)) + randf_range(-0.35, 0.35)
			var spd : float = speed * randf_range(0.55, 1.25)
			_positions[i] = Vector2.ZERO
			_velocities[i] = Vector2.from_angle(ang) * spd
			_sizes[i] = randf_range(5.0, 9.0)

	func _process(delta : float) -> void:
		_t += delta
		if _t >= _duration:
			queue_free()
			return
		for i : int in _count:
			_positions[i] += _velocities[i] * delta
			_velocities[i] *= maxf(0.0, 1.0 - delta * 4.5)
		queue_redraw()

	func _draw() -> void:
		var a : float = 1.0 - (_t / _duration)
		var col : Color = Color(color.r, color.g, color.b, a)
		for i : int in _count:
			var p : Vector2 = _positions[i]
			var s : float = _sizes[i] * a
			if s < 0.5:
				continue
			var pts : PackedVector2Array = PackedVector2Array([
				p + Vector2(0.0, -s),
				p + Vector2(s, 0.0),
				p + Vector2(0.0, s),
				p + Vector2(-s, 0.0),
			])
			draw_colored_polygon(pts, col)

	func _enter_tree() -> void:
		VfxHelper._active_sparks += _count

	func _exit_tree() -> void:
		VfxHelper._active_sparks = maxi(0, VfxHelper._active_sparks - _count)

static func shatter_node(body : CollisionObject2D, delay : float = 0.0) -> void:
	body.collision_layer = 0
	body.collision_mask = 0
	var sprite : Sprite2D = body.get_child(0) as Sprite2D
	for i : int in range(1, body.get_child_count()):
		var ci : CanvasItem = body.get_child(i) as CanvasItem
		if ci != null:
			ci.hide()
	var shadow : CanvasItem = sprite.get_node_or_null("DropShadow") as CanvasItem
	if shadow != null:
		shadow.hide()
	var mat : ShaderMaterial = ShaderMaterial.new()
	mat.shader = BREAK_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	sprite.material = mat
	var tween : Tween = body.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(body.queue_free)

static func style_paddle(sprite : Sprite2D, style_id : int) -> void:
	if sprite == null:
		return
	DropShadowHelper.attach(sprite, Vector2(4.0, 6.0), 0.16)
	if style_id > 0:
		var mat : ShaderMaterial = ShaderMaterial.new()
		mat.shader = PADDLE_STYLE_SHADER
		mat.set_shader_parameter("style_id", style_id)
		sprite.material = mat

static func spawn_ring(parent : Node, pos : Vector2, color : Color, max_radius : float = 64.0, duration : float = 0.22, width : float = 4.0) -> void:
	if parent == null or not parent.is_inside_tree() or _active_rings >= MAX_RINGS:
		return
	var ring : _ShockwaveRing = _ShockwaveRing.new()
	ring.position = pos
	ring.color = color
	ring.max_radius = max_radius
	ring.duration = duration
	ring.line_width = width
	parent.add_child.call_deferred(ring)

static func spawn_sparks(parent : Node, pos : Vector2, color : Color, count : int = 7, speed : float = 280.0) -> void:
	if parent == null or not parent.is_inside_tree() or count <= 0:
		return
	var allowed : int = mini(count, MAX_SPARKS - _active_sparks)
	if allowed <= 0:
		return
	var burst : _SparkBurst = _SparkBurst.new()
	burst.position = pos
	burst.setup(allowed, speed, color)
	parent.add_child.call_deferred(burst)

static func squash_paddle(paddle_node : Node2D) -> void:
	if paddle_node == null:
		return
	var sprite : Sprite2D = paddle_node.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		return
	if not sprite.has_meta(&"vfx_base_scale"):
		sprite.set_meta(&"vfx_base_scale", sprite.scale)
	var base : Vector2 = sprite.get_meta(&"vfx_base_scale") as Vector2
	if sprite.has_meta(&"vfx_squash_tween"):
		var old_tw : Tween = sprite.get_meta(&"vfx_squash_tween") as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	sprite.scale = Vector2(base.x * 1.08, base.y * 0.80)
	sprite.self_modulate = Color(1.75, 1.75, 1.75, 1.0)
	var tw : Tween = sprite.create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", base, 0.20).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "self_modulate", Color.WHITE, 0.09)
	sprite.set_meta(&"vfx_squash_tween", tw)

static func spawn_popup(parent : Node, pos : Vector2, text : String, color : Color, font_size : int = 34) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var lbl : Label = Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.modulate = color
	lbl.size = Vector2(360.0, 60.0)
	lbl.position = pos - Vector2(180.0, 30.0)
	lbl.pivot_offset = Vector2(180.0, 30.0)
	lbl.scale = Vector2(0.7, 0.7)
	lbl.z_index = 20
	parent.add_child.call_deferred(lbl)
	var tw : Tween = parent.create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 75.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.22)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)

static func celebrate_clear(parent : Node, center : Vector2, color : Color, text : String = "ALL CLEAR!") -> void:
	spawn_ring(parent, center, color, 260.0, 0.45, 7.0)
	spawn_sparks(parent, center, color, 18, 420.0)
	spawn_popup(parent, center, text, color, 58)

static func show_combo(host : Node, count : int, accent : Color) -> void:
	if host == null or count < 3:
		return
	var lbl : Label = null
	if host.has_meta(&"vfx_combo_label"):
		lbl = host.get_meta(&"vfx_combo_label") as Label
	if lbl == null or not is_instance_valid(lbl):
		var layer : CanvasLayer = CanvasLayer.new()
		layer.layer = 5
		host.add_child(layer)
		lbl = Label.new()
		lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
		lbl.offset_top = 175.0
		lbl.offset_bottom = 245.0
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 46)
		layer.add_child(lbl)
		host.set_meta(&"vfx_combo_label", lbl)
	var col : Color = accent
	var suffix : String = "!"
	if count >= 25:
		col = Color("#FACC15")
		suffix = " UNSTOPPABLE!"
	elif count >= 15:
		col = Color("#FB7185")
	elif count >= 8:
		col = Color("#F59E0B")
	lbl.text = "x%d%s" % [count, suffix]
	lbl.modulate = col
	lbl.modulate.a = 1.0
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2(1.22, 1.22)
	if lbl.has_meta(&"vfx_combo_tween"):
		var old_tw : Tween = lbl.get_meta(&"vfx_combo_tween") as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	var tw : Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.65)
	lbl.set_meta(&"vfx_combo_tween", tw)

static func set_edge_pulse(host : Node, intensity : float, color : Color) -> void:
	if host == null:
		return
	var panel : Panel = null
	if host.has_meta(&"vfx_edge_pulse"):
		panel = host.get_meta(&"vfx_edge_pulse") as Panel
	if intensity <= 0.0:
		if panel != null and is_instance_valid(panel):
			if panel.has_meta(&"vfx_pulse_tween"):
				var old_tw : Tween = panel.get_meta(&"vfx_pulse_tween") as Tween
				if old_tw != null and old_tw.is_valid():
					old_tw.kill()
				panel.remove_meta(&"vfx_pulse_tween")
			panel.visible = false
		return
	if panel == null or not is_instance_valid(panel):
		var layer : CanvasLayer = CanvasLayer.new()
		layer.layer = 1
		host.add_child(layer)
		panel = Panel.new()
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb : StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb.set_border_width_all(10)
		sb.border_color = Color(color, 0.35)
		sb.border_blend = true
		panel.add_theme_stylebox_override("panel", sb)
		layer.add_child(panel)
		host.set_meta(&"vfx_edge_pulse", panel)
	panel.visible = true
	var style : StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = Color(color, clampf(intensity * 0.45, 0.0, 0.55))
	if not panel.has_meta(&"vfx_pulse_tween"):
		var tw : Tween = panel.create_tween().set_loops()
		tw.tween_property(panel, "modulate:a", 0.35, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(panel, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
		panel.set_meta(&"vfx_pulse_tween", tw)
