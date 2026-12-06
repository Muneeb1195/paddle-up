extends CanvasLayer

class_name MainMenuUi

@onready var main_menu: MainMenu = $Control/MarginContainer/MainMenu
@onready var games : Games = $Control/MarginContainer/Games
@onready var high_score: HighScores = $Control/MarginContainer/HighScore
@onready var settings_menu: SettingsMenu = $Control/MarginContainer/SettingsMenu
@onready var root_margin: MarginContainer = $Control/MarginContainer
@onready var fade : Fader = Fade
@onready var global : Globals = Global
@onready var menus : Array[Control] = [main_menu, games, high_score, settings_menu]

func _ready() -> void:
	_apply_safe_area()
	_tween_menu(main_menu)

	main_menu.play.pressed.connect(_display_games)
	main_menu.high_scores.pressed.connect(_display_high_scores)
	main_menu.settings.pressed.connect(_display_settings)

	high_score.back_button.pressed.connect(_display_main_menu)
	settings_menu.back_button.pressed.connect(_display_main_menu)

	games.pong.pressed.connect(fade._change_scene.bind(fade.pong))
	games.bb_classic.pressed.connect(fade._change_scene.bind(fade.bb_classic))
	games.bb_modern.pressed.connect(fade._change_scene.bind(fade.bb_modern))
	games.twin_paddles.pressed.connect(fade._change_scene.bind(fade.twin_paddles))
	games.ricochet.pressed.connect(fade._change_scene.bind(fade.ricochet))
	games.back.pressed.connect(_display_main_menu)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not main_menu.visible:
			_display_main_menu()
		else:
			get_tree().quit()

func _apply_safe_area() -> void:
	var screen_size : Vector2i = DisplayServer.window_get_size()
	var safe : Rect2i = DisplayServer.get_display_safe_area()
	if screen_size.x <= 0 or screen_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var vp_size : Vector2 = get_viewport().get_visible_rect().size
	var scale_y : float = vp_size.y / float(screen_size.y)
	var top_inset : int = int(ceil(float(safe.position.y) * scale_y))
	var bottom_inset : int = int(ceil(float(screen_size.y - (safe.position.y + safe.size.y)) * scale_y))
	if top_inset > 0:
		root_margin.add_theme_constant_override("margin_top", 20 + top_inset)
	if bottom_inset > 0:
		root_margin.add_theme_constant_override("margin_bottom", 20 + bottom_inset)

func _display_main_menu() -> void:
	_tween_menu(main_menu)

func _display_high_scores() -> void:
	_tween_menu(high_score)

func _display_games() -> void:
	_tween_menu(games)

func _display_settings() -> void:
	_tween_menu(settings_menu)

func _tween_menu(s_node : Control) -> void:
	for menu : Control in menus:
		if menu.visible:
			menu.hide()

	var tween : Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(s_node.show)
	tween.tween_property(s_node, "modulate:a", 1.0, 0.22).from(0.0)
