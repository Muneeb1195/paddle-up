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

func _ready() -> void:
	ButtonTweenHelper.bind_subtree(self)
	visibility_changed.connect(_refresh_save_badges)
	_refresh_save_badges()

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

func _on_new_bb_classic_pressed() -> void:
	save_manager.delete_save(SaveManager.GameKind.BB_CLASSIC)
	fade._change_scene(fade.bb_classic)

func _on_new_bb_modern_pressed() -> void:
	save_manager.delete_save(SaveManager.GameKind.BB_MODERN)
	fade._change_scene(fade.bb_modern)
