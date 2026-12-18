extends Entity

class_name Player

const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")
const PADDLE_SMOOTH_RATE : float = 28.0

var full_touch_area : bool = true

func _ready() -> void:
	super._ready()
	var style_id : int = ProgressionManager.get_selected("paddle_style")
	var sprite : Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		DropShadowHelper.attach(sprite, Vector2(4.0, 6.0), 0.16)
		if style_id > 0:
			var mat : ShaderMaterial = ShaderMaterial.new()
			mat.shader = PADDLE_STYLE_SHADER
			mat.set_shader_parameter("style_id", style_id)
			sprite.material = mat

@export var wall_position : Vector2 = Vector2(100,900)

func _physics_process(delta: float) -> void:
	if Input.is_action_pressed(&"HoldnShoot"):
		var mouse_pos : Vector2 = get_global_mouse_position()
		var min_y : float = 220.0 if full_touch_area else (global_position.y - 80.0)
		if mouse_pos.y > min_y:
			var weight : float = 1.0 - exp(-PADDLE_SMOOTH_RATE * delta)
			global_position.x = lerpf(global_position.x, clampf(mouse_pos.x, wall_position.x, wall_position.y), weight)
