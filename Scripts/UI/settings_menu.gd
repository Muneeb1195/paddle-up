extends Control

class_name SettingsMenu

const PRIVACY_POLICY_URL : String = "https://muneeb1195.github.io/paddle-up/privacy-policy.html"

@onready var sfx_button: Button = $Panel/MarginContainer/MainVBox/Options/SfxButton
@onready var haptics_button: Button = $Panel/MarginContainer/MainVBox/Options/HapticsButton
@onready var color_button: Button = $Panel/MarginContainer/MainVBox/Options/ColorButton
@onready var privacy_button: Button = $Panel/MarginContainer/MainVBox/Options/PrivacyButton
@onready var version_label: Label = $Panel/MarginContainer/MainVBox/Options/VersionLabel
@onready var back_button: Button = $Panel/MarginContainer/MainVBox/BackButton
@onready var global : Globals = Global
@onready var save_manager : SaveManagerApi = SaveManager

func _ready() -> void:
	version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	ButtonTweenHelper.bind_subtree(self)
	_refresh_labels()

func _refresh_labels() -> void:
	sfx_button.text = "Sound Effects: %s" % ("On" if save_manager.sfx_enabled else "Off")
	haptics_button.text = "Haptics: %s" % ("On" if save_manager.haptics_enabled else "Off")
	color_button.text = "Accent Color: %s" % global.get_color_name()

func _on_sfx_button_pressed() -> void:
	global.set_sfx_enabled(not save_manager.sfx_enabled)
	_refresh_labels()

func _on_haptics_button_pressed() -> void:
	global.set_haptics_enabled(not save_manager.haptics_enabled)
	_refresh_labels()

func _on_color_button_pressed() -> void:
	var next_idx : int = (int(global.chosen_color) + 1) % Globals.COLOR_NAMES.size()
	global.set_color_index(next_idx)
	_refresh_labels()

func _on_privacy_button_pressed() -> void:
	OS.shell_open(PRIVACY_POLICY_URL)
