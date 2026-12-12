extends CanvasLayer

class_name MainMenuUi

@onready var main_menu: MainMenu = $Control/MarginContainer/MainMenu
@onready var games : Games = $Control/MarginContainer/Games
@onready var high_score: HighScores = $Control/MarginContainer/HighScore
@onready var settings_menu: SettingsMenu = $Control/MarginContainer/SettingsMenu
@onready var fade : Fader = Fade
@onready var global : Globals = Global
@onready var menus : Array[Control] = [main_menu, games, high_score, settings_menu]
var daily_hub : DailyHub
var shop_menu : ShopMenu

func _ready() -> void:
	global.daily_seed = 0
	daily_hub = DailyHub.new()
	daily_hub.visible = false
	$Control/MarginContainer.add_child(daily_hub)
	menus.append(daily_hub)

	shop_menu = ShopMenu.new()
	shop_menu.visible = false
	$Control/MarginContainer.add_child(shop_menu)
	menus.append(shop_menu)

	_tween_menu(main_menu)

	main_menu.play.pressed.connect(_display_games)
	main_menu.high_scores.pressed.connect(_display_high_scores)
	main_menu.settings.pressed.connect(_display_settings)
	main_menu.shop.pressed.connect(_display_shop)
	main_menu.daily_button.pressed.connect(_display_daily_hub)

	high_score.back_button.pressed.connect(_display_main_menu)
	settings_menu.back_button.pressed.connect(_display_main_menu)
	daily_hub.back_button.pressed.connect(_display_main_menu)
	shop_menu.back_button.pressed.connect(_display_main_menu)

	if not bool(ProgressionManager.data.get("reminder_prompted", false)):
		_show_reminder_prompt()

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

func _display_main_menu() -> void:
	_tween_menu(main_menu)

func _display_high_scores() -> void:
	_tween_menu(high_score)

func _display_games() -> void:
	_tween_menu(games)

func _display_settings() -> void:
	_tween_menu(settings_menu)

func _display_daily_hub() -> void:
	_tween_menu(daily_hub)

func _display_shop() -> void:
	_tween_menu(shop_menu)

func _show_reminder_prompt() -> void:
	var overlay : ColorRect = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	$Control.add_child(overlay)

	var panel : Panel = Panel.new()
	panel.custom_minimum_size = Vector2(760, 480)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -380.0
	panel.offset_top = -240.0
	panel.offset_right = 380.0
	panel.offset_bottom = 240.0
	panel.add_theme_stylebox_override("panel", preload("res://Themes/Panel.tres"))
	overlay.add_child(panel)

	var margin : MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	panel.add_child(margin)

	var vbox : VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 32)
	margin.add_child(vbox)

	var title : Label = Label.new()
	title.text = "Daily Reminders"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	vbox.add_child(title)

	var body : Label = Label.new()
	body.text = "Get a gentle 7:00 PM reminder for your daily quests & seeded run? You can change this anytime in Settings."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 32)
	vbox.add_child(body)

	var hbox : HBoxContainer = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 28)
	vbox.add_child(hbox)

	var no_btn : Button = Button.new()
	no_btn.custom_minimum_size = Vector2(240, 88)
	no_btn.add_theme_font_size_override("font_size", 36)
	no_btn.text = "Not Now"
	no_btn.pressed.connect(func() -> void:
		ProgressionManager.mark_reminder_prompted(false)
		overlay.queue_free()
	)
	hbox.add_child(no_btn)

	var yes_btn : Button = Button.new()
	yes_btn.custom_minimum_size = Vector2(240, 88)
	yes_btn.add_theme_font_size_override("font_size", 36)
	yes_btn.text = "Allow"
	yes_btn.pressed.connect(func() -> void:
		ProgressionManager.mark_reminder_prompted(true)
		overlay.queue_free()
	)
	hbox.add_child(yes_btn)
	ButtonTweenHelper.bind_subtree(overlay)

func _tween_menu(s_node : Control) -> void:
	for menu : Control in menus:
		if menu.visible:
			menu.hide()

	var tween : Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(s_node.show)
	tween.tween_property(s_node, "modulate:a", 1.0, 0.22).from(0.0)
