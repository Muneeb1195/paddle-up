extends Control

class_name DailyHub

const PANEL_STYLE : StyleBoxFlat = preload("res://Themes/Panel.tres")

const MODE_NAMES : Dictionary = {
	SaveManagerApi.GameKind.PONG: "Pong",
	SaveManagerApi.GameKind.TWIN_PADDLES: "Twin Paddles",
	SaveManagerApi.GameKind.RICOCHET: "Ricochet",
	SaveManagerApi.GameKind.BB_CLASSIC: "Brick Breaker",
	SaveManagerApi.GameKind.BB_MODERN: "Ball Breaker",
}

@onready var global : Globals = Global
@onready var fade : Fader = Fade

var back_button : Button
var _rank_label : Label
var _xp_bar : ProgressBar
var _streak_label : Label
var _quests_box : VBoxContainer
var _daily_run_label : Label
var _play_daily_button : Button
var _calendar_grid : GridContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	visibility_changed.connect(_on_visibility_changed)
	refresh()
	ButtonTweenHelper.bind_subtree(self)

func _on_visibility_changed() -> void:
	if visible:
		refresh()

func _build_ui() -> void:
	var panel : Panel = Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", PANEL_STYLE)
	add_child(panel)

	var margin : MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 60)
	panel.add_child(margin)

	var vbox : VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 34)
	margin.add_child(vbox)

	var title : Label = Label.new()
	title.text = "Daily Hub"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	vbox.add_child(title)

	_rank_label = Label.new()
	_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_label.add_theme_font_size_override("font_size", 38)
	vbox.add_child(_rank_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 28)
	_xp_bar.show_percentage = false
	vbox.add_child(_xp_bar)

	_streak_label = Label.new()
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_streak_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_streak_label.add_theme_font_size_override("font_size", 36)
	vbox.add_child(_streak_label)

	var q_header : Label = Label.new()
	q_header.text = "Today's Quests"
	q_header.add_theme_font_size_override("font_size", 46)
	vbox.add_child(q_header)

	_quests_box = VBoxContainer.new()
	_quests_box.add_theme_constant_override("separation", 20)
	vbox.add_child(_quests_box)

	var run_header : Label = Label.new()
	run_header.text = "Daily Seeded Run"
	run_header.add_theme_font_size_override("font_size", 46)
	vbox.add_child(run_header)

	_daily_run_label = Label.new()
	_daily_run_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_daily_run_label.add_theme_font_size_override("font_size", 36)
	vbox.add_child(_daily_run_label)

	_play_daily_button = Button.new()
	_play_daily_button.custom_minimum_size = Vector2(0, 96)
	_play_daily_button.add_theme_font_size_override("font_size", 42)
	_play_daily_button.text = "Play Today's Run"
	_play_daily_button.pressed.connect(_on_play_daily_pressed)
	vbox.add_child(_play_daily_button)

	var cal_header : Label = Label.new()
	cal_header.text = "This Month"
	cal_header.add_theme_font_size_override("font_size", 40)
	vbox.add_child(cal_header)

	_calendar_grid = GridContainer.new()
	_calendar_grid.columns = 7
	_calendar_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_calendar_grid.add_theme_constant_override("h_separation", 18)
	_calendar_grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(_calendar_grid)

	back_button = Button.new()
	back_button.custom_minimum_size = Vector2(280, 96)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.add_theme_font_size_override("font_size", 42)
	back_button.text = "Back"
	vbox.add_child(back_button)

func refresh() -> void:
	ProgressionManager.check_daily_rollover()
	var d : Dictionary = ProgressionManager.data
	var lvl : int = int(d.get("level", 1))
	var xp : int = int(d.get("xp", 0))
	var needed : int = ProgressionManagerApi.xp_for_level(lvl)
	_rank_label.text = "Level %d  •  %d / %d XP" % [lvl, xp, needed]
	_xp_bar.max_value = float(needed)
	_xp_bar.value = float(xp)

	var cur_streak : int = int(d.get("current_streak", 0))
	var best_streak : int = int(d.get("best_streak", 0))
	var freezes : int = int(d.get("streak_freezes", 0))
	_streak_label.text = "Streak: %dd  (Best: %dd)  •  Freezes: %d" % [cur_streak, best_streak, freezes]

	for child : Node in _quests_box.get_children():
		child.queue_free()
	var quests : Array = d.get("daily_quests", []) as Array
	for q_var : Variant in quests:
		var q : Dictionary = q_var as Dictionary
		var row : VBoxContainer = VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl : Label = Label.new()
		var prog : int = int(q.get("progress", 0))
		var target : int = int(q.get("target", 1))
		var status : String = "Done" if bool(q.get("completed", false)) else "%d/%d" % [prog, target]
		lbl.text = "%s  [%s]" % [str(q.get("title", "")), status]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 34)
		row.add_child(lbl)
		var bar : ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 18)
		bar.show_percentage = false
		bar.max_value = float(target)
		bar.value = float(prog)
		row.add_child(bar)
		_quests_box.add_child(row)

	var today_seed : int = ProgressionManagerApi.get_today_seed()
	var today_str : String = ProgressionManagerApi.get_today_str()
	var daily_mode : SaveManagerApi.GameKind = DailyQuests.get_daily_mode(today_seed)
	var history : Dictionary = d.get("daily_run_history", {}) as Dictionary
	var today_medal : String = str(history.get(today_str, ""))
	var medal_text : String = today_medal.capitalize() if not today_medal.is_empty() else "Not Played"
	_daily_run_label.text = "Mode: %s  •  Medal: %s" % [str(MODE_NAMES.get(daily_mode, "Arcade")), medal_text]

	_refresh_calendar(history)

func _refresh_calendar(history : Dictionary) -> void:
	for child : Node in _calendar_grid.get_children():
		child.queue_free()
	var now : Dictionary = Time.get_date_dict_from_system()
	var year : int = int(now["year"])
	var month : int = int(now["month"])
	for day : int in range(1, 32):
		var key : String = "%04d-%02d-%02d" % [year, month, day]
		var medal : String = str(history.get(key, ""))
		var cell : Label = Label.new()
		cell.custom_minimum_size = Vector2(68, 56)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_theme_font_size_override("font_size", 32)
		cell.text = str(day)
		match medal:
			"gold":
				cell.modulate = Color("#F59E0B")
			"silver":
				cell.modulate = Color("#94A3B8")
			"bronze":
				cell.modulate = Color("#D97706")
			_:
				cell.modulate = Color(0.5, 0.5, 0.5, 0.45)
		_calendar_grid.add_child(cell)

func _on_play_daily_pressed() -> void:
	var today_seed : int = ProgressionManagerApi.get_today_seed()
	var mode : SaveManagerApi.GameKind = DailyQuests.get_daily_mode(today_seed)
	global.daily_seed = today_seed
	match mode:
		SaveManagerApi.GameKind.RICOCHET:
			fade._change_scene(fade.ricochet)
		SaveManagerApi.GameKind.BB_MODERN:
			fade._change_scene(fade.bb_modern)
		SaveManagerApi.GameKind.BB_CLASSIC:
			fade._change_scene(fade.bb_classic)
		SaveManagerApi.GameKind.TWIN_PADDLES:
			fade._change_scene(fade.twin_paddles)
		_:
			fade._change_scene(fade.pong)
