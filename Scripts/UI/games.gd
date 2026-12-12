extends Control

class_name Games

@onready var pong: Button = $Panel/MarginContainer/VBox/Pong
@onready var bb_classic: Button = $Panel/MarginContainer/VBox/BBClassicRow/BBClassic
@onready var new_bb_classic: Button = $Panel/MarginContainer/VBox/BBClassicRow/NewBBClassic
@onready var bb_modern: Button = $Panel/MarginContainer/VBox/BBModernRow/BBModern
@onready var new_bb_modern: Button = $Panel/MarginContainer/VBox/BBModernRow/NewBBModern
@onready var twin_paddles: Button = $Panel/MarginContainer/VBox/TwinPaddles
@onready var ricochet: Button = $Panel/MarginContainer/VBox/Ricochet
@onready var back: Button = $Panel/MarginContainer/VBox/Back
@onready var save_manager : SaveManagerApi = SaveManager
@onready var fade : Fader = Fade
@onready var global : Globals = Global

const ICON_COLOR_KEYS : Array[StringName] = [
	&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color",
	&"icon_focus_color", &"icon_hover_pressed_color",
]

func _ready() -> void:
	ButtonTweenHelper.bind_subtree(self)
	global.accent_color_changed.connect(_apply_icon_accent)
	_apply_icon_accent(global._choose_color())
	visibility_changed.connect(_refresh_save_badges)
	_refresh_save_badges()

func _apply_icon_accent(accent : Color) -> void:
	for btn : Button in [pong, bb_classic, bb_modern, twin_paddles, ricochet]:
		for key : StringName in ICON_COLOR_KEYS:
			btn.add_theme_color_override(key, accent)

func _refresh_save_badges() -> void:
	if not visible:
		return
	if save_manager.bb_clas_dict.has("bb_clas_stats"):
		var stats : Dictionary = save_manager.bb_clas_dict["bb_clas_stats"]
		bb_classic.text = "Brick Breaker\nResume Lv. %d" % int(stats.get("level", 1))
		new_bb_classic.show()
	else:
		bb_classic.text = "Brick Breaker\nClassic paddle & bricks"
		new_bb_classic.hide()

	if save_manager.bb_mod_dict.has("bb_mod_stats"):
		var stats : Dictionary = save_manager.bb_mod_dict["bb_mod_stats"]
		bb_modern.text = "Ball Breaker\nResume Lv. %d" % int(stats.get("level", 1))
		new_bb_modern.show()
	else:
		bb_modern.text = "Ball Breaker\nEndless multi-ball volley"
		new_bb_modern.hide()

	_refresh_mastery_badges()

func _refresh_mastery_badges() -> void:
	var mode_buttons : Array[Array] = [
		[pong, SaveManagerApi.GameKind.PONG],
		[bb_classic, SaveManagerApi.GameKind.BB_CLASSIC],
		[bb_modern, SaveManagerApi.GameKind.BB_MODERN],
		[twin_paddles, SaveManagerApi.GameKind.TWIN_PADDLES],
		[ricochet, SaveManagerApi.GameKind.RICOCHET],
	]
	for entry : Array in mode_buttons:
		var btn : Button = entry[0] as Button
		var mode : SaveManagerApi.GameKind = entry[1] as SaveManagerApi.GameKind
		var badge_lbl : Label = btn.get_node_or_null("MasteryBadge") as Label
		if badge_lbl == null:
			badge_lbl = Label.new()
			badge_lbl.name = "MasteryBadge"
			badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_lbl.anchor_left = 1.0
			badge_lbl.anchor_right = 1.0
			badge_lbl.offset_left = -130.0
			badge_lbl.offset_top = 8.0
			badge_lbl.offset_right = -14.0
			badge_lbl.offset_bottom = 36.0
			badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			badge_lbl.add_theme_font_size_override("font_size", 20)
			btn.add_child(badge_lbl)
		var tier : String = _get_mastery_tier(mode)
		badge_lbl.text = tier
		badge_lbl.visible = not tier.is_empty()
		match tier:
			"Platinum": badge_lbl.modulate = Color("#38BDF8")
			"Gold": badge_lbl.modulate = Color("#F59E0B")
			"Silver": badge_lbl.modulate = Color("#94A3B8")
			"Bronze": badge_lbl.modulate = Color("#D97706")

func _get_mastery_tier(mode : SaveManagerApi.GameKind) -> String:
	var mode_stats : Dictionary = ProgressionManager.data.get("mode_stats", {}) as Dictionary
	var entry : Dictionary = mode_stats.get(str(int(mode)), {}) as Dictionary
	var best : int = int(entry.get("best", 0))
	var thresholds : Array[int] = [5, 10, 15, 25]
	match mode:
		SaveManagerApi.GameKind.TWIN_PADDLES: thresholds = [20, 45, 80, 130]
		SaveManagerApi.GameKind.RICOCHET: thresholds = [50, 110, 180, 280]
		SaveManagerApi.GameKind.BB_CLASSIC: thresholds = [4, 8, 14, 22]
		SaveManagerApi.GameKind.BB_MODERN: thresholds = [8, 16, 28, 45]
	if best >= thresholds[3]: return "Platinum"
	if best >= thresholds[2]: return "Gold"
	if best >= thresholds[1]: return "Silver"
	if best >= thresholds[0]: return "Bronze"
	return ""

func _on_new_bb_classic_pressed() -> void:
	save_manager.delete_save(SaveManager.GameKind.BB_CLASSIC)
	fade._change_scene(fade.bb_classic)

func _on_new_bb_modern_pressed() -> void:
	save_manager.delete_save(SaveManager.GameKind.BB_MODERN)
	fade._change_scene(fade.bb_modern)
