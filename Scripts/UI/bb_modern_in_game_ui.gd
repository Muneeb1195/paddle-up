extends InGameUI

class_name BBModInGameUi

@onready var level: Label = $MarginContainer/VBox/Level
@onready var time: Label = $MarginContainer/VBox/Time
@onready var level_bb_modern : LevelBbModern = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_BB_MODERN)
@onready var retrieve_balls: Button = $MarginContainer/RetrieveBalls

var _pulse_tween : Tween

func _ready() -> void:
	super._ready()
	gameplay_input_locked.connect(_on_gameplay_input_locked)

func _on_lose() -> void:
	show_end_screen({
		"is_win" : false,
		"allow_name_entry" : true,
		"game_kind" : SaveManager.GameKind.BB_MODERN,
		"score" : level_bb_modern.level,
		"score_label_text" : "Reached Level %d" % level_bb_modern.level,
	})

func _on_gameplay_input_locked(locked : bool) -> void:
	level_bb_modern.set_process_input(not locked)
	if locked:
		level_bb_modern.trajectory_line.hide()

func _on_retrieve_balls_pressed() -> void:
	retrieve_balls.disabled = true
	if _pulse_tween:
		_pulse_tween.kill()
		retrieve_balls.scale = Vector2.ONE
	level_bb_modern.balls.retrieve_all_balls()
	_show_toast("Balls retrieved!")

func _show_toast(text: String) -> void:
	var viewport_size : Vector2 = get_viewport().get_visible_rect().size
	var toast : Label = Label.new()
	toast.text = text
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.position = Vector2(viewport_size.x * 0.3, viewport_size.y * 0.857)
	toast.size = Vector2(viewport_size.x * 0.4, 60)
	toast.modulate = Color(0.25, 0.25, 0.25)
	toast.modulate.a = 0.0
	toast.add_theme_font_size_override("font_size", 36)
	add_child(toast)
	var tween : Tween = create_tween()
	tween.tween_property(toast, "modulate:a", 1.0, 0.2)
	tween.tween_interval(1.0)
	tween.tween_property(toast, "modulate:a", 0.0, 0.3)
	tween.tween_callback(toast.queue_free)
