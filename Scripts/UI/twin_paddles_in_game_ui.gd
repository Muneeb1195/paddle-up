extends InGameUI

class_name TwinPaddlesUI

@onready var score: Label = $MarginContainer/VBox/Score
@onready var balls_label: Label = $MarginContainer/VBox/BallsLabel
@onready var ball_icon: TextureRect = $MarginContainer/VBox/HBoxContainer/BallIcon
@onready var lives: Label = $MarginContainer/VBox/HBoxContainer/Lives
@onready var countdown_label: Label = $CountdownLabel
@onready var level_twin : LevelTwinPaddles = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_TWIN_PADDLES)

func _ready() -> void:
	super._ready()
	ball_icon.modulate = global._choose_color()
	gameplay_input_locked.connect(_on_gameplay_input_locked)

func show_countdown(text : String) -> void:
	countdown_label.text = text
	countdown_label.visible = true
	countdown_label.pivot_offset = countdown_label.size * 0.5
	countdown_label.scale = Vector2(2.0, 2.0)
	countdown_label.modulate = Color(1, 0.09, 0.267)
	countdown_label.modulate.a = 0.0
	var tween : Tween = create_tween().set_parallel(true)
	tween.tween_property(countdown_label, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(countdown_label, "modulate:a", 1.0, 0.15)
	tween.tween_interval(0.5)
	tween.chain().tween_property(countdown_label, "modulate:a", 0.0, 0.15)

func hide_countdown() -> void:
	countdown_label.text = ""
	countdown_label.visible = false

func show_end(final_score : int) -> void:
	show_end_screen({
		"is_win" : false,
		"allow_name_entry" : true,
		"game_kind" : SaveManager.GameKind.TWIN_PADDLES,
		"score" : final_score,
		"score_label_text" : "Score: %d" % final_score,
	})

func _on_gameplay_input_locked(locked : bool) -> void:
	if is_instance_valid(level_twin):
		level_twin.set_physics_process(not locked)
