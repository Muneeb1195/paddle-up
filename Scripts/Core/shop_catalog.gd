class_name ShopCatalog

const BALL_SKINS : Array[Dictionary] = [
	{"id": 0, "name": "Classic", "price": 0},
	{"id": 1, "name": "Ring", "price": 150},
	{"id": 2, "name": "Target", "price": 250},
	{"id": 3, "name": "Diamond", "price": 350},
	{"id": 4, "name": "Crosshair", "price": 450},
	{"id": 5, "name": "Orbit", "price": 550},
	{"id": 6, "name": "Star", "price": 650},
	{"id": 7, "name": "Hex", "price": 750},
	{"id": 8, "name": "Halo", "price": 900},
	{"id": 9, "name": "Prism", "price": 1200},
]

const BALL_TRAILS : Array[Dictionary] = [
	{"id": 0, "name": "None", "price": 0},
	{"id": 1, "name": "Comet", "price": 150},
	{"id": 2, "name": "Fade", "price": 250},
	{"id": 3, "name": "Dashed", "price": 350},
	{"id": 4, "name": "Glow", "price": 450},
	{"id": 5, "name": "Spark", "price": 550},
	{"id": 6, "name": "Frost", "price": 650},
	{"id": 7, "name": "Ember", "price": 750},
	{"id": 8, "name": "Neon", "price": 900},
	{"id": 9, "name": "Rainbow", "price": 1200},
]

const THEMES : Array[Dictionary] = [
	{"id": 0, "name": "Teal", "price": 0},
	{"id": 1, "name": "Cyan", "price": 0},
	{"id": 2, "name": "Emerald", "price": 0},
	{"id": 3, "name": "Charcoal", "price": 0},
	{"id": 4, "name": "Crimson", "price": 0},
	{"id": 5, "name": "Amber", "price": 300},
	{"id": 6, "name": "Violet", "price": 400},
	{"id": 7, "name": "Coral", "price": 500},
	{"id": 8, "name": "Slate", "price": 650},
	{"id": 9, "name": "Rose", "price": 800},
]

const PADDLE_STYLES : Array[Dictionary] = [
	{"id": 0, "name": "Classic", "price": 0},
	{"id": 1, "name": "Outline", "price": 150},
	{"id": 2, "name": "Striped", "price": 250},
	{"id": 3, "name": "Split", "price": 350},
	{"id": 4, "name": "Chevron", "price": 450},
	{"id": 5, "name": "Dual Bar", "price": 550},
	{"id": 6, "name": "Core", "price": 650},
	{"id": 7, "name": "Dash", "price": 750},
	{"id": 8, "name": "Glow", "price": 900},
	{"id": 9, "name": "Prism", "price": 1200},
]

static func get_items(category : String) -> Array[Dictionary]:
	match category:
		"ball_skin":
			return BALL_SKINS
		"ball_trail":
			return BALL_TRAILS
		"theme":
			return THEMES
		"paddle_style":
			return PADDLE_STYLES
	return []

static func get_item(category : String, id : int) -> Dictionary:
	for item : Dictionary in get_items(category):
		if int(item["id"]) == id:
			return item
	return {}

static func get_trail_color(trail_id : int, accent : Color) -> Color:
	match trail_id:
		1: return Color(accent, 0.75)
		2: return Color(accent, 0.45)
		3: return Color(accent, 0.65)
		4: return Color(accent.lightened(0.25), 0.7)
		5: return Color(Color("#FACC15"), 0.9)
		6: return Color(Color("#7DD3FC"), 0.75)
		7: return Color(Color("#FB923C"), 0.75)
		8: return Color(Color("#C084FC"), 0.8)
		9: return Color.from_hsv(fposmod(Time.get_ticks_msec() * 0.0005, 1.0), 0.75, 1.0, 0.75)
		_: return Color(accent, 0.0)
