extends Control

class_name MainMenu

@onready var title_label: Label = $Label
@onready var play: TextureButton = $VBoxContainer/Play
@onready var high_scores: TextureButton = $VBoxContainer/HighScores
@onready var settings: Button = $VBoxContainer/Settings
@onready var version_label: Label = $VersionLabel
@onready var global : Globals = Global

func _ready() -> void:
	version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	ButtonTweenHelper.bind_subtree(self)
	global.accent_color_changed.connect(_apply_accent_color)
	_apply_accent_color(global._choose_color())

func _apply_accent_color(accent : Color) -> void:
	play.modulate = accent
	high_scores.modulate = accent
	if title_label.label_settings != null:
		title_label.label_settings.font_color = accent
		title_label.label_settings.shadow_color = Color(accent, 0.35)
