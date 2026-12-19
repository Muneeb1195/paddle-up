extends Control

class_name PauseMenu

@onready var home: Button = $Panel/MarginContainer/MainVBox/HBoxContainer/Home
@onready var restart: Button = $Panel/MarginContainer/MainVBox/HBoxContainer/Restart
@onready var resume: Button = $Panel/MarginContainer/MainVBox/HBoxContainer/BackButton
@onready var sfx_toggle: Button = $Panel/MarginContainer/MainVBox/QuickToggles/SfxToggle
@onready var haptics_toggle: Button = $Panel/MarginContainer/MainVBox/QuickToggles/HapticsToggle
@onready var fade : Fader = Fade
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager

var _music_toggle : Button = null

func _ready() -> void:
	_music_toggle = Button.new()
	_music_toggle.custom_minimum_size = sfx_toggle.custom_minimum_size
	_music_toggle.size_flags_horizontal = sfx_toggle.size_flags_horizontal
	for toggle : Button in [sfx_toggle, _music_toggle, haptics_toggle]:
		toggle.add_theme_font_size_override("font_size", 30)
	_music_toggle.pressed.connect(_on_music_toggle_pressed)
	sfx_toggle.get_parent().add_child(_music_toggle)
	sfx_toggle.get_parent().move_child(_music_toggle, sfx_toggle.get_index() + 1)
	ButtonTweenHelper.bind_subtree(self)
	_update_toggles()

func _on_music_toggle_pressed() -> void:
	global.set_music_enabled(not save_manager.music_enabled)
	_update_toggles()

func _update_toggles() -> void:
	sfx_toggle.text = "SFX: %s" % ("On" if save_manager.sfx_enabled else "Off")
	_music_toggle.text = "Music: %s" % ("On" if save_manager.music_enabled else "Off")
	haptics_toggle.text = "Haptics: %s" % ("On" if save_manager.haptics_enabled else "Off")

func _on_sfx_toggle_pressed() -> void:
	global.set_sfx_enabled(not save_manager.sfx_enabled)
	_update_toggles()

func _on_haptics_toggle_pressed() -> void:
	global.set_haptics_enabled(not save_manager.haptics_enabled)
	_update_toggles()

func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()
	fade._unpause_game()

func _on_home_pressed() -> void:
	fade._change_scene.call_deferred(fade.main_menu)
