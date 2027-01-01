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
var pan_layer: Control
var pan_night: TextureRect
var pan_day: TextureRect
var pan_tint: ColorRect
var spot_layer: Control
var edge_layer: Control
var pan_block: Control
var pan_track: ColorRect
var pan_thumb: ColorRect
var pan_hint: Label
var legend_block: Control
var popup_layer: Control
var popup_panel: PanelContainer
var popup_title: Label
var popup_text: Label
var popup_choices: VBoxContainer
var card_id := ""
var pan_x := 0.0
var pan_max := 0.0
var pan_room := ""
var pan_drag := false
var pan_moved := false
var pan_last := Vector2.ZERO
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
	pan_block = _pan_block()
	box.add_child(pan_block)
	legend_block = _legend_block()
	box.add_child(legend_block)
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
	_build_popup()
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
	var result := World.last_result if World.show_result else ""
	result_label.text = result
	result_label.visible = result != ""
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
	if pan_room != str(here.get("id", "")):
		pan_room = str(here.get("id", ""))
		pan_x = -1.0
		card_id = ""
	spacer.visible = World.inspect_grid and not grid
	inspect_block.visible = grid
	if look_button != null:
		look_button.visible = false
	exits_block.visible = World.inspect_grid and not open
	look_block.visible = World.inspect_grid and open
	pan_block.visible = icon_mode
	legend_block.visible = icon_mode
	if open and World.inspect_grid:
		look_caption.text = "Осмотреться · %s" % str(here.get("name", ""))
	if grid:
		_fill_inspect()
	_sync_icon_mode()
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
	art_host.gui_input.connect(_on_art_input)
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
	pan_layer = Control.new()
	pan_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan_night = _scene_rect()
	pan_night.stretch_mode = TextureRect.STRETCH_SCALE
	pan_day = _scene_rect()
	pan_day.stretch_mode = TextureRect.STRETCH_SCALE
	pan_tint = ColorRect.new()
	pan_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	pan_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan_tint.color = Color(0, 0, 0, 0)
	spot_layer = Control.new()
	spot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	spot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan_layer.add_child(pan_night)
	pan_layer.add_child(pan_day)
	pan_layer.add_child(pan_tint)
	pan_layer.add_child(spot_layer)
	art_host.add_child(pan_layer)
	edge_layer = Control.new()
	edge_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_host.add_child(edge_layer)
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
	if icon_mode:
		art_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if art_host.custom_minimum_size.y < 420.0:
			art_host.custom_minimum_size = Vector2(0, 420)
		_layout_panorama()
		return
	art_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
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
		pan_night.texture = night_photo.texture
		pan_day.texture = null
		pan_day.visible = false
		pan_tint.visible = false
		return
	night_photo.material = null
	night_photo.texture = night
	day_photo.texture = day
	day_photo.visible = day != null
	light_tint.visible = true
	pan_night.texture = night
	pan_day.texture = day
	pan_day.visible = day != null
	pan_tint.visible = true
	apply_light()


func apply_light() -> void:
	if night_photo == null or night_photo.material != null:
		return
	var light: Dictionary = World.daylight()
	var amount := float(light.get("day", 0.0))
	var has_day := day_photo.texture != null
	day_photo.visible = has_day and not icon_mode
	pan_day.visible = has_day and icon_mode
	night_photo.visible = not icon_mode
	pan_night.visible = icon_mode
	light_tint.visible = not icon_mode
	pan_tint.visible = icon_mode
	if has_day:
		day_photo.modulate = Color(1, 1, 1, amount)
		pan_day.modulate = Color(1, 1, 1, amount)
		night_photo.modulate = Color.WHITE
		pan_night.modulate = Color.WHITE
	else:
		var lift := float(light.get("lift", 1.0))
		night_photo.modulate = Color(lift, lift, lift, 1.0)
		pan_night.modulate = Color(lift, lift, lift, 1.0)
	var tint: Color = light.get("tint", Color(0, 0, 0, 0))
	light_tint.color = tint
	pan_tint.color = tint
	light_tint.visible = (not icon_mode) and tint.a > 0.004
	pan_tint.visible = icon_mode and tint.a > 0.004
	if card_id != "":
		night_photo.modulate = Color(night_photo.modulate.r * 0.45, night_photo.modulate.g * 0.45, night_photo.modulate.b * 0.45, night_photo.modulate.a)
		pan_night.modulate = Color(pan_night.modulate.r * 0.45, pan_night.modulate.g * 0.45, pan_night.modulate.b * 0.45, pan_night.modulate.a)
		if has_day:
			day_photo.modulate = Color(0.45, 0.45, 0.45, day_photo.modulate.a)
			pan_day.modulate = Color(0.45, 0.45, 0.45, pan_day.modulate.a)
		light_tint.color = Color(0, 0, 0, maxf(light_tint.color.a, 0.35))
		pan_tint.color = Color(0, 0, 0, maxf(pan_tint.color.a, 0.28))
		light_tint.visible = not icon_mode
		pan_tint.visible = icon_mode


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	var texture := load(path)
	return texture as Texture2D


func open_card(id: String) -> void:
	card_id = id
	if icon_mode:
		World.mark_seen(id)
		_sync_icon_mode()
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


func _pan_block() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var left := _plain_button("<", 36)
	left.custom_minimum_size = Vector2(44, 36)
	left.add_theme_font_size_override("font_size", 22)
	left.pressed.connect(func() -> void: _nudge_pan(-0.28))
	row.add_child(left)
	var track_host := Control.new()
	track_host.custom_minimum_size = Vector2(0, 18)
	track_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pan_track = ColorRect.new()
	pan_track.color = Color(0.33, 0.31, 0.29, 0.9)
	pan_track.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	pan_track.anchor_top = 0.5
	pan_track.anchor_bottom = 0.5
	pan_track.offset_top = -2
	pan_track.offset_bottom = 2
	pan_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_host.add_child(pan_track)
	pan_thumb = ColorRect.new()
	pan_thumb.color = Color("d3cfc5")
	pan_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_host.add_child(pan_thumb)
	row.add_child(track_host)
	var right := _plain_button(">", 36)
	right.custom_minimum_size = Vector2(44, 36)
	right.add_theme_font_size_override("font_size", 22)
	right.pressed.connect(func() -> void: _nudge_pan(0.28))
	row.add_child(right)
	box.add_child(row)
	pan_hint = _label("Смахните влево или вправо", 18, Palette.MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(pan_hint)
	return box


func _legend_block() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for pair in [["eye", "Осмотреть"], ["hand", "Взять / потрогать"], ["door", "Перейти"]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := SpotIcon.new()
		icon.kind = str(pair[0])
		icon.glyph = 22.0
		icon.opacity = 0.8
		icon.custom_minimum_size = Vector2(28, 28)
		cell.add_child(icon)
		cell.add_child(_label(str(pair[1]), 18, Color("c0beb7"), body, HORIZONTAL_ALIGNMENT_LEFT))
		row.add_child(cell)
	return row


func _build_popup() -> void:
	popup_layer = Control.new()
	popup_layer.visible = false
	popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	popup_layer.gui_input.connect(_on_popup_dismiss)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.012, 0.28)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_layer.add_child(dim)
	popup_panel = PanelContainer.new()
	popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	popup_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	popup_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	popup_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.067, 0.059, 0.96)
	style.border_color = Color("854237")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	popup_panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	popup_title = _label("", 22, Palette.INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	popup_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(popup_title)
	var close := _plain_button("×", 36)
	close.custom_minimum_size = Vector2(36, 36)
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(_close_popup)
	head.add_child(close)
	box.add_child(head)
	popup_text = _label("", 20, Color("dcd3c4"), body, HORIZONTAL_ALIGNMENT_LEFT)
	popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(popup_text)
	popup_choices = VBoxContainer.new()
	popup_choices.add_theme_constant_override("separation", 6)
	box.add_child(popup_choices)
	popup_panel.add_child(box)
	popup_layer.add_child(popup_panel)
	add_child(popup_layer)


func _sync_icon_mode() -> void:
	if pan_layer == null:
		return
	pan_layer.visible = icon_mode
	edge_layer.visible = icon_mode
	night_photo.visible = not icon_mode
	day_photo.visible = not icon_mode and day_photo.texture != null
	light_tint.visible = not icon_mode and light_tint.visible
	if not icon_mode:
		if popup_layer != null:
			popup_layer.visible = false
		return
	_fit_art()
	_fill_spots()
	_sync_popup()
	_sync_pan_bar()


func _layout_panorama() -> void:
	if pan_layer == null or art_host == null:
		return
	var host := art_host.size
	if host.x < 32.0 or host.y < 32.0:
		return
	var tex: Texture2D = pan_night.texture if pan_night.texture != null else night_photo.texture
	var aspect := 1280.0 / 720.0
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var img_h := host.y
	var img_w := img_h * aspect
	if img_w < host.x * 1.15:
		img_w = host.x * 1.85
		img_h = img_w / aspect
	pan_layer.size = Vector2(img_w, img_h)
	pan_max = maxf(0.0, img_w - host.x)
	if pan_x < 0.0:
		pan_x = pan_max * 0.38
	pan_x = clampf(pan_x, 0.0, pan_max)
	pan_layer.position = Vector2(-pan_x, (host.y - img_h) * 0.5)
	pan_night.set_anchors_preset(Control.PRESET_FULL_RECT)
	pan_day.set_anchors_preset(Control.PRESET_FULL_RECT)
	_place_spots()
	_place_edges()
	_sync_pan_bar()
	if card_id != "":
		_place_popup()


func _fill_spots() -> void:
	if spot_layer == null:
		return
	for child in spot_layer.get_children():
		child.queue_free()
	for obj in World.inspect_objects():
		var id := str(obj.get("id", ""))
		var spot := World.object_spot(id)
		if spot.is_empty():
			continue
		var marked := bool(obj.get("hot", false)) or not bool(obj.get("seen", false))
		spot_layer.add_child(_spot_button(id, str(spot.get("icon", "eye")), marked and not bool(obj.get("done", false)), bool(obj.get("done", false)), false, ""))
	for item in World.exits():
		var to_id := str(item.get("to", ""))
		var spot := World.exit_spot(to_id)
		if spot.is_empty():
			continue
		spot_layer.add_child(_spot_button(to_id, "door", false, not bool(item.get("enabled", false)), true, str(item.get("label", ""))))
	_place_spots()
	_place_edges()


func _spot_button(id: String, kind: String, hot: bool, dim: bool, is_exit: bool, label: String) -> Control:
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
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(icon)
	button.set_meta("nx", 0.5)
	button.set_meta("ny", 0.5)
	button.set_meta("exit", is_exit)
	button.set_meta("id", id)
	button.set_meta("label", label)
	var spot := World.exit_spot(id) if is_exit else World.object_spot(id)
	button.set_meta("nx", float(spot.get("x", 0.5)))
	button.set_meta("ny", float(spot.get("y", 0.5)))
	if is_exit:
		button.pressed.connect(func() -> void: moved.emit(id))
	else:
		button.pressed.connect(func() -> void:
			if pan_moved:
				return
			card_id = id
			World.mark_seen(id)
			_fill_spots()
			_sync_popup()
			apply_light()
		)
	return button


func _place_spots() -> void:
	if spot_layer == null or pan_layer == null:
		return
	var img := pan_layer.size
	for child in spot_layer.get_children():
		if not (child is Control):
			continue
		var button := child as Control
		var nx := float(button.get_meta("nx", 0.5))
		var ny := float(button.get_meta("ny", 0.5))
		button.position = Vector2(nx * img.x - 24.0, ny * img.y - 24.0)
		button.size = Vector2(48, 48)


func _place_edges() -> void:
	if edge_layer == null:
		return
	for child in edge_layer.get_children():
		child.queue_free()
	if not icon_mode or pan_layer == null or art_host == null:
		return
	var host := art_host.size
	for item in World.exits():
		var to_id := str(item.get("to", ""))
		var spot := World.exit_spot(to_id)
		if spot.is_empty():
			continue
		var nx := float(spot.get("x", 0.5))
		var screen_x := nx * pan_layer.size.x - pan_x
		if screen_x >= -12.0 and screen_x <= host.x + 12.0:
			continue
		var side := -1 if screen_x < 28.0 else 1
		edge_layer.add_child(_edge_tab(str(item.get("label", "")), to_id, side, bool(item.get("enabled", false))))


func _edge_tab(label: String, to_id: String, side: int, enabled: bool) -> Control:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(148, 48)
	button.size = Vector2(148, 48)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.055, 0.05, 0.86)
	style.border_color = Color(0.53, 0.51, 0.48, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("disabled", style)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var caption := "%s ◇ >" % label if side > 0 else "< ◇ %s" % label
	var text := _label(caption, 18, Palette.INK if enabled else Palette.MUTED, display, HORIZONTAL_ALIGNMENT_CENTER)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	button.add_child(row)
	var host_h := art_host.size.y
	button.position = Vector2(0 if side < 0 else art_host.size.x - 148.0, host_h * 0.42)
	if enabled:
		button.pressed.connect(func() -> void: moved.emit(to_id))
	return button


func _sync_popup() -> void:
	if popup_layer == null:
		return
	if not icon_mode or card_id == "":
		popup_layer.visible = false
		return
	var picked: Dictionary = {}
	for obj in World.inspect_objects():
		if str(obj.get("id", "")) == card_id:
			picked = obj
			break
	if picked.is_empty():
		card_id = ""
		popup_layer.visible = false
		return
	popup_title.text = str(picked.get("title", picked.get("label", "")))
	popup_text.text = str(picked.get("text", ""))
	for child in popup_choices.get_children():
		child.queue_free()
	var oid := card_id
	for item in picked.get("choices", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cid := str(item.get("id", ""))
		var pick := _plain_button(str(item.get("label", "")), 44)
		pick.add_theme_font_size_override("font_size", 20)
		pick.pressed.connect(func() -> void: chosen.emit(oid, cid))
		popup_choices.add_child(pick)
	popup_layer.visible = true
	_place_popup()
	call_deferred("_place_popup")


func _place_popup() -> void:
	if popup_panel == null or art_host == null:
		return
	var spot := World.object_spot(card_id)
	var nx := float(spot.get("x", 0.5))
	var ny := float(spot.get("y", 0.5))
	var local := Vector2(nx * pan_layer.size.x - pan_x, ny * pan_layer.size.y + pan_layer.position.y)
	var origin := art_host.get_global_rect().position - get_global_rect().position
	var width := minf(420.0, size.x - 36.0)
	popup_title.custom_minimum_size = Vector2(width - 78.0, 0)
	popup_text.custom_minimum_size = Vector2(width - 36.0, 0)
	popup_panel.custom_minimum_size = Vector2(width, 0)
	popup_panel.size = Vector2(width, 0)
	popup_panel.reset_size()
	var height := clampf(popup_panel.get_combined_minimum_size().y, 96.0, 460.0)
	popup_panel.size = Vector2(width, height)
	var x := clampf(origin.x + local.x - width * 0.5, 16.0, size.x - width - 16.0)
	var y := origin.y + local.y - height - 28.0
	if y < origin.y + 8.0:
		y = origin.y + local.y + 28.0
	y = clampf(y, 16.0, size.y - height - 16.0)
	popup_panel.position = Vector2(x, y)


func _close_popup() -> void:
	card_id = ""
	if popup_layer != null:
		popup_layer.visible = false
	_fill_spots()
	apply_light()


func _on_popup_dismiss(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_popup()
	elif event is InputEventScreenTouch and event.pressed:
		_close_popup()


func _on_art_input(event: InputEvent) -> void:
	if not icon_mode:
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			pan_drag = true
			pan_moved = false
			pan_last = mouse.position
		else:
			pan_drag = false
	elif event is InputEventMouseMotion and pan_drag:
		var motion := event as InputEventMouseMotion
		_drag_pan(motion.position.x - pan_last.x)
		pan_last = motion.position
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			pan_drag = true
			pan_moved = false
			pan_last = touch.position
		else:
			pan_drag = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_drag_pan(drag.relative.x)
		pan_last = drag.position


func _drag_pan(delta: float) -> void:
	if absf(delta) < 0.4:
		return
	pan_moved = pan_moved or absf(delta) > 6.0
	pan_x = clampf(pan_x - delta, 0.0, pan_max)
	_layout_panorama()


func _nudge_pan(part: float) -> void:
	if pan_max <= 0.0:
		return
	pan_x = clampf(pan_x + pan_max * part, 0.0, pan_max)
	_layout_panorama()


func _sync_pan_bar() -> void:
	if pan_thumb == null or pan_track == null:
		return
	var track_w := pan_track.size.x
	if track_w < 8.0:
		track_w = 280.0
	var view := 1.0
	if pan_layer != null and pan_layer.size.x > 1.0 and art_host != null:
		view = clampf(art_host.size.x / pan_layer.size.x, 0.18, 1.0)
	var thumb_w := maxf(36.0, track_w * view)
	var travel := maxf(0.0, track_w - thumb_w)
	var t := 0.0 if pan_max <= 0.0 else pan_x / pan_max
	pan_thumb.position = Vector2(pan_track.position.x + travel * t, pan_track.position.y - 1.0)
	pan_thumb.size = Vector2(thumb_w, 6.0)
	if pan_hint != null:
		pan_hint.visible = pan_max > 8.0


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
