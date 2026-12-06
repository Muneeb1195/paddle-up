extends CanvasLayer

const TILE_SIZE : float = 400.0
const BASE_GRID_OFFSET_Y : float = -50.0

@onready var pattern_rect : TextureRect = $TextureRect

func _ready() -> void:
	_align_pattern()
	get_viewport().size_changed.connect(_align_pattern)

func _align_pattern() -> void:
	var pad : Vector2 = Globals.get_playfield_padding(get_viewport())
	pattern_rect.offset_left = fposmod(pad.x, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_top = fposmod(pad.y + BASE_GRID_OFFSET_Y, TILE_SIZE) - TILE_SIZE
	pattern_rect.offset_right = TILE_SIZE
	pattern_rect.offset_bottom = TILE_SIZE
