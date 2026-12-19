class_name VfxHelper

const BREAK_SHADER : Shader = preload("res://Assets/Shaders/break.gdshader")
const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")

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
