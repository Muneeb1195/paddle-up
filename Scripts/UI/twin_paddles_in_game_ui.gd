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
	_animate_countdown(countdown_label, text)

func hide_countdown() -> void:
	_clear_countdown(countdown_label)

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
