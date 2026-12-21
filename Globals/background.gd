extends CanvasLayer

const TILE_SIZE : float = 400.0
const BASE_GRID_OFFSET_Y : float = -50.0
const LIGHT_PATTERN : Texture2D = preload("res://Assets/Background/Pattern@2x.png")
const AMOLED_PATTERN : Texture2D = preload("res://Assets/Background/pattern_amoled.svg")

@onready var pattern_rect : TextureRect = $TextureRect
@onready var gradient_bg : TextureRect = $GradientBg

var _global : Globals = null

func _ready() -> void:
	_align_pattern()
	get_viewport().size_changed.connect(_align_pattern)
	_global = get_node_or_null("/root/Global") as Globals
	if _global != null:
		_global.amoled_mode_changed.connect(_apply_amoled)
		_global.accent_color_changed.connect(_on_accent_changed)
	_apply_amoled(SaveManager.amoled_mode)

func _on_accent_changed(_new_color : Color) -> void:
	if SaveManager.amoled_mode:
		_apply_amoled(true)

func _apply_amoled(enabled : bool) -> void:
	gradient_bg.modulate = Color.BLACK if enabled else Color.WHITE
	pattern_rect.texture = AMOLED_PATTERN if enabled else LIGHT_PATTERN
	if enabled:
		var accent : Color = _global._choose_color() if _global != null else Color.WHITE
		pattern_rect.modulate = accent.lerp(Color.WHITE, 0.45)
	else:
		pattern_rect.modulate = Color(1.0, 1.0, 1.0, 0.5)

func _align_pattern() -> void:
	var pf_offset : Vector2 = Globals.get_playfield_offset(get_viewport())
	pattern_rect.offset_left = fposmod(pf_offset.x, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_top = fposmod(pf_offset.y + BASE_GRID_OFFSET_Y, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_right = TILE_SIZE
	pattern_rect.offset_bottom = TILE_SIZE
