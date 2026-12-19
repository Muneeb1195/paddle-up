extends Control

class_name ShopMenu

const PANEL_STYLE : StyleBoxFlat = preload("res://Themes/Panel.tres")
const BALL_SKIN_SHADER : Shader = preload("res://Assets/Shaders/ball_skin.gdshader")
const BALL_TRAIL_DOT_SHADER : Shader = preload("res://Assets/Shaders/ball_trail_dot.gdshader")
const PADDLE_STYLE_SHADER : Shader = preload("res://Assets/Shaders/paddle_style.gdshader")
const BALL_TEX : Texture2D = preload("res://Assets/Ball/ball.png")
const PADDLE_TEX : Texture2D = preload("res://Assets/Paddle/paddle.png")

@onready var audio_manager : Audio = AudioManager
@onready var global : Globals = Global

var back_button : Button
var _coins_label : Label
var _feedback_label : Label
var _feedback_tween : Tween = null
var _grid : GridContainer
var _category : String = "ball_skin"
var _tab_buttons : Dictionary = {}
var _trail_previews : Array[Dictionary] = []
var _anim_time : float = 0.0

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
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 56)
	panel.add_child(margin)

	var vbox : VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 28)
	margin.add_child(vbox)

	var title : Label = Label.new()
	title.text = "Shop"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	vbox.add_child(title)

	_coins_label = Label.new()
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_size_override("font_size", 38)
	vbox.add_child(_coins_label)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 26)
	_feedback_label.modulate = Color("#DC2626")
	_feedback_label.modulate.a = 0.0
	_feedback_label.text = " "
	vbox.add_child(_feedback_label)

	var tabs : HBoxContainer = HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 16)
	vbox.add_child(tabs)

	var tab_defs : Array[Array] = [
		["ball_skin", "Balls"],
		["ball_trail", "Trails"],
		["theme", "Themes"],
		["paddle_style", "Paddles"],
	]
	for t : Array in tab_defs:
		var cat : String = str(t[0])
		var btn : Button = Button.new()
		btn.custom_minimum_size = Vector2(180, 76)
		btn.add_theme_font_size_override("font_size", 30)
		btn.text = str(t[1])
		btn.pressed.connect(_on_tab_pressed.bind(cat))
		tabs.add_child(btn)
		_tab_buttons[cat] = btn

	var scroll : ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var grid_margin : MarginContainer = MarginContainer.new()
	grid_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_margin.add_theme_constant_override("margin_left", 18)
	grid_margin.add_theme_constant_override("margin_top", 18)
	grid_margin.add_theme_constant_override("margin_right", 18)
	grid_margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(grid_margin)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 24)
	grid_margin.add_child(_grid)

	if OS.is_debug_build():
		var debug_btn : Button = Button.new()
		debug_btn.custom_minimum_size = Vector2(320, 68)
		debug_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		debug_btn.add_theme_font_size_override("font_size", 28)
		debug_btn.text = "Debug: Unlock All"
		debug_btn.pressed.connect(func() -> void:
			ProgressionManager.debug_unlock_all()
			refresh()
		)
		vbox.add_child(debug_btn)

	back_button = Button.new()
	back_button.custom_minimum_size = Vector2(280, 96)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.add_theme_font_size_override("font_size", 42)
	back_button.text = "Back"
	vbox.add_child(back_button)

func _on_tab_pressed(cat : String) -> void:
	_category = cat
	refresh()

func _process(delta : float) -> void:
	if not visible or _trail_previews.is_empty():
		return
	_anim_time += delta * 2.6
	var accent : Color = global._choose_color()
	for entry : Dictionary in _trail_previews:
		var trail_id : int = int(entry["id"])
		var dots : Array = entry["dots"] as Array
		var base_col : Color = ShopCatalog.get_trail_color(trail_id, accent)
		var spacing : float = 0.26 if trail_id == 3 else (0.18 if trail_id == 5 else 0.14)
		for step : int in dots.size():
			var dot : TextureRect = dots[step] as TextureRect
			var t : float = _anim_time - float(dots.size() - 1 - step) * spacing
			var x_norm : float = 0.5 + 0.42 * sin(t)
			var sz : float = dot.size.x
			dot.position = Vector2(x_norm * (140.0 - sz), (44.0 - sz) * 0.5)
			var a : float = 0.2 + float(step) * 0.2
			if trail_id == 9:
				var hue : float = fposmod(float(step) * 0.18 - _anim_time * 0.35, 1.0)
				var rcol : Color = Color.from_hsv(hue, 0.85, 1.0, a)
				dot.modulate = rcol
			else:
				dot.modulate = Color(base_col.r, base_col.g, base_col.b, a)

func refresh() -> void:
	_trail_previews.clear()
	var coins : int = ProgressionManager.get_coins()
	_coins_label.text = "Coins: %d" % coins

	var accent : Color = global._choose_color()
	for cat_key : Variant in _tab_buttons:
		var btn : Button = _tab_buttons[cat_key] as Button
		btn.modulate = accent if str(cat_key) == _category else Color.WHITE

	for child : Node in _grid.get_children():
		child.queue_free()

	var selected_id : int = ProgressionManager.get_selected(_category)
	for item : Dictionary in ShopCatalog.get_items(_category):
		var id : int = int(item["id"])
		var item_name : String = str(item["name"])
		var price : int = int(item["price"])
		var unlocked : bool = ProgressionManager.is_unlocked(_category, id)

		var card : Button = Button.new()
		card.custom_minimum_size = Vector2(0, 176)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if unlocked and id == selected_id:
			card.modulate = accent
		elif not unlocked and coins < price:
			card.modulate = Color(1.0, 1.0, 1.0, 0.55)

		var inner_margin : MarginContainer = MarginContainer.new()
		inner_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_margin.add_theme_constant_override("margin_left", 14)
		inner_margin.add_theme_constant_override("margin_top", 14)
		inner_margin.add_theme_constant_override("margin_right", 14)
		inner_margin.add_theme_constant_override("margin_bottom", 14)
		card.add_child(inner_margin)

		var card_vbox : VBoxContainer = VBoxContainer.new()
		card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vbox.add_theme_constant_override("separation", 8)
		inner_margin.add_child(card_vbox)

		card_vbox.add_child(_build_preview(id, accent))

		var name_lbl : Label = Label.new()
		name_lbl.text = item_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 28)
		card_vbox.add_child(name_lbl)

		var status_lbl : Label = Label.new()
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_lbl.add_theme_font_size_override("font_size", 24)
		if unlocked:
			status_lbl.text = "Equipped" if id == selected_id else "Equip"
		else:
			status_lbl.text = "%d Coins" % price
		card_vbox.add_child(status_lbl)

		card.pressed.connect(_on_item_pressed.bind(id, unlocked, price, card))
		_grid.add_child(card)
	ButtonTweenHelper.bind_subtree(_grid)

func _build_preview(id : int, accent : Color) -> Control:
	var holder : CenterContainer = CenterContainer.new()
	holder.custom_minimum_size = Vector2(0, 56)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	match _category:
		"ball_skin":
			var tex : TextureRect = TextureRect.new()
			tex.texture = BALL_TEX
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(48, 48)
			tex.modulate = accent
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if id > 0:
				var mat : ShaderMaterial = ShaderMaterial.new()
				mat.shader = BALL_SKIN_SHADER
				mat.set_shader_parameter("skin_id", id)
				tex.material = mat
			holder.add_child(tex)
		"ball_trail":
			if id == 0:
				var dot : TextureRect = TextureRect.new()
				dot.texture = BALL_TEX
				dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				dot.custom_minimum_size = Vector2(22, 22)
				dot.modulate = Color(0.5, 0.5, 0.5, 0.4)
				dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				holder.add_child(dot)
			else:
				var track : Control = Control.new()
				track.custom_minimum_size = Vector2(140, 44)
				track.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var dots : Array[TextureRect] = []
				var trail_col : Color = ShopCatalog.get_trail_color(id, accent)
				for step : int in 5:
					var sz : float = 12.0 + float(step) * 4.5
					if id == 4:
						sz += 4.0
					elif id == 5:
						sz = 10.0 + float(step) * 3.5
					var dot : TextureRect = TextureRect.new()
					dot.texture = BALL_TEX
					dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					dot.size = Vector2(sz, sz)
					dot.modulate = Color(trail_col.r, trail_col.g, trail_col.b, 0.2 + float(step) * 0.2)
					var tmat : ShaderMaterial = ShaderMaterial.new()
					tmat.shader = BALL_TRAIL_DOT_SHADER
					tmat.set_shader_parameter("trail_id", id)
					dot.material = tmat
					dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
					track.add_child(dot)
					dots.append(dot)
				_trail_previews.append({"id": id, "dots": dots})
				holder.add_child(track)
		"theme":
			var swatch : Panel = Panel.new()
			swatch.custom_minimum_size = Vector2(64, 38)
			swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb : StyleBoxFlat = StyleBoxFlat.new()
			sb.bg_color = _get_theme_color(id)
			sb.set_corner_radius_all(10)
			swatch.add_theme_stylebox_override("panel", sb)
			holder.add_child(swatch)
		"paddle_style":
			var pad : TextureRect = TextureRect.new()
			pad.texture = PADDLE_TEX
			pad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pad.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pad.custom_minimum_size = Vector2(140, 32)
			pad.modulate = accent
			pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mat : ShaderMaterial = ShaderMaterial.new()
			mat.shader = PADDLE_STYLE_SHADER
			mat.set_shader_parameter("style_id", id)
			pad.material = mat
			holder.add_child(pad)

	return holder

func _get_theme_color(idx : int) -> Color:
	if idx >= 5 and idx - 5 < Globals.UNLOCKABLE_COLORS.size():
		return Globals.UNLOCKABLE_COLORS[idx - 5]
	match idx:
		0: return global.color_a
		1: return global.color_b
		2: return global.color_c
		3: return global.color_d
		4: return global.color_e
		_: return Color.WHITE

func _on_item_pressed(id : int, unlocked : bool, price : int, card : Button) -> void:
	card.release_focus()
	if unlocked:
		if ProgressionManager.equip_item(_category, id):
			refresh()
	else:
		if ProgressionManager.buy_item(_category, id):
			audio_manager.play_coin_buy()
			global.vibrate(15, 0.3)
			refresh()
		else:
			var missing : int = maxi(1, price - ProgressionManager.get_coins())
			_show_not_enough_coins(missing, card)

func _show_not_enough_coins(missing : int, card : Button) -> void:
	audio_manager.play_soft_deny()
	global.vibrate(15, 0.2)
	_feedback_label.text = "Not enough coins! Need %d more" % missing
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_label.modulate.a = 1.0
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(1.2)
	_feedback_tween.tween_property(_feedback_label, "modulate:a", 0.0, 0.35)
	var orig_mod : Color = card.modulate
	card.modulate = Color(1.0, 0.45, 0.45, 0.85)
	var card_tween : Tween = create_tween()
	card_tween.tween_property(card, "modulate", orig_mod, 0.25)
