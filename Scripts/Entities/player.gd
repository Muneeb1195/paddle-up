extends Entity

class_name Player

const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")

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
	if Input.is_action_pressed(&"HoldnShoot") and get_global_mouse_position().y > global_position.y - 100:
		global_position.x = lerpf(global_position.x,clampf(get_global_mouse_position().x,wall_position.x,wall_position.y),10 * delta)
