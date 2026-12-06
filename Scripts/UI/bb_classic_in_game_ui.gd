extends InGameUI

class_name BBClassicInGameUi

@onready var score: Label = $MarginContainer/VBox/Score
@onready var next_row: Label = $MarginContainer/VBox/NextRow
@onready var lives: Label = $MarginContainer/VBox/HBoxContainer/Lives
@onready var ball_icon: TextureRect = $MarginContainer/VBox/HBoxContainer/BallIcon
@onready var level_bb_classic : LevelBbClassic = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_BB_CLASSIC)

func _ready() -> void:
	super._ready()
	ball_icon.modulate = global._choose_color()
	gameplay_input_locked.connect(_on_gameplay_input_locked)

func update_hits_left(hits_left : int) -> void:
	next_row.text = "Next: %d" % hits_left
	next_row.modulate = Color(1, 0.09, 0.267) if hits_left <= 2 else Color.WHITE

func _on_lose() -> void:
	show_end_screen({
		"is_win" : false,
		"allow_name_entry" : true,
		"game_kind" : SaveManager.GameKind.BB_CLASSIC,
		"score" : level_bb_classic.level,
		"score_label_text" : "Reached Level %d" % level_bb_classic.level,
	})

func _on_gameplay_input_locked(locked : bool) -> void:
	level_bb_classic.set_process_input(not locked)
	if locked:
		level_bb_classic.trajectory_line.hide()
