extends InGameUI

class_name PongUI

@onready var cpu_points: Label = $MarginContainer/VBox/CpuPoints
@onready var player_points: Label = $MarginContainer/VBox/PlayerPoints
@onready var player: Player = get_tree().get_first_node_in_group(GameConfig.GROUP_PLAYER)
@onready var level_pong : LevelPong = get_tree().get_first_node_in_group(GameConfig.GROUP_LEVEL_PONG)
@onready var difficulty_menu: DifficultyMenu = $DifficultyMenu
@onready var rally_label: Label = $MarginContainer/VBox/RallyLabel
@onready var speed_label: Label = $MarginContainer/VBox/SpeedLabel
@onready var countdown_label: Label = $CountdownLabel

var _score_flash_tween : Tween

func _ready() -> void:
	super._ready()
	gameplay_input_locked.connect(_on_gameplay_input_locked)
	_set_paused(true)
	difficulty_menu.easy.pressed.connect(_start_game)
	difficulty_menu.medium.pressed.connect(_start_game)
	difficulty_menu.hard.pressed.connect(_start_game)

func _show_initial_overlay() -> void:
	margin_container.hide()
	_tween_menu(difficulty_menu, null)

func _start_game() -> void:
	_tween_menu(margin_container, difficulty_menu)
	_set_paused(false)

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

func update_rally(count : int) -> void:
	if count >= 3:
		rally_label.text = "Rally: %d" % count
		rally_label.visible = true
		rally_label.modulate.a = 1.0
		if count >= 10:
			rally_label.modulate = Color(1, 0.09, 0.267)
		elif count >= 5:
			rally_label.modulate = Color(0.8, 0.4, 0.0)
		else:
			rally_label.modulate = Color(0.227451, 0.227451, 0.227451)
	else:
		rally_label.visible = false

func update_speed_indicator(current_speed : int, base_speed : int) -> void:
	var ratio : float = float(current_speed) / float(base_speed)
	if ratio <= 1.0:
		speed_label.visible = false
		return
	speed_label.visible = true
	if ratio >= 2.5:
		speed_label.text = ">>> MAX SPEED <<<"
		speed_label.modulate = Color(1, 0.09, 0.267)
	elif ratio >= 2.0:
		speed_label.text = ">> FAST >>"
		speed_label.modulate = Color(0.8, 0.2, 0.0)
	elif ratio >= 1.5:
		speed_label.text = "> QUICK >"
		speed_label.modulate = Color(0.8, 0.4, 0.0)
	else:
		speed_label.text = "Speeding Up..."
		speed_label.modulate = Color(0.227451, 0.227451, 0.227451)

func flash_score(cpu_scored : bool) -> void:
	if _score_flash_tween and _score_flash_tween.is_valid():
		_score_flash_tween.kill()
	var flash_color : Color = Color(1, 0.09, 0.267) if cpu_scored else global._choose_color()
	margin_container.modulate = flash_color
	_score_flash_tween = create_tween()
	_score_flash_tween.tween_property(margin_container, "modulate", Color.WHITE, 0.4).set_ease(Tween.EASE_OUT)

func _display_win_screen() -> void:
	show_end_screen({
		"is_win" : true,
		"allow_name_entry" : true,
		"game_kind" : SaveManager.GameKind.PONG,
		"score" : level_pong.player_points - level_pong.cpu_points,
		"name_suffix" : " Won By",
		"score_label_text" : "Won %d - %d" % [level_pong.player_points, level_pong.cpu_points],
	})

func _display_lose_screen() -> void:
	save_manager.add_high_score(SaveManager.GameKind.PONG, "CPU Won By", level_pong.cpu_points - level_pong.player_points)
	show_end_screen({
		"is_win" : false,
		"score_label_text" : "Lost %d - %d" % [level_pong.player_points, level_pong.cpu_points],
	})

func _on_gameplay_input_locked(locked : bool) -> void:
	player.set_process_input(not locked)
	player.set_physics_process(not locked)
