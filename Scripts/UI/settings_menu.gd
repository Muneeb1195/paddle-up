extends Control

class_name SettingsMenu

const PRIVACY_POLICY_URL : String = "https://muneeb1195.github.io/paddle-up/privacy-policy.html"

@onready var sfx_button: Button = $Panel/MarginContainer/MainVBox/Options/SfxButton
@onready var haptics_button: Button = $Panel/MarginContainer/MainVBox/Options/HapticsButton
@onready var color_button: Button = $Panel/MarginContainer/MainVBox/Options/ColorButton
@onready var reminder_button: Button = $Panel/MarginContainer/MainVBox/Options/ReminderButton
@onready var privacy_button: Button = $Panel/MarginContainer/MainVBox/Options/PrivacyButton
@onready var version_label: Label = $Panel/MarginContainer/MainVBox/Options/VersionLabel
@onready var back_button: Button = $Panel/MarginContainer/MainVBox/BackButton
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager

var _shadows_button : Button = null
var _music_button : Button = null
var _amoled_button : Button = null
var _fps_button : Button = null

func _ready() -> void:
	version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	var options : VBoxContainer = $Panel/MarginContainer/MainVBox/Options
	_music_button = Button.new()
	_music_button.custom_minimum_size = Vector2(520, 88)
	_music_button.add_theme_font_size_override("font_size", 36)
	_music_button.pressed.connect(_on_music_button_pressed)
	options.add_child(_music_button)
	options.move_child(_music_button, sfx_button.get_index() + 1)
	_amoled_button = Button.new()
	_amoled_button.custom_minimum_size = Vector2(520, 88)
	_amoled_button.add_theme_font_size_override("font_size", 36)
	_amoled_button.pressed.connect(_on_amoled_button_pressed)
	options.add_child(_amoled_button)
	options.move_child(_amoled_button, color_button.get_index())
	_fps_button = Button.new()
	_fps_button.custom_minimum_size = Vector2(520, 88)
	_fps_button.add_theme_font_size_override("font_size", 36)
	_fps_button.pressed.connect(_on_fps_button_pressed)
	options.add_child(_fps_button)
	options.move_child(_fps_button, _amoled_button.get_index() + 1)
	if OS.is_debug_build():
		_shadows_button = Button.new()
		_shadows_button.custom_minimum_size = Vector2(520, 88)
		_shadows_button.add_theme_font_size_override("font_size", 36)
		_shadows_button.pressed.connect(_on_shadows_button_pressed)
		options.add_child(_shadows_button)
		options.move_child(_shadows_button, version_label.get_index())
	ButtonTweenHelper.bind_subtree(self)
	_refresh_labels()

func _refresh_labels() -> void:
	sfx_button.text = "Sound Effects: %s" % ("On" if save_manager.sfx_enabled else "Off")
	if _music_button != null:
		_music_button.text = "Music: %s" % ("On" if save_manager.music_enabled else "Off")
	haptics_button.text = "Haptics: %s" % ("On" if save_manager.haptics_enabled else "Off")
	var unlocked : Array[int] = ProgressionManager.get_unlocked_themes()
	color_button.text = "Accent Color: %s (%d/%d)" % [global.get_color_name(), unlocked.size(), Globals.COLOR_NAMES.size()]
	reminder_button.text = "Daily Reminder: %s" % ("7:00 PM" if bool(ProgressionManager.data.get("reminder_enabled", false)) else "Off")
	if _amoled_button != null:
		_amoled_button.text = "Display: %s" % ("AMOLED" if save_manager.amoled_mode else "Light")
	if _fps_button != null:
		_fps_button.text = "Frame Rate: %s" % ("Max" if save_manager.high_refresh_rate else "60 FPS")
	if _shadows_button != null:
		_shadows_button.text = "Shadows (Debug): %s" % ("On" if global.shadows_enabled else "Off")

func _on_sfx_button_pressed() -> void:
	global.set_sfx_enabled(not save_manager.sfx_enabled)
	_refresh_labels()

func _on_music_button_pressed() -> void:
	global.set_music_enabled(not save_manager.music_enabled)
	_refresh_labels()

func _on_amoled_button_pressed() -> void:
	global.set_amoled_mode(not save_manager.amoled_mode)
	_refresh_labels()

func _on_fps_button_pressed() -> void:
	global.set_high_refresh_rate(not save_manager.high_refresh_rate)
	_refresh_labels()

func _on_haptics_button_pressed() -> void:
	global.set_haptics_enabled(not save_manager.haptics_enabled)
	_refresh_labels()

func _on_color_button_pressed() -> void:
	var unlocked : Array[int] = ProgressionManager.get_unlocked_themes()
	if unlocked.is_empty():
		return
	var cur : int = int(global.chosen_color)
	var pos : int = unlocked.find(cur)
	var next_idx : int = unlocked[(pos + 1) % unlocked.size()]
	global.set_color_index(next_idx)
	_refresh_labels()

func _on_privacy_button_pressed() -> void:
	OS.shell_open(PRIVACY_POLICY_URL)

func _on_reminder_button_pressed() -> void:
	ProgressionManager.set_reminder_enabled(not bool(ProgressionManager.data.get("reminder_enabled", false)))
	_refresh_labels()

func _on_shadows_button_pressed() -> void:
	global.shadows_enabled = not global.shadows_enabled
	_refresh_labels()
