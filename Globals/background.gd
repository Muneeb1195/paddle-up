extends CanvasLayer

const TILE_SIZE : float = 400.0
const BASE_GRID_OFFSET_Y : float = -50.0

@onready var pattern_rect : TextureRect = $TextureRect
@onready var gradient_bg : TextureRect = $GradientBg

func _ready() -> void:
	_align_pattern()
	get_viewport().size_changed.connect(_align_pattern)
	var g : Globals = get_node_or_null("/root/Global") as Globals
	if g != null:
		g.amoled_mode_changed.connect(_apply_amoled)
	_apply_amoled(SaveManager.amoled_mode)

func _apply_amoled(enabled : bool) -> void:
	gradient_bg.modulate = Color.BLACK if enabled else Color.WHITE
	pattern_rect.modulate = Color(1.0, 1.0, 1.0, 0.08 if enabled else 0.5)

func _align_pattern() -> void:
	var pf_offset : Vector2 = Globals.get_playfield_offset(get_viewport())
	pattern_rect.offset_left = fposmod(pf_offset.x, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_top = fposmod(pf_offset.y + BASE_GRID_OFFSET_Y, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_right = TILE_SIZE
	pattern_rect.offset_bottom = TILE_SIZE
