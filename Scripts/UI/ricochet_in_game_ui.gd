extends InGameUI

class_name RicochetUI

@onready var score: Label = $MarginContainer/VBox/Score
@onready var round_label: Label = $MarginContainer/VBox/RoundLabel
@onready var ball_icon: TextureRect = $MarginContainer/VBox/HBoxContainer/BallIcon
@onready var lives: Label = $MarginContainer/VBox/HBoxContainer/Lives
@onready var feedback_label: Label = $FeedbackLabel
@onready var level_ricochet : LevelRicochet = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_RICOCHET)

var _feedback_tween : Tween

func _ready() -> void:
	super._ready()
	ball_icon.modulate = global._choose_color()
	gameplay_input_locked.connect(_on_gameplay_input_locked)

func show_feedback(msg : String, color : Color) -> void:
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	feedback_label.text = msg
	feedback_label.modulate = color
	feedback_label.modulate.a = 0.0
	feedback_label.pivot_offset = feedback_label.size * 0.5
	feedback_label.scale = Vector2(0.7, 0.7)
	feedback_label.show()
	_feedback_tween = create_tween().set_parallel(true)
	_feedback_tween.tween_property(feedback_label, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 1.0, 0.12)
	_feedback_tween.chain().tween_interval(0.35)
	_feedback_tween.chain().tween_property(feedback_label, "modulate:a", 0.0, 0.2)
	_feedback_tween.chain().tween_callback(feedback_label.hide)

func show_end(final_score : int) -> void:
	show_end_screen({
		"is_win" : false,
		"allow_name_entry" : true,
		"game_kind" : SaveManager.GameKind.RICOCHET,
		"score" : final_score,
		"score_label_text" : "Score: %d (Rd %d)" % [final_score, level_ricochet.round_num],
	})

func _on_gameplay_input_locked(locked : bool) -> void:
	if is_instance_valid(level_ricochet):
		level_ricochet.set_process_input(not locked)
		if locked:
			level_ricochet.trajectory_line.hide()
