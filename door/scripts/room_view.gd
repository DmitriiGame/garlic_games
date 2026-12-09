extends Control
## Экран комнаты: шапка с часами, выходы 2×2 и «Осмотреться».

signal moved(to: String)
signal looked
signal closed_look
signal acted(action_id: String)
signal help_pressed

const Palette := preload("res://scripts/door_theme.gd")
const Chalk := preload("res://scripts/chalk_style.gd")
const Icon := preload("res://scripts/chalk_icon.gd")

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
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	exits_block = _exits_block()
	look_block = _look_block()
	box.add_child(exits_block)
	box.add_child(look_block)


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
	var result := World.last_result if World.show_result else ""
	result_label.text = result
	result_label.visible = result != ""
	_show_art(here)
	_fill_exits()
	_fill_actions()
	var open := World.looking
	exits_block.visible = not open
	look_block.visible = open
	if open:
		look_caption.text = "Осмотреться · %s" % str(here.get("name", ""))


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
	var h := w * 720.0 / 1280.0
	if absf(art_host.custom_minimum_size.y - h) < 1.0:
		return
	art_host.custom_minimum_size = Vector2(0, h)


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
	var look := _wide_button("Осмотреться", "eye")
	look.pressed.connect(func() -> void: looked.emit())
	box.add_child(look)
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
	for item in World.exits():
		var to_id := str(item.get("to", ""))
		var enabled := bool(item.get("enabled", false))
		var lock := str(item.get("lock", ""))
		var button := _plain_button("", 84)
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
		var caption := _label(str(item.get("label", "")), 30, Palette.INK if enabled else Palette.MUTED, display, HORIZONTAL_ALIGNMENT_CENTER)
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
	if has_day:
		day_photo.modulate = Color(1, 1, 1, amount)
		night_photo.modulate = Color.WHITE
	else:
		var lift := float(light.get("lift", 1.0))
		night_photo.modulate = Color(lift, lift, lift, 1.0)
	var tint: Color = light.get("tint", Color(0, 0, 0, 0))
	light_tint.color = tint
	light_tint.visible = tint.a > 0.004


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	var texture := load(path)
	return texture as Texture2D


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
