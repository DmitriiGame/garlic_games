extends Control
## Экран комнаты: шапка с часами, выходы 2×2 и «Осмотреться».

signal moved(to: String)
signal looked
signal closed_look
signal acted(action_id: String)
signal help_pressed
signal chosen(object_id: String, choice_id: String)
signal mitya_picked(which: String)

const Palette := preload("res://scripts/door_theme.gd")
const Chalk := preload("res://scripts/chalk_style.gd")
const Icon := preload("res://scripts/chalk_icon.gd")
const SpotIcon := preload("res://scripts/spot_icon.gd")

var display: Font
var body: Font
var title_label: Label
var clock_label: Label
var path_label: Label
var art_host: Panel
var night_photo: TextureRect
var day_photo: TextureRect
var light_tint: ColorRect
var ink_mat: ShaderMaterial
var name_label: Label
var flat_label: Label
var desc_label: Label
var result_label: Label
var look_caption: Label
var empty_label: Label
var exit_grid: GridContainer
var action_list: VBoxContainer
var exits_block: Control
var look_block: Control
var spacer: Control
var inspect_block: VBoxContainer
var look_button: Button
var spot_layer: Control
var card_id := ""
var exit_to := ""
var shown_room := ""
var icon_mode := false
var mitya_layer: Control
var mitya_photo: TextureRect
var mitya_text: Label
var mitya_choices: Control
var mitya_back: Button


func setup(display_font: Font, body_font: Font, stats: Control) -> void:
	display = display_font
	body = body_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(box)
	box.add_child(_header())
	path_label = _label("", 20, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(path_label)
	box.add_child(stats)
	box.add_child(_art())
	box.add_child(_text_panel())
	spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	inspect_block = VBoxContainer.new()
	inspect_block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspect_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspect_block.add_theme_constant_override("separation", 8)
	box.add_child(inspect_block)
	exits_block = _exits_block()
	look_block = _look_block()
	box.add_child(exits_block)
	box.add_child(look_block)
	_build_mitya()


func refresh() -> void:
	var chapter := Game.chapter
	title_label.text = "Глава %d · %s" % [chapter, Game.chapter_title(chapter)]
	clock_label.text = World.clock_text()
	var line := Game.progress_line()
	path_label.text = line
	path_label.visible = line != ""
	var here: Dictionary = World.room()
	name_label.text = str(here.get("name", ""))
	var flat := str(here.get("flat", ""))
	flat_label.text = "кв. %s" % flat if flat != "" else ""
	flat_label.visible = flat != ""
	desc_label.text = str(here.get("desc", ""))
	desc_label.visible = World.inspect_grid
	var result := World.last_result if World.show_result else ""
	result_label.text = result
	result_label.visible = result != "" and World.inspect_grid
	_show_art(here)
	_fill_exits()
	_fill_actions()
	var open := World.looking
	icon_mode = not World.inspect_grid
	var grid := World.inspect_grid and not open
	if card_id != "" and not _room_has_object(card_id):
		card_id = ""
	if card_id != "":
		for obj in World.inspect_objects():
			if str(obj.get("id", "")) == card_id and bool(obj.get("done", false)) and World.show_result:
				card_id = ""
				break
	if shown_room != str(here.get("id", "")):
		shown_room = str(here.get("id", ""))
		card_id = ""
		exit_to = ""
	if exit_to != "" and not _room_has_exit(exit_to):
		exit_to = ""
	spacer.visible = false
	inspect_block.visible = icon_mode or grid
	if look_button != null:
		look_button.visible = false
	exits_block.visible = World.inspect_grid and not open
	look_block.visible = World.inspect_grid and open
	if open and World.inspect_grid:
		look_caption.text = "Осмотреться · %s" % str(here.get("name", ""))
	if grid:
		_fill_inspect()
	elif icon_mode:
		_fill_icon_detail()
	_sync_spots()
	_sync_mitya()
	apply_light()


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	title_label = _label("Глава 1", 22, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(title_label)
	row.add_child(_clock())
	var help := _plain_button("?", 56)
	help.custom_minimum_size = Vector2(56, 52)
	help.add_theme_font_size_override("font_size", 28)
	help.pressed.connect(func() -> void: help_pressed.emit())
	row.add_child(help)
	return row


func _clock() -> Control:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(156, 48)
	chip.add_theme_stylebox_override("panel", Chalk.button(8))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var icon := Icon.new()
	icon.kind = "clock"
	icon.custom_minimum_size = Vector2(26, 26)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	clock_label = _label("Пн 08:15", 22, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(clock_label)
	chip.add_child(row)
	return chip


func _art() -> Control:
	art_host = Panel.new()
	art_host.custom_minimum_size = Vector2(0, 280)
	art_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art_host.clip_contents = true
	art_host.add_theme_stylebox_override("panel", Chalk.panel(12))
	art_host.resized.connect(_fit_art)
	ink_mat = ShaderMaterial.new()
	ink_mat.shader = preload("res://shaders/ink_photo.gdshader")
	ink_mat.set_shader_parameter("ink", Palette.INK)
	ink_mat.set_shader_parameter("marker", Palette.MARKER)
	night_photo = _scene_rect()
	day_photo = _scene_rect()
	light_tint = ColorRect.new()
	light_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	light_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_tint.color = Color(0, 0, 0, 0)
	art_host.add_child(night_photo)
	art_host.add_child(day_photo)
	art_host.add_child(light_tint)
	spot_layer = Control.new()
	spot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	spot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_host.add_child(spot_layer)
	return art_host


func _scene_rect() -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _fit_art() -> void:
	if art_host == null:
		return
	var w := art_host.size.x
	if w < 32.0:
		return
	art_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var h := w * 720.0 / 1280.0
	if absf(art_host.custom_minimum_size.y - h) >= 1.0:
		art_host.custom_minimum_size = Vector2(0, h)
	_place_spots()


func _text_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", Chalk.panel(14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 8)
	names.alignment = BoxContainer.ALIGNMENT_BEGIN
	name_label = _label("Комната", 36, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	names.add_child(name_label)
	flat_label = _label("кв. 15", 18, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
	flat_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	names.add_child(flat_label)
	box.add_child(names)
	desc_label = _label("", 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc_label)
	result_label = _label("", 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.visible = false
	box.add_child(result_label)
	panel.add_child(box)
	return panel


func _exits_block() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	exit_grid = GridContainer.new()
	exit_grid.columns = 2
	exit_grid.add_theme_constant_override("h_separation", 10)
	exit_grid.add_theme_constant_override("v_separation", 10)
	box.add_child(exit_grid)
	look_button = _wide_button("Осмотреться", "eye")
	look_button.pressed.connect(func() -> void: looked.emit())
	box.add_child(look_button)
	return box


func _look_block() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.visible = false
	look_caption = _label("Осмотреться", 20, Palette.MARKER, body, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(look_caption)
	action_list = VBoxContainer.new()
	action_list.add_theme_constant_override("separation", 8)
	box.add_child(action_list)
	empty_label = _label("Пока ничего не бросается в глаза.", 22, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(empty_label)
	var back := _plain_button("↩ К выходам", 72)
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(func() -> void: closed_look.emit())
	box.add_child(back)
	return box


func _fill_exits() -> void:
	for child in exit_grid.get_children():
		child.queue_free()
	var crowded := World.inspect_grid and World.exits().size() >= 4
	var tall := 68 if crowded else 84
	var caption_size := 24 if crowded else 30
	for item in World.exits():
		var to_id := str(item.get("to", ""))
		var enabled := bool(item.get("enabled", false))
		var lock := str(item.get("lock", ""))
		var button := _plain_button("", tall)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = not enabled
		if not enabled:
			_dim(button)
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		row.offset_right = -12
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		if lock == "boarded" or lock == "flooded":
			var icon := Icon.new()
			icon.kind = "boards"
			icon.custom_minimum_size = Vector2(28, 28)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caption := _label(str(item.get("label", "")), caption_size, Palette.INK if enabled else Palette.MUTED, display, HORIZONTAL_ALIGNMENT_CENTER)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(caption)
		var sub := str(item.get("sub", ""))
		if sub != "":
			var sub_color := Palette.MARKER if lock == "boarded" or lock == "flooded" else Palette.MUTED
			var line := _label(sub, 16, sub_color, body, HORIZONTAL_ALIGNMENT_CENTER)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(line)
		row.add_child(stack)
		button.add_child(row)
		if enabled:
			button.pressed.connect(func() -> void: moved.emit(to_id))
		exit_grid.add_child(button)


func _fill_actions() -> void:
	for child in action_list.get_children():
		child.queue_free()
	var actions := World.visible_actions()
	empty_label.visible = actions.is_empty()
	for action in actions:
		var id := str(action.get("id", ""))
		var button := _plain_button("", 86)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 16
		row.offset_right = -12
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		var icon := Icon.new()
		icon.kind = str(action.get("icon", "dot"))
		icon.custom_minimum_size = Vector2(36, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caption := _label(str(action.get("label", "")), 28, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(caption)
		var sub := str(action.get("sub", ""))
		if sub != "":
			var line := _label(sub, 18, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(line)
		row.add_child(stack)
		button.add_child(row)
		button.pressed.connect(func() -> void: acted.emit(id))
		action_list.add_child(button)


func _wide_button(text: String, icon_kind: String) -> Button:
	var button := _plain_button("", 74)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	var icon := Icon.new()
	icon.kind = icon_kind
	icon.custom_minimum_size = Vector2(28, 28)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var caption := _label(text, 30, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	button.add_child(row)
	return button


func _plain_button(text: String, height: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0, height)
	button.add_theme_font_override("font", display)
	button.add_theme_font_size_override("font_size", 30)
	var normal := Chalk.button(12)
	var hot := Chalk.button(12)
	hot.modulate_color = Color(1.08, 0.9, 0.86)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot)
	button.add_theme_stylebox_override("pressed", hot)
	button.add_theme_stylebox_override("focus", hot)
	button.add_theme_stylebox_override("disabled", Chalk.button(12))
	button.add_theme_color_override("font_color", Palette.INK)
	button.add_theme_color_override("font_hover_color", Palette.MARKER)
	button.add_theme_color_override("font_pressed_color", Palette.MARKER)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)
	return button


func _dim(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := button.get_theme_stylebox(state)
		if style is StyleBoxTexture:
			var copy := (style as StyleBoxTexture).duplicate() as StyleBoxTexture
			copy.modulate_color = Color(0.42, 0.38, 0.34)
			button.add_theme_stylebox_override(state, copy)


func _show_art(here: Dictionary) -> void:
	if night_photo == null:
		return
	var art: Dictionary = World.room_art(str(here.get("id", "")))
	var night := _load_tex(str(art.get("night", "")))
	var day := _load_tex(str(art.get("day", "")))
	if night == null:
		night_photo.material = ink_mat
		night_photo.texture = _load_tex(Game.illustration_path({
			"scene": str(here.get("scene", "quiet")),
			"image": str(here.get("image", "")),
		}))
		night_photo.modulate = Color.WHITE
		day_photo.texture = null
		day_photo.visible = false
		light_tint.visible = false
		return
	night_photo.material = null
	night_photo.texture = night
	day_photo.texture = day
	day_photo.visible = day != null
	light_tint.visible = true
	apply_light()


func apply_light() -> void:
	if night_photo == null or night_photo.material != null:
		return
	var light: Dictionary = World.daylight()
	var amount := float(light.get("day", 0.0))
	var has_day := day_photo.texture != null
	day_photo.visible = has_day
	night_photo.visible = true
	if has_day:
		day_photo.modulate = Color(1, 1, 1, amount)
		night_photo.modulate = Color.WHITE
	else:
		var lift := float(light.get("lift", 1.0))
		night_photo.modulate = Color(lift, lift, lift, 1.0)
	var tint: Color = light.get("tint", Color(0, 0, 0, 0))
	light_tint.color = tint
	light_tint.visible = tint.a > 0.004
	if card_id != "" and World.inspect_grid:
		night_photo.modulate = Color(night_photo.modulate.r * 0.45, night_photo.modulate.g * 0.45, night_photo.modulate.b * 0.45, night_photo.modulate.a)
		if has_day:
			day_photo.modulate = Color(0.45, 0.45, 0.45, day_photo.modulate.a)
		light_tint.color = Color(0, 0, 0, maxf(light_tint.color.a, 0.35))
		light_tint.visible = true


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	var texture := load(path)
	return texture as Texture2D


func open_card(id: String) -> void:
	card_id = id
	exit_to = ""
	if icon_mode:
		World.mark_seen(id)
		_fill_icon_detail()
		_sync_spots()
		apply_light()
		return
	if inspect_block != null and inspect_block.visible:
		_fill_inspect()
		apply_light()


func _room_has_object(id: String) -> bool:
	for obj in World.inspect_objects():
		if str(obj.get("id", "")) == id:
			return true
	return false


func _room_has_exit(to_id: String) -> bool:
	for item in World.exits():
		if str(item.get("to", "")) == to_id:
			return true
	return false


func _fill_inspect() -> void:
	if inspect_block == null:
		return
	for child in inspect_block.get_children():
		child.queue_free()
	var views: Array = World.inspect_objects()
	if card_id != "":
		var picked: Dictionary = {}
		for obj in views:
			if str(obj.get("id", "")) == card_id:
				picked = obj
				break
		if picked.is_empty():
			card_id = ""
		else:
			inspect_block.add_child(_inspect_head("Осмотр · %s" % str(picked.get("label", ""))))
			inspect_block.add_child(_inspect_card(picked))
			return
	inspect_block.add_child(_inspect_head("Что осмотреть"))
	inspect_block.add_child(_inspect_grid(views))


func _inspect_head(text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_hairline())
	var label := _label(text, 18, Palette.MARKER, display, HORIZONTAL_ALIGNMENT_CENTER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	row.add_child(_hairline())
	return row


func _hairline() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color(Palette.RUST.r, Palette.RUST.g, Palette.RUST.b, 0.55)
	rule.custom_minimum_size = Vector2(12, 2)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _inspect_grid(views: Array) -> Control:
	var grid := GridContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 2 if views.size() <= 4 else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var label_size := 16 if grid.columns == 3 else 18
	for obj in views:
		grid.add_child(_tile(obj, label_size))
	return grid


func _tile(obj: Dictionary, label_size: int) -> Control:
	var id := str(obj.get("id", ""))
	var hot := bool(obj.get("hot", false))
	var done := bool(obj.get("done", false))
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	button.clip_contents = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 72)
	var normal := Chalk.button(4)
	var hot_box := Chalk.button(4)
	hot_box.modulate_color = Color(1.08, 0.9, 0.86)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot_box)
	button.add_theme_stylebox_override("pressed", hot_box)
	button.add_theme_stylebox_override("focus", normal)
	var pic := TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 4
	pic.offset_top = 4
	pic.offset_right = -4
	pic.offset_bottom = -32
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = _crop_tex(_night_art(), obj.get("crop", []))
	if done:
		pic.modulate = Color(0.55, 0.52, 0.48)
	button.add_child(pic)
	var caption := _label(str(obj.get("label", "")), label_size, Palette.MUTED if done else Palette.INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -32
	caption.offset_bottom = -2
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(caption)
	if hot:
		button.add_child(_badge("!", true))
	elif done:
		button.add_child(_badge("✓", false))
	button.pressed.connect(func() -> void:
		card_id = id
		_fill_inspect()
		apply_light()
	)
	return button


func _badge(text: String, hot: bool) -> Control:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -40
	panel.offset_top = 6
	panel.offset_right = -6
	panel.offset_bottom = 40
	var style := StyleBoxFlat.new()
	style.bg_color = Color("b8322a") if hot else Color(0.05, 0.04, 0.035, 0.9)
	style.set_corner_radius_all(16)
	style.border_color = Color("1a0d0b") if hot else Color("6e6458")
	style.set_border_width_all(3 if hot else 2)
	panel.add_theme_stylebox_override("panel", style)
	var label := _label(text, 20 if hot else 18, Color("f6e7cf") if hot else Color("9c9082"), display if hot else body, HORIZONTAL_ALIGNMENT_CENTER)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	return panel


func _inspect_card(obj: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Chalk.panel(8))
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(148, 96)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", Chalk.button(2))
	var pic := TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 4
	pic.offset_top = 4
	pic.offset_right = -4
	pic.offset_bottom = -4
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = _crop_tex(_night_art(), obj.get("crop", []))
	frame.add_child(pic)
	row.add_child(frame)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 6)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	if bool(obj.get("hot", false)):
		var mark := Panel.new()
		mark.custom_minimum_size = Vector2(28, 28)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark_style := StyleBoxFlat.new()
		mark_style.bg_color = Color("b8322a")
		mark_style.set_corner_radius_all(14)
		mark.add_theme_stylebox_override("panel", mark_style)
		var bang := _label("!", 16, Color("f6e7cf"), display, HORIZONTAL_ALIGNMENT_CENTER)
		bang.set_anchors_preset(Control.PRESET_FULL_RECT)
		bang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(bang)
		title_row.add_child(mark)
	var title := _label(str(obj.get("title", "")), 22, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	copy.add_child(title_row)
	var body_label := _label(str(obj.get("text", "")), 20, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_child(body_label)
	row.add_child(copy)
	box.add_child(row)
	var choices: Array = obj.get("choices", [])
	for item in choices:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cid := str(item.get("id", ""))
		var oid := str(obj.get("id", ""))
		var pick := _plain_button(str(item.get("label", "")), 56)
		pick.add_theme_font_size_override("font_size", 22)
		pick.pressed.connect(func() -> void: chosen.emit(oid, cid))
		box.add_child(pick)
	var back := _plain_button("↩ К объектам", 44)
	back.add_theme_font_override("font", body)
	back.add_theme_font_size_override("font_size", 22)
	back.add_theme_color_override("font_color", Palette.MUTED)
	back.pressed.connect(func() -> void:
		card_id = ""
		_fill_inspect()
		apply_light()
	)
	box.add_child(back)
	panel.add_child(box)
	return panel


func _night_art() -> Texture2D:
	if night_photo == null:
		return null
	return night_photo.texture


func _crop_tex(src: Texture2D, crop: Variant) -> Texture2D:
	if src == null or typeof(crop) != TYPE_ARRAY or (crop as Array).size() < 4:
		return src
	var region: Array = crop
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	var width := float(src.get_width())
	var height := float(src.get_height())
	atlas.region = Rect2(
		float(region[0]) * width,
		float(region[1]) * height,
		float(region[2]) * width,
		float(region[3]) * height
	)
	return atlas


func _build_mitya() -> void:
	mitya_layer = Control.new()
	mitya_layer.visible = false
	mitya_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	mitya_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Palette.DESK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mitya_layer.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	mitya_layer.add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	box.add_child(_label("Стук в дверь", 28, Palette.MARKER, display, HORIZONTAL_ALIGNMENT_CENTER))
	var frame := Panel.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(0, 280)
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", Chalk.panel(8))
	mitya_photo = TextureRect.new()
	mitya_photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	mitya_photo.offset_left = 8
	mitya_photo.offset_top = 8
	mitya_photo.offset_right = -8
	mitya_photo.offset_bottom = -8
	mitya_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mitya_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mitya_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mitya_photo)
	box.add_child(frame)
	mitya_text = _label("", 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	mitya_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(mitya_text)
	mitya_choices = VBoxContainer.new()
	mitya_choices.add_theme_constant_override("separation", 8)
	for pair in [["open", "Открыть"], ["shut", "Не открывать"], ["peek", "В глазок"]]:
		var which := str(pair[0])
		var button := _plain_button(str(pair[1]), 64)
		button.add_theme_font_size_override("font_size", 26)
		button.pressed.connect(func() -> void: mitya_picked.emit(which))
		mitya_choices.add_child(button)
	box.add_child(mitya_choices)
	mitya_back = _plain_button("↩ К двери", 56)
	mitya_back.add_theme_font_override("font", body)
	mitya_back.add_theme_font_size_override("font_size", 24)
	mitya_back.visible = false
	mitya_back.pressed.connect(func() -> void: mitya_picked.emit("back"))
	box.add_child(mitya_back)
	add_child(mitya_layer)


func _sync_mitya() -> void:
	if mitya_layer == null:
		return
	mitya_layer.visible = World.mitya_open
	if not World.mitya_open:
		return
	var peek := World.mitya_peephole
	mitya_photo.texture = _load_tex(World.mitya_image())
	mitya_text.text = World.mitya_line()
	mitya_choices.visible = not peek
	mitya_back.visible = peek


func _fill_icon_detail() -> void:
	if inspect_block == null:
		return
	for child in inspect_block.get_children():
		child.queue_free()
	if exit_to != "":
		var label := exit_to
		for item in World.exits():
			if str(item.get("to", "")) == exit_to:
				label = str(item.get("label", exit_to))
				break
		inspect_block.add_child(_inspect_head("Переход"))
		var go := _plain_button("Перейти: %s" % label, 64)
		go.add_theme_font_size_override("font_size", 26)
		var dest := exit_to
		go.pressed.connect(func() -> void: moved.emit(dest))
		inspect_block.add_child(go)
		return
	if card_id != "":
		var picked: Dictionary = {}
		for obj in World.inspect_objects():
			if str(obj.get("id", "")) == card_id:
				picked = obj
				break
		if picked.is_empty():
			card_id = ""
		else:
			inspect_block.add_child(_inspect_head(str(picked.get("label", ""))))
			var title := _label(str(picked.get("title", "")), 26, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			inspect_block.add_child(title)
			var body_label := _label(str(picked.get("text", "")), 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
			body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			inspect_block.add_child(body_label)
			var oid := card_id
			for item in picked.get("choices", []):
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var cid := str(item.get("id", ""))
				var pick := _plain_button(str(item.get("label", "")), 56)
				pick.add_theme_font_size_override("font_size", 24)
				pick.pressed.connect(func() -> void: chosen.emit(oid, cid))
				inspect_block.add_child(pick)
			return
	var here: Dictionary = World.room()
	inspect_block.add_child(_inspect_head(str(here.get("name", "Комната"))))
	var desc := _label(str(here.get("desc", "")), 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspect_block.add_child(desc)
	var hint := _label("Нажмите на значок в комнате", 20, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspect_block.add_child(hint)
	if World.show_result and World.last_result != "":
		var note := _label(World.last_result, 22, Palette.INK, body, HORIZONTAL_ALIGNMENT_LEFT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inspect_block.add_child(note)


func _sync_spots() -> void:
	if spot_layer == null:
		return
	spot_layer.visible = icon_mode
	for child in spot_layer.get_children():
		child.queue_free()
	if not icon_mode:
		return
	for obj in World.inspect_objects():
		var id := str(obj.get("id", ""))
		var spot := World.object_spot(id)
		if spot.is_empty():
			continue
		var marked := bool(obj.get("hot", false)) and not bool(obj.get("seen", false)) and not bool(obj.get("done", false))
		spot_layer.add_child(_spot_button(id, str(spot.get("icon", "eye")), marked, bool(obj.get("done", false)), false, id == card_id))
	for item in World.exits():
		var to_id := str(item.get("to", ""))
		var spot := World.exit_spot(to_id)
		if spot.is_empty():
			spot = {"x": 0.08, "y": 0.50}
		spot_layer.add_child(_spot_button(to_id, "door", false, not bool(item.get("enabled", false)), true, to_id == exit_to))
	_place_spots()


func _spot_button(id: String, kind: String, hot: bool, dim: bool, is_exit: bool, selected: bool) -> Control:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	button.flat = true
	button.custom_minimum_size = Vector2(48, 48)
	button.size = Vector2(48, 48)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	var icon := SpotIcon.new()
	icon.kind = kind
	icon.hot = hot and not is_exit
	icon.dim = dim
	icon.selected = selected
	icon.glyph = 28.0
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(icon)
	var spot := World.exit_spot(id) if is_exit else World.object_spot(id)
	if spot.is_empty():
		spot = {"x": 0.08, "y": 0.50}
	button.set_meta("nx", clampf(float(spot.get("x", 0.5)), 0.06, 0.94))
	button.set_meta("ny", clampf(float(spot.get("y", 0.5)), 0.08, 0.92))
	if is_exit:
		button.pressed.connect(func() -> void:
			exit_to = id
			card_id = ""
			_fill_icon_detail()
			_sync_spots()
		)
	else:
		button.pressed.connect(func() -> void:
			card_id = id
			exit_to = ""
			World.mark_seen(id)
			_fill_icon_detail()
			_sync_spots()
		)
	return button


func _place_spots() -> void:
	if spot_layer == null or art_host == null or not icon_mode:
		return
	var img := art_host.size
	if img.x < 32.0 or img.y < 32.0:
		return
	for child in spot_layer.get_children():
		if not (child is Control):
			continue
		var button := child as Control
		var nx := float(button.get_meta("nx", 0.5))
		var ny := float(button.get_meta("ny", 0.5))
		button.position = Vector2(nx * img.x - 24.0, ny * img.y - 24.0)
		button.size = Vector2(48, 48)


func _label(text: String, size: int, color: Color, font: Font, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return label
