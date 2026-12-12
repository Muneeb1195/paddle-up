extends Control

class_name MainMenu

@onready var title_label: Label = $Label
@onready var play: TextureButton = $VBoxContainer/Play
@onready var high_scores: TextureButton = $VBoxContainer/HighScores
@onready var settings: Button = $VBoxContainer/Settings
@onready var shop: Button = $VBoxContainer/ShopButton
@onready var daily_button: Button = $DailyButton
@onready var global : Globals = Global

func _ready() -> void:
	ButtonTweenHelper.bind_subtree(self)
	global.accent_color_changed.connect(_apply_accent_color)
	_apply_accent_color(global._choose_color())
	visibility_changed.connect(_refresh_daily_strip)
	ProgressionManager.quest_progress_changed.connect(_refresh_daily_strip)
	ProgressionManager.streak_updated.connect(_on_streak_updated)
	ProgressionManager.coins_changed.connect(_on_coins_changed)
	_refresh_daily_strip()

func _on_coins_changed(_new_coins : int) -> void:
	_refresh_daily_strip()

func _on_streak_updated(_cur : int, _best : int) -> void:
	_refresh_daily_strip()

func _refresh_daily_strip() -> void:
	var streak : int = int(ProgressionManager.data.get("current_streak", 0))
	var quests : Array = ProgressionManager.data.get("daily_quests", []) as Array
	var done : int = 0
	for q_var : Variant in quests:
		var q : Dictionary = q_var as Dictionary
		if bool(q.get("completed", false)):
			done += 1
	daily_button.text = "Daily  •  %dd Streak  •  %d/%d Quests" % [streak, done, quests.size()]
	shop.text = "Shop  •  %d" % ProgressionManager.get_coins()

func _apply_accent_color(accent : Color) -> void:
	play.modulate = accent
	high_scores.modulate = accent
	if title_label.label_settings != null:
		title_label.label_settings.font_color = accent
		title_label.label_settings.shadow_color = Color(accent, 0.35)
