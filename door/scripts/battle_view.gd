extends Control
## Экран боя: карточка истории, полоски, заклинания и поле 6×5.
## Жест ловится целиком (нажатие и отпускание), а не кнопкой фишки:
## на вебе свайп отпускается уже на другой клетке, и TextureButton.pressed не приходит.

const Palette := preload("res://scripts/door_theme.gd")
## Соседи не повторяются. Порядок фиксированный, чтобы сегменты не прыгали между кадрами.
const ENERGY_ORDER: Array[int] = [0, 3, 5, 1, 4, 2, 0, 3, 5, 1]
const ENERGY_FILLED: Array[Texture2D] = [
	preload("res://art/ui/energy/filled/seg_00.png"),
	preload("res://art/ui/energy/filled/seg_01.png"),
	preload("res://art/ui/energy/filled/seg_02.png"),
	preload("res://art/ui/energy/filled/seg_03.png"),
	preload("res://art/ui/energy/filled/seg_04.png"),
	preload("res://art/ui/energy/filled/seg_05.png"),
]
const ENERGY_EMPTY: Array[Texture2D] = [
	preload("res://art/ui/energy/empty/seg_00.png"),
	preload("res://art/ui/energy/empty/seg_01.png"),
	preload("res://art/ui/energy/empty/seg_02.png"),
	preload("res://art/ui/energy/empty/seg_03.png"),
	preload("res://art/ui/energy/empty/seg_04.png"),
	preload("res://art/ui/energy/empty/seg_05.png"),
]
const STRIKE_READY_FRAME := preload("res://art/ui/energy/strike_ready.png")
const BOTTLE := Color("3b7f2c")
const HP_FILL := preload("res://art/ui/hp/fill.png")
const HP_EMPTY := preload("res://art/ui/hp/empty_tile.png")
const HP_FRAME := preload("res://art/ui/hp/frame_9slice.png")
const HP_EDGE_MASK := preload("res://art/ui/hp/edge_chip_mask.png")
const HP_FILL_SHADER := preload("res://shaders/hp_fill.gdshader")

signal finished(won: bool)
signal help_requested

var header: Label
var food_label: Label
var ammo_label: Label
var weapon_label: Label
var hint_label: Label
var tile_tip: Label
var hold_since := 0
var hold_cell := Vector2i(-1, -1)
var hold_shown := false
var story: Label
var mob_card: Control
var animating := false
var enemy_beat := false
var skip_enemy := false
var pose_lock := false
var vignette: ColorRect
var motion_button: Button
var photo: TextureRect
var card_scene: TextureRect
var scene_bg: TextureRect
var card_name: Label
var ink_mat: ShaderMaterial
var hero_label: Label
var shield_label: Label
var enemy_name: Label
var enemy_hp_mat: ShaderMaterial
var enemy_hp_fill: ColorRect
var intent: Label
var energy_segs: Array = []
var slot_buttons: Array = []
var slot_inners: Array = []
var slot_plates: Array = []
var slot_badges: Array = []
var slot_icons: Array = []
var slot_names: Array = []
var slot_effects: Array = []
var effect_label: Label
var effect_row: HBoxContainer
var spell_titles: Dictionary = {}
var spell_costs: Dictionary = {}
var strike_icon: TextureRect
var strike_cost_label: Label
var strike_badge: Label
var strike_plate: StyleBoxFlat
var strike_frame: NinePatchRect
var brief_layer: Control
var brief_title: Label
var brief_sub: Label
var brief_rows: VBoxContainer
var brief_rewards: VBoxContainer
var brief_button: Button
var brief_open := false
var slot_hold := -1
var slot_hold_at := 0
var slot_tipped := false
var energy_label: Label
var footer: Label
var grid: GridContainer
var cell_panels: Array = []
var cell_icons: Array = []
var spell_buttons: Dictionary = {}
var leave: Button
var selected: Vector2i = Vector2i(-1, -1)
var pressing := false
var drag_from := Vector2i(-1, -1)
var last_gesture_ms := 0
var gesture_pointer := -2
var gesture_from := Vector2i(-1, -1)
var gesture_origin := Vector2.ZERO
var gesture_fired := false
var cell_span := 72.0
var last_touch_ms := 0
var last_kind := ""
var display: Font
var body: Font


func setup(display_font: Font, body_font: Font) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	display = display_font
	body = body_font
	scene_bg = TextureRect.new()
	scene_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	scene_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/scene_blur.gdshader")
	blur.set_shader_parameter("darkness", 0.22)
	blur.set_shader_parameter("blur_px", 2.4)
	scene_bg.material = blur
	add_child(scene_bg)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(box)

	box.add_child(_top_bar())
	mob_card = _story_card()
	box.add_child(mob_card)
	box.add_child(_text_box())
	box.add_child(_spell_row())
	box.add_child(_enemy_row())
	box.add_child(_board_tray())
	box.add_child(_reward_bar())
	leave = Button.new()
	leave.text = Game.L("next")
	leave.visible = false
	leave.custom_minimum_size = Vector2(0, 72)
	leave.add_theme_font_override("font", display)
	leave.add_theme_font_size_override("font_size", 32)
	_paint_button(leave, Palette.PANEL, Palette.INK)
	leave.pressed.connect(_leave)
	box.add_child(leave)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.color = Color(0, 0, 0, 0)
	add_child(vignette)
	_build_brief()


func _story_card() -> Control:
	var card := Panel.new()
	card.custom_minimum_size = Vector2(0, 360)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(8))
	card.clip_contents = true
	var inner := VBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.offset_left = 10
	inner.offset_top = 8
	inner.offset_right = -8
	inner.offset_bottom = -8
	inner.add_theme_constant_override("separation", 6)
	card.add_child(inner)
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 248)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.clip_contents = true
	inner.add_child(art)
	photo = TextureRect.new()
	photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ink_mat = ShaderMaterial.new()
	ink_mat.shader = preload("res://shaders/ink_photo.gdshader")
	ink_mat.set_shader_parameter("ink", Palette.INK)
	ink_mat.set_shader_parameter("marker", Palette.MARKER)
	card_scene = TextureRect.new()
	card_scene.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_scene.offset_left = 6
	card_scene.offset_top = 6
	card_scene.offset_right = -6
	card_scene.offset_bottom = -6
	card_scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	card_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_blur := ShaderMaterial.new()
	card_blur.shader = preload("res://shaders/scene_blur.gdshader")
	card_blur.set_shader_parameter("darkness", 0.34)
	card_blur.set_shader_parameter("blur_px", 1.6)
	card_scene.material = card_blur
	art.add_child(card_scene)
	photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	photo.offset_left = 36
	photo.offset_top = 8
	photo.offset_right = -36
	photo.offset_bottom = -46
	art.add_child(photo)
	var name_strip := Panel.new()
	name_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_strip.anchor_left = 0.0
	name_strip.anchor_right = 1.0
	name_strip.anchor_top = 1.0
	name_strip.anchor_bottom = 1.0
	name_strip.offset_left = 0
	name_strip.offset_top = -40
	name_strip.offset_right = -6
	name_strip.offset_bottom = -4
	var name_style := StyleBoxFlat.new()
	name_style.bg_color = Color(0.04, 0.03, 0.03, 0.82)
	name_style.content_margin_left = 8
	name_style.content_margin_right = 8
	name_strip.add_theme_stylebox_override("panel", name_style)
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_row.offset_left = 10
	name_row.offset_right = -10
	name_row.add_theme_constant_override("separation", 10)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_name = _single_line("", 22)
	card_name.size_flags_horizontal = Control.SIZE_SHRINK_END
	name_row.add_child(card_name)
	var life := _hp_bar()
	enemy_hp_mat = life.get_meta("hp_mat")
	enemy_hp_fill = life.get_meta("hp_fill")
	life.custom_minimum_size = Vector2(160, 28)
	name_row.add_child(life)
	enemy_name = _single_line("0/0", 22)
	enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_row.add_child(enemy_name)
	name_strip.add_child(name_row)
	art.add_child(name_strip)
	return card


func _top_bar() -> Control:
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color("0a0908")
	dark.content_margin_left = 8
	dark.content_margin_right = 8
	dark.content_margin_top = 4
	dark.content_margin_bottom = 4
	strip.add_theme_stylebox_override("panel", dark)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	header = _single_line("", 20)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.clip_text = true
	row.add_child(header)
	row.add_child(_icon("res://art/ui/stat_health.png"))
	hero_label = _single_line("40", 22)
	row.add_child(hero_label)
	row.add_child(_icon("res://art/ui/stat_food.png"))
	food_label = _single_line("0", 22)
	row.add_child(food_label)
	row.add_child(_icon("res://art/ui/stat_ammo.png"))
	ammo_label = _single_line("0", 22)
	row.add_child(ammo_label)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 0)
	stack.add_child(row)
	motion_button = Button.new()
	motion_button.text = "тихо" if Game.reduce_motion else "живо"
	motion_button.custom_minimum_size = Vector2(64, 36)
	motion_button.add_theme_font_size_override("font_size", 14)
	motion_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	motion_button.focus_mode = Control.FOCUS_NONE
	motion_button.pressed.connect(_toggle_motion)
	row.add_child(motion_button)
	var help := Button.new()
	help.text = "?"
	help.custom_minimum_size = Vector2(44, 36)
	help.focus_mode = Control.FOCUS_NONE
	help.pressed.connect(func() -> void: help_requested.emit())
	row.add_child(help)
	weapon_label = _single_line("", 16)
	weapon_label.add_theme_color_override("font_color", Palette.MUTED)
	stack.add_child(weapon_label)
	hint_label = _single_line("", 16)
	hint_label.add_theme_color_override("font_color", Palette.INK)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(hint_label)
	strip.add_child(stack)
	return strip


func _text_box() -> Control:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(0, 78)
	story = _line("", 22, body)
	story.max_lines_visible = 2
	story.set_anchors_preset(Control.PRESET_FULL_RECT)
	story.offset_left = 12
	story.offset_top = 8
	story.offset_right = -12
	story.offset_bottom = -8
	panel.add_child(story)
	return panel


func _reward_bar() -> Control:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(0, 64)
	panel.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(10))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_top = 8
	row.offset_right = -10
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_icon("res://art/ui/door.png"))
	footer = _line("", 20, display)
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(footer)
	panel.add_child(row)
	return panel


func _icon(path: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		icon.texture = load(path)
	return icon


func _hero_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	hero_label = _line("вы", 22, display)
	hero_label.custom_minimum_size = Vector2(64, 0)
	row.add_child(hero_label)
	row.add_child(_hp_bar())
	shield_label = _line("щит 0", 20, body)
	shield_label.custom_minimum_size = Vector2(90, 0)
	row.add_child(shield_label)
	return row


func _enemy_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	intent = _line("", 18, body)
	col.add_child(intent)
	row.add_child(col)
	return row


func _slot_row() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var button := Button.new()
		button.custom_minimum_size = Vector2(96, 86)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.clip_contents = false
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var plate := _weapon_plate()
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, plate)
		slot_plates.append(plate)
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 6
		inner.offset_right = -6
		inner.offset_top = 4
		inner.offset_bottom = -4
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		button.add_child(inner)
		slot_inners.append(inner)
		var badge := _line("", 13, display)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		badge.custom_minimum_size = Vector2(0, 16)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(badge)
		slot_badges.append(badge)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon)
		slot_icons.append(icon)
		var name := _line("", 13, display)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.clip_text = true
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.custom_minimum_size = Vector2(0, 16)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(name)
		slot_names.append(name)
		var effect := _line("", 11, body)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effect.autowrap_mode = TextServer.AUTOWRAP_OFF
		effect.clip_text = true
		effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(effect)
		slot_effects.append(effect)
		var index := i
		button.pressed.connect(func() -> void: _on_slot(index))
		button.gui_input.connect(func(event: InputEvent) -> void: _slot_hold(event, index))
		row.add_child(button)
		slot_buttons.append(button)
	return row


func _slot_hold(event: InputEvent, index: int) -> void:
	var pressed := false
	var down := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
		down = event.pressed
	elif event is InputEventScreenTouch:
		pressed = true
		down = event.pressed
	if not pressed:
		return
	if down:
		slot_hold = index
		slot_hold_at = Time.get_ticks_msec()
		slot_tipped = false
	elif slot_hold == index and Time.get_ticks_msec() - slot_hold_at > 420:
		slot_tipped = true
		_show_gear_tip(index)


func _on_slot(index: int) -> void:
	if slot_tipped:
		slot_tipped = false
		return
	var carried := Game.slot_ids()
	if Game.battle == null or index >= carried.size():
		return
	var id := str(carried[index])
	if Game.battle.use_gear(id):
		Sfx.play("ui/tap", -8.0)
		refresh()


func _show_gear_tip(index: int) -> void:
	var carried := Game.slot_ids()
	if index < 0 or index >= carried.size() or hint_label == null:
		return
	hint_label.text = Game.gear_text(str(carried[index]), "blurb")


func _weapon_plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("241816")
	plate.border_color = Color("5d8f45")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(12)
	plate.content_margin_left = 6
	plate.content_margin_right = 6
	plate.content_margin_top = 4
	plate.content_margin_bottom = 4
	return plate


func _paint_slot_plate(plate: StyleBoxFlat, active: bool, ready: bool) -> void:
	plate.set_corner_radius_all(12)
	if not active:
		plate.bg_color = Color("171513")
		plate.border_color = Color("171513")
		plate.set_border_width_all(0)
		return
	plate.set_border_width_all(2)
	plate.border_color = BOTTLE if ready else Color("4a403c")
	plate.bg_color = Color("2a2214") if ready else Color("1a1614")


func _refresh_slots() -> void:
	var fight = Game.battle
	var carried := Game.slot_ids()
	for i in slot_buttons.size():
		var button: Button = slot_buttons[i]
		var plate: StyleBoxFlat = slot_plates[i]
		var badge: Label = slot_badges[i]
		var icon: TextureRect = slot_icons[i]
		var name: Label = slot_names[i]
		var effect: Label = slot_effects[i]
		button.text = ""
		button.modulate = Color.WHITE
		button.disabled = true
		icon.texture = null
		badge.text = ""
		badge.add_theme_color_override("font_color", Palette.MUTED)
		effect.text = ""
		if i >= carried.size():
			name.text = Game.L("empty")
			_paint_slot_plate(plate, false, false)
			button.queue_redraw()
			continue
		var id := str(carried[i])
		var item := Game.gear_by_id(id)
		name.text = Game.gear_text(id, "name")
		effect.text = Game.gear_slot_line(id)
		var icon_path := str(item.get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			icon.texture = load(icon_path)
		var kind := str(item.get("kind", "passive"))
		if kind != "active" or fight == null:
			badge.text = Game.L("passive")
			badge.add_theme_color_override("font_color", Palette.MUTED)
			_paint_slot_plate(plate, false, false)
			button.queue_redraw()
			continue
		var cost := int(item.get("cost", 0))
		var spent := bool(fight.art_spent.get(id, false))
		var cd := int(fight.art_cd.get(id, 0))
		var ready := not spent and cd <= 0 and int(fight.energy) >= cost and not bool(fight.over)
		if bool(item.get("once", false)):
			badge.text = Game.L("once_badge")
		elif cost > 0:
			badge.text = str(cost)
		else:
			badge.text = Game.L("ready")
		badge.add_theme_color_override("font_color", Color("e2b84a"))
		if spent:
			effect.text = Game.L("spent")
		elif cd > 0:
			effect.text = "%d" % cd
		elif int(fight.energy) < cost:
			effect.text = Game.L("low_energy")
		button.disabled = not ready
		button.modulate = Color.WHITE if ready else Color(0.55, 0.52, 0.5)
		_paint_slot_plate(plate, true, ready)
		button.queue_redraw()
	if effect_row != null:
		for child in effect_row.get_children():
			child.queue_free()
		for id in Game.run_effects.keys():
			var status := PanelContainer.new()
			status.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var chip := StyleBoxFlat.new()
			chip.bg_color = Color("8d3a32") if str(id) == "poison" else Color("d7c4a3")
			chip.corner_radius_top_left = 8
			chip.corner_radius_top_right = 8
			chip.corner_radius_bottom_left = 8
			chip.corner_radius_bottom_right = 8
			chip.content_margin_left = 8
			chip.content_margin_right = 8
			chip.content_margin_top = 2
			chip.content_margin_bottom = 2
			status.add_theme_stylebox_override("panel", chip)
			var caption := _single_line("%s %d" % [Game.L(str(id)), int(Game.run_effects[id])], 16)
			caption.add_theme_color_override("font_color", Color("1a120f"))
			status.add_child(caption)
			effect_row.add_child(status)
	call_deferred("_fit_slots")


func _fit_slots() -> void:
	for i in slot_buttons.size():
		if i >= slot_inners.size():
			return
		var button: Button = slot_buttons[i]
		var inner: Control = slot_inners[i]
		var width := button.size.x
		var height := button.size.y
		if width < 8.0:
			width = 96.0
		if height < 8.0:
			height = 86.0
		inner.position = Vector2(6, 4)
		inner.size = Vector2(maxf(8.0, width - 12.0), maxf(8.0, height - 8.0))


func _spell_row() -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	var energy := HBoxContainer.new()
	energy.add_theme_constant_override("separation", 4)
	energy.add_child(_icon("res://art/ui/lightning.png"))
	for i in 10:
		var seg := TextureRect.new()
		seg.custom_minimum_size = Vector2(0, 22)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_vertical = Control.SIZE_EXPAND_FILL
		seg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seg.stretch_mode = TextureRect.STRETCH_SCALE
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var which: int = ENERGY_ORDER[i]
		seg.texture = ENERGY_EMPTY[which]
		seg.set_meta("tex_i", which)
		energy.add_child(seg)
		energy_segs.append(seg)
	energy_label = _single_line("0/10", 20)
	energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	energy.add_child(energy_label)
	energy.add_child(_strike_button())
	wrap.add_child(energy)
	wrap.add_child(_slot_row())
	effect_row = HBoxContainer.new()
	effect_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect_row.add_theme_constant_override("separation", 6)
	effect_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(effect_row)
	return wrap


func _build_brief() -> void:
	brief_layer = Control.new()
	brief_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	brief_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	brief_layer.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	brief_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_layer.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("171513")
	plate.border_color = Color("8f3b32")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(14)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	plate.content_margin_top = 14
	plate.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", plate)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	brief_title = _line("", 28, display)
	brief_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief_sub = _line("", 16, body)
	brief_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(brief_title)
	box.add_child(brief_sub)
	brief_rows = VBoxContainer.new()
	brief_rows.add_theme_constant_override("separation", 2)
	box.add_child(brief_rows)
	brief_rewards = VBoxContainer.new()
	brief_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	brief_rewards.add_theme_constant_override("separation", 2)
	box.add_child(brief_rewards)
	brief_button = Button.new()
	brief_button.custom_minimum_size = Vector2(0, 56)
	brief_button.add_theme_font_override("font", display)
	brief_button.add_theme_font_size_override("font_size", 26)
	_paint_button(brief_button, Color("6e2e28"), Palette.MARKER)
	brief_button.pressed.connect(func() -> void:
		if Game.battle == null:
			return
		finished.emit(Game.battle.victory)
	)
	box.add_child(brief_button)
	add_child(brief_layer)


func _open_brief(fight) -> void:
	if brief_layer == null:
		return
	brief_open = true
	var won: bool = fight.victory
	_play_outcome_sound(won)
	brief_title.text = Game.L("brief_win") if won else Game.L("brief_loss")
	brief_title.add_theme_color_override("font_color", Color("7dce57") if won else Palette.MARKER)
	var name := str(fight.enemy.get("name", ""))
	brief_sub.text = "%s %s" % [name, Game.L("brief_down") if won else Game.L("brief_lost")]
	for child in brief_rows.get_children():
		child.queue_free()
	var rows := [
		[Game.L("brief_dealt"), str(int(fight.stat_dealt))],
		[Game.L("brief_taken"), str(int(fight.stat_taken))],
		[Game.L("brief_healed"), str(int(fight.stat_healed))],
		[Game.L("brief_blocked"), str(int(fight.stat_blocked))],
		[Game.L("brief_turns"), str(int(fight.stat_turns))],
		[Game.L("brief_combo"), "x%d" % int(fight.stat_combo)],
	]
	for pair in rows:
		var line := HBoxContainer.new()
		var left := _line(pair[0], 16, body)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var right := _line(pair[1], 16, display)
		right.custom_minimum_size = Vector2(48, 0)
		right.autowrap_mode = TextServer.AUTOWRAP_OFF
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(left)
		line.add_child(right)
		brief_rows.add_child(line)
	for child in brief_rewards.get_children():
		child.queue_free()
	brief_rewards.visible = won
	if won:
		for bit in Game.battle_reward_chips():
			var chip := _line(bit, 15, display)
			chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			chip.autowrap_mode = TextServer.AUTOWRAP_OFF
			chip.add_theme_color_override("font_color", Color("7dce57"))
			brief_rewards.add_child(chip)
	brief_button.text = Game.L("next") if won else Game.L("end_run")
	brief_layer.visible = true
	move_child(brief_layer, get_child_count() - 1)


func pose_win_brief() -> void:
	if Game.battle == null:
		return
	Game.battle.over = true
	Game.battle.victory = true
	Game.battle.stat_dealt = 24
	Game.battle.stat_taken = 8
	Game.battle.stat_healed = 4
	Game.battle.stat_blocked = 0
	Game.battle.stat_turns = 4
	Game.battle.stat_combo = 3
	_open_brief(Game.battle)


func _strike_button() -> Button:
	var button := Button.new()
	button.text = ""
	button.custom_minimum_size = Vector2(132, 92)
	button.clip_contents = true
	button.focus_mode = Control.FOCUS_NONE
	strike_plate = StyleBoxFlat.new()
	strike_plate.bg_color = Color("1a1614")
	strike_plate.border_color = Color("4a403c")
	strike_plate.set_border_width_all(2)
	strike_plate.set_corner_radius_all(12)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, strike_plate)
	strike_icon = TextureRect.new()
	strike_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	strike_icon.offset_left = 3
	strike_icon.offset_top = 3
	strike_icon.offset_right = -3
	strike_icon.offset_bottom = -3
	strike_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strike_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	strike_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	strike_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://art/tiles/baguette.png"):
		strike_icon.texture = load("res://art/tiles/baguette.png")
	button.add_child(strike_icon)
	var scrim := ColorRect.new()
	scrim.color = Color(0.04, 0.03, 0.03, 0.78)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.anchor_left = 0.0
	scrim.anchor_right = 1.0
	scrim.anchor_top = 1.0
	scrim.anchor_bottom = 1.0
	scrim.offset_left = 3
	scrim.offset_right = -3
	scrim.offset_top = -32
	scrim.offset_bottom = -3
	button.add_child(scrim)
	strike_frame = NinePatchRect.new()
	strike_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	strike_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike_frame.texture = STRIKE_READY_FRAME
	strike_frame.patch_margin_left = 24
	strike_frame.patch_margin_top = 24
	strike_frame.patch_margin_right = 24
	strike_frame.patch_margin_bottom = 24
	strike_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	strike_frame.visible = false
	button.add_child(strike_frame)
	var cost_pill := Panel.new()
	cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_pill.anchor_left = 0.0
	cost_pill.anchor_top = 0.0
	cost_pill.anchor_right = 0.0
	cost_pill.anchor_bottom = 0.0
	cost_pill.offset_left = 6
	cost_pill.offset_top = 6
	cost_pill.offset_right = 54
	cost_pill.offset_bottom = 30
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.05, 0.04, 0.03, 0.88)
	pill.set_corner_radius_all(8)
	cost_pill.add_theme_stylebox_override("panel", pill)
	button.add_child(cost_pill)
	var cost_row := HBoxContainer.new()
	cost_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	cost_row.offset_left = 4
	cost_row.offset_right = -4
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cost_row.add_theme_constant_override("separation", 2)
	var bolt := TextureRect.new()
	bolt.custom_minimum_size = Vector2(14, 14)
	bolt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bolt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://art/ui/lightning.png"):
		bolt.texture = load("res://art/ui/lightning.png")
	cost_row.add_child(bolt)
	strike_cost_label = _single_line("2", 16)
	strike_cost_label.add_theme_color_override("font_color", Color("e2b84a"))
	cost_row.add_child(strike_cost_label)
	cost_pill.add_child(cost_row)
	strike_badge = _single_line("", 12)
	strike_badge.visible = false
	strike_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike_badge.anchor_left = 1.0
	strike_badge.anchor_right = 1.0
	strike_badge.anchor_top = 0.0
	strike_badge.anchor_bottom = 0.0
	strike_badge.offset_left = -86
	strike_badge.offset_top = 6
	strike_badge.offset_right = -6
	strike_badge.offset_bottom = 24
	strike_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strike_badge.add_theme_color_override("font_color", Color("e2b84a"))
	_shadow_label(strike_badge)
	button.add_child(strike_badge)
	var dmg := _line(Game.L("strike_cost") % 6, 16, display)
	dmg.anchor_left = 0.0
	dmg.anchor_right = 1.0
	dmg.anchor_top = 1.0
	dmg.anchor_bottom = 1.0
	dmg.offset_left = 4
	dmg.offset_right = -4
	dmg.offset_top = -30
	dmg.offset_bottom = -2
	dmg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dmg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dmg.autowrap_mode = TextServer.AUTOWRAP_OFF
	dmg.clip_text = true
	dmg.add_theme_color_override("font_color", Color("f3ead7"))
	dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow_label(dmg)
	spell_costs["strike"] = dmg
	button.add_child(dmg)
	button.pressed.connect(func() -> void: _cast("strike"))
	spell_buttons["strike"] = button
	return button


func _board_tray() -> Control:
	var tray := Panel.new()
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.size_flags_stretch_ratio = 1.4
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(8))
	var inset := MarginContainer.new()
	inset.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 10)
	tray.add_child(inset)
	grid = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	inset.add_child(grid)
	for i in 30:
		var panel := Panel.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(0, 56)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _cell_style(false, false))
		var icon := TextureRect.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 8
		icon.offset_top = 8
		icon.offset_right = -8
		icon.offset_bottom = -8
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)
		grid.add_child(panel)
		cell_panels.append(panel)
		cell_icons.append(icon)
	return tray


func apply_locale() -> void:
	_sync_strike_button()
	if leave != null and (Game.battle == null or not Game.battle.over):
		leave.text = Game.L("next")


func _sync_strike_button() -> void:
	var fight = Game.battle
	var ready := false
	var cost_n := 2
	if fight != null:
		cost_n = int(fight._spell_cost("strike"))
		ready = int(fight.energy) >= cost_n and not bool(fight.over) and int(fight.jammed.get("strike", 0)) <= 0
	if strike_cost_label != null:
		strike_cost_label.text = str(cost_n)
	if spell_costs.has("strike"):
		var cost: Label = spell_costs["strike"]
		var amount := 6
		if fight != null:
			amount = int(fight.strike_preview())
		cost.text = Game.L("strike_cost") % amount
	if strike_plate != null:
		strike_plate.border_color = Color("4a403c")
		strike_plate.set_border_width_all(0 if ready else 2)
		strike_plate.bg_color = Color("2a2214") if ready else Color("1a1614")
	if strike_frame != null:
		strike_frame.visible = ready
	if strike_icon != null:
		strike_icon.modulate = Color.WHITE if ready else Color(0.46, 0.42, 0.4)
	if strike_badge != null:
		var rifle := fight != null and str(fight.weapon) == "rifle"
		strike_badge.visible = rifle
		strike_badge.text = Game.L("round_badge") if rifle else ""
	if strike_icon == null or fight == null:
		return
	var icon_path := "res://art/tiles/baguette.png"
	match str(fight.weapon):
		"rifle":
			icon_path = "res://art/gear/icon_rifle.png"
		"pan":
			icon_path = "res://art/gear/icon_pan.png"
		"crowbar":
			icon_path = "res://art/gear/icon_crowbar.png"
	strike_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if str(fight.weapon) == "rifle" else CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(icon_path):
		strike_icon.texture = load(icon_path)


func _paint_energy(energy: int) -> void:
	if energy_label != null:
		energy_label.text = "%d/10" % energy
	for i in energy_segs.size():
		var seg: TextureRect = energy_segs[i]
		var which := int(seg.get_meta("tex_i"))
		var next: Texture2D = ENERGY_FILLED[which] if i < energy else ENERGY_EMPTY[which]
		if seg.texture != next:
			seg.texture = next


func refresh() -> void:
	var fight = Game.battle
	if fight == null:
		return
	_apply_backdrop()
	header.text = Game.header_text()
	food_label.text = str(int(Game.stats.get("food", 0)))
	ammo_label.text = str(int(Game.stats.get("ammo", 0)))
	story.text = Game.battle_blurb()
	_show_enemy_card(fight)
	if photo != null and not pose_lock:
		photo.scale = Vector2.ONE
	var shield := int(fight.shield)
	hero_label.text = "%d+%d" % [int(fight.hp), shield] if shield > 0 else "%d" % int(fight.hp)
	var weapon_name := str(fight.weapon_title())
	var lure := int(fight.lure)
	weapon_label.text = weapon_name if lure <= 0 else Game.L("next_hit") % [weapon_name, lure]
	_show_hint()
	var enemy_max := maxi(1, int(fight.enemy.get("max_hp", 1)))
	var extra := ""
	if int(fight.minion_hp) > 0:
		extra = " +%d" % int(fight.minion_hp)
	enemy_name.text = "%d/%d%s" % [int(fight.enemy["hp"]), enemy_max, extra]
	_set_fill(float(int(fight.enemy["hp"])) / float(enemy_max))
	intent.text = str(fight.enemy.get("intent", ""))
	_paint_energy(int(fight.energy))
	footer.text = Game.battle_reward_text()
	_refresh_slots()
	if intent != null:
		intent.text = "%s · %s" % [str(fight.enemy.get("name", "")), str(fight.enemy.get("intent", ""))]
	leave.visible = false
	if fight.over and not brief_open:
		_open_brief(fight)
	elif not fight.over and brief_layer != null:
		brief_open = false
		brief_layer.visible = false
	_sync_strike_button()
	for spell_id in spell_buttons.keys():
		var button: Button = spell_buttons[spell_id]
		button.disabled = fight.over or fight.turn != "player" or fight.swapped or fight.energy < fight._spell_cost(spell_id) or int(fight.jammed.get(spell_id, 0)) > 0
	if not animating:
		_paint_icons(false)
	call_deferred("_publish_debug")


func _show_enemy_card(fight) -> void:
	var enemy_id := str(fight.enemy.get("id", ""))
	var subtype := str(fight.enemy.get("subtype", "a"))
	card_name.text = str(fight.enemy.get("name", ""))
	photo.material = _figure_mat()
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var custom := str(fight.enemy.get("portrait", ""))
	var sprite: Texture2D = load(custom) if custom != "" and ResourceLoader.exists(custom) else null
	if sprite == null:
		sprite = _portrait("%s_%s" % [enemy_id, subtype])
	if sprite == null:
		photo.material = ink_mat
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var fallback := str(Game.last_reveal.get("image", ""))
		photo.texture = load(fallback) if fallback != "" and ResourceLoader.exists(fallback) else null
	else:
		photo.texture = sprite


func _input(event: InputEvent) -> void:
	if enemy_beat and _pressed_now(event):
		skip_enemy = true
		get_viewport().set_input_as_handled()
		return
	if animating:
		get_viewport().set_input_as_handled()
		return
	if not is_visible_in_tree() or Game.battle == null or Game.battle.over:
		return
	if event is InputEventScreenTouch:
		_on_screen_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_on_screen_drag(event as InputEventScreenDrag)
		return
	if Time.get_ticks_msec() < last_touch_ms:
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_on_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and gesture_pointer == -1:
		_move((event as InputEventMouseMotion).position)


func _on_screen_touch(touch: InputEventScreenTouch) -> void:
	var pos := _viewport_point(touch.position)
	if touch.pressed:
		var cell := _cell_at(pos)
		if cell.x < 0:
			return
		if _begin(cell, pos, touch.index, "touch"):
			get_viewport().set_input_as_handled()
		return
	if touch.index != gesture_pointer:
		return
	_end(_viewport_point(touch.position))
	get_viewport().set_input_as_handled()


func _on_screen_drag(drag: InputEventScreenDrag) -> void:
	if drag.index != gesture_pointer:
		return
	_move(_viewport_point(drag.position))
	get_viewport().set_input_as_handled()


func _on_mouse_button(mouse: InputEventMouseButton) -> void:
	var pos := _viewport_point(mouse.position)
	if mouse.pressed:
		var cell := _cell_at(pos)
		if cell.x < 0:
			return
		if Time.get_ticks_msec() - last_gesture_ms < 90:
			get_viewport().set_input_as_handled()
			return
		if _begin(cell, pos, -1, "mouse"):
			pressing = true
			get_viewport().set_input_as_handled()
		return
	if gesture_pointer != -1:
		return
	pressing = false
	_end(pos)
	get_viewport().set_input_as_handled()


func _begin(cell: Vector2i, pos: Vector2, pointer: int, kind: String) -> bool:
	_update_cell_span()
	gesture_pointer = pointer
	gesture_from = cell
	gesture_origin = pos
	gesture_fired = false
	hold_since = Time.get_ticks_msec()
	hold_cell = cell
	hold_shown = false
	drag_from = cell
	last_kind = kind
	if pointer >= 0:
		last_touch_ms = Time.get_ticks_msec() + 500
	refresh()
	return true


func _move(pos: Vector2) -> void:
	if gesture_fired or gesture_from.x < 0:
		return
	var delta := pos - gesture_origin
	var limit := cell_span * 0.33
	if absf(delta.x) < limit and absf(delta.y) < limit:
		return
	var dest := gesture_from
	if absf(delta.x) >= absf(delta.y):
		dest.y += 1 if delta.x > 0.0 else -1
	else:
		dest.x += 1 if delta.y > 0.0 else -1
	if dest.x < 0 or dest.y < 0 or dest.x >= 5 or dest.y >= 6:
		return
	gesture_fired = true
	last_gesture_ms = Time.get_ticks_msec()
	_commit_swap(gesture_from, dest)


func _end(pos: Vector2) -> void:
	var from := gesture_from
	var fired := gesture_fired
	gesture_pointer = -2
	gesture_from = Vector2i(-1, -1)
	drag_from = Vector2i(-1, -1)
	gesture_fired = false
	if hold_shown:
		hold_shown = false
		refresh()
		return
	if fired or from.x < 0:
		refresh()
		return
	_release(from, _cell_at(pos))


func _update_cell_span() -> void:
	if cell_panels.is_empty():
		return
	var size := (cell_panels[0] as Control).get_global_rect().size
	var span := minf(size.x, size.y)
	if span >= 8.0:
		cell_span = span


func _release(origin: Vector2i, landed: Vector2i) -> void:
	if origin.x < 0:
		refresh()
		return
	if landed.x < 0 or landed == origin:
		if selected.x >= 0 and selected != origin and _adjacent(selected, origin):
			_commit_swap(selected, origin)
			return
		selected = Vector2i(-1, -1) if selected == origin else origin
		refresh()
		return
	if _adjacent(origin, landed):
		_commit_swap(origin, landed)
		return
	selected = landed
	var fight = Game.battle
	if fight:
		fight.log_line = Game.L("only_neighbors")
	refresh()


func _commit_swap(a: Vector2i, b: Vector2i) -> void:
	if animating:
		return
	Sfx.note_input()
	var fight = Game.battle
	if fight == null:
		return
	if fight.board.is_cursed(a.x, a.y) or fight.board.is_cursed(b.x, b.y):
		fight.log_line = Game.L("stuck_cell")
		selected = b
		refresh()
		return
	animating = true
	var before_hp := int(fight.hp)
	var before_enemy := int(fight.enemy.get("hp", 0))
	var before_shield := int(fight.shield)
	var ghosts := _capture_ghosts()
	await _slide_ghosts(ghosts, a, b)
	var moved: bool = fight.player_swap(a.x, a.y, b.x, b.y)
	if not moved:
		await _slide_ghosts(ghosts, a, b)
		_free_ghosts(ghosts)
		_show_icons()
		selected = b
		animating = false
		refresh()
		return
	await _play_steps(fight.board.anim_steps, ghosts)
	if fight.over and fight.victory:
		Sfx.play_var("battle/enemy_death", 3, -2.0)
	_paint_icons(true)
	_free_ghosts(ghosts)
	await _play_enemy_beat(fight)
	_show_fx_combo(0, _control_point(hero_label))
	selected = Vector2i(-1, -1)
	animating = false
	refresh()
	_react(before_hp, before_enemy, before_shield, fight)


func _capture_ghosts() -> Dictionary:
	var ghosts := {}
	for i in cell_panels.size():
		var cell := Vector2i(i / 6, i % 6)
		var ghost := _ghost(cell)
		if ghost != null:
			ghosts["%d,%d" % [cell.x, cell.y]] = ghost
	return ghosts


func _slide_ghosts(ghosts: Dictionary, a: Vector2i, b: Vector2i) -> void:
	var key_a := "%d,%d" % [a.x, a.y]
	var key_b := "%d,%d" % [b.x, b.y]
	if not ghosts.has(key_a) or not ghosts.has(key_b):
		return
	var ghost_a: TextureRect = ghosts[key_a]
	var ghost_b: TextureRect = ghosts[key_b]
	var pos_a := ghost_a.position
	var pos_b := ghost_b.position
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var duration := 0.08 if Game.reduce_motion else 0.18
	tween.tween_property(ghost_a, "position", pos_b, duration)
	tween.tween_property(ghost_b, "position", pos_a, duration)
	if not Game.reduce_motion:
		ghost_a.pivot_offset = ghost_a.size * 0.5
		ghost_b.pivot_offset = ghost_b.size * 0.5
		tween.tween_property(ghost_a, "scale", Vector2(1.08, 1.08), duration * 0.45)
		tween.tween_property(ghost_b, "scale", Vector2(1.08, 1.08), duration * 0.45)
	await tween.finished
	ghost_a.scale = Vector2.ONE
	ghost_b.scale = Vector2.ONE
	ghosts[key_a] = ghost_b
	ghosts[key_b] = ghost_a


func _free_ghosts(ghosts: Dictionary) -> void:
	for key in ghosts.keys():
		(ghosts[key] as Node).queue_free()


func _play_steps(steps: Array, ghosts: Dictionary) -> void:
	for step in steps:
		var op := str(step.get("op", ""))
		if op == "clear":
			var popping: Array = []
			var index := 0
			for pos in step.get("cells", []):
				var key := "%d,%d" % [int(pos[0]), int(pos[1])]
				if not ghosts.has(key):
					continue
				var ghost: TextureRect = ghosts[key]
				ghost.pivot_offset = ghost.size * 0.5
				popping.append(ghost)
				var kinds: Array = step.get("types", [])
				var kind := str(kinds[index]) if index < kinds.size() else "baguette"
				_burst(ghost.position + ghost.size * 0.5, kind)
				index += 1
			var combo := int(step.get("combo", 1))
			var origin := Vector2(160, 280)
			if not popping.is_empty():
				var first: TextureRect = popping[0]
				origin = first.position + first.size * 0.5
			_show_fx_combo(combo, origin)
			_play_tile_sounds(step.get("types", []))
			if combo >= 2 and not popping.is_empty():
				_combo_mark(combo, (popping[0] as TextureRect).position)
			if popping.size() >= 5 or combo >= 3:
				_shake(5.0 if popping.size() >= 5 else 3.0)
			var tween := create_tween()
			if popping.is_empty():
				tween.kill()
			else:
				tween.set_parallel(true)
				var pop_time := 0.05 if Game.reduce_motion else 0.08
				var fade_time := 0.06 if Game.reduce_motion else 0.11
				for ghost in popping:
					tween.tween_property(ghost, "scale", Vector2(1.28, 1.28), pop_time)
				tween.chain().set_parallel(true)
				for ghost in popping:
					tween.tween_property(ghost, "scale", Vector2(0.2, 0.2), fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					tween.tween_property(ghost, "modulate:a", 0.0, fade_time)
				await tween.finished
			for pos in step.get("cells", []):
				var key := "%d,%d" % [int(pos[0]), int(pos[1])]
				if ghosts.has(key):
					(ghosts[key] as Node).queue_free()
					ghosts.erase(key)
		elif op == "drop":
			var tween := create_tween()
			tween.set_parallel(true)
			tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var fall := 0.1 if Game.reduce_motion else 0.26
			var moved := {}
			var used := false
			for move in step.get("moves", []):
				var from_key := "%d,%d" % [int(move[0]), int(move[1])]
				var to_cell := Vector2i(int(move[2]), int(move[3]))
				if not ghosts.has(from_key):
					continue
				var ghost: TextureRect = ghosts[from_key]
				ghost.pivot_offset = ghost.size * 0.5
				tween.tween_property(ghost, "position", _icon_rect(to_cell).position, fall)
				moved["%d,%d" % [to_cell.x, to_cell.y]] = ghost
				ghosts.erase(from_key)
				used = true
			for spawn in step.get("spawns", []):
				var to_cell := Vector2i(int(spawn[0]), int(spawn[1]))
				var ghost := _ghost(to_cell, _tile_texture(str(spawn[2])))
				if ghost == null:
					continue
				var dest: Vector2 = ghost.position
				ghost.pivot_offset = ghost.size * 0.5
				ghost.scale = Vector2(0.82, 0.82)
				ghost.modulate.a = 0.0
				ghost.position = dest + Vector2(0, -_cell_local(to_cell).size.y * (0.4 if Game.reduce_motion else 1.35))
				tween.tween_property(ghost, "position", dest, fall)
				tween.tween_property(ghost, "scale", Vector2.ONE, fall)
				tween.tween_property(ghost, "modulate:a", 1.0, minf(0.12, fall))
				moved["%d,%d" % [to_cell.x, to_cell.y]] = ghost
				used = true
			for key in ghosts.keys():
				moved[key] = ghosts[key]
			if used:
				await tween.finished
			else:
				tween.kill()
			ghosts.clear()
			for key in moved.keys():
				ghosts[key] = moved[key]
		elif op == "shuffle":
			break
	# Иконки остаются скрытыми, пока commit_swap не положит под них уже новый стол.


func _ghost(cell: Vector2i, texture: Texture2D = null) -> TextureRect:
	var index := cell.x * 6 + cell.y
	if index < 0 or index >= cell_icons.size():
		return null
	var icon: TextureRect = cell_icons[index]
	var ghost := TextureRect.new()
	ghost.texture = texture if texture != null else icon.texture
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var placed := _icon_rect(cell)
	ghost.position = placed.position
	ghost.size = placed.size
	ghost.pivot_offset = ghost.size * 0.5
	add_child(ghost)
	if placed.size.x > 4.0:
		icon.modulate.a = 0.0
	return ghost


func _icon_rect(cell: Vector2i) -> Rect2:
	var rect := _cell_local(cell)
	var inset := 8.0
	return Rect2(rect.position + Vector2(inset, inset), Vector2(maxf(4.0, rect.size.x - inset * 2.0), maxf(4.0, rect.size.y - inset * 2.0)))


func _paint_icons(hidden: bool) -> void:
	var fight = Game.battle
	if fight == null:
		return
	var attack := Game.attack_tile()
	for i in cell_panels.size():
		var r := i / 6
		var c := i % 6
		var type := str(fight.board.cell(r, c))
		var icon: TextureRect = cell_icons[i]
		icon.texture = _tile_texture(type if type != "baguette" else attack)
		var cursed: bool = fight.board.is_cursed(r, c)
		var hot := selected == Vector2i(r, c) or drag_from == Vector2i(r, c)
		var tint := _tile_tint(type if type != "baguette" else attack)
		icon.modulate = Color(1, 0.45, 0.42) if cursed else tint
		if hidden:
			icon.modulate.a = 0.0
		(cell_panels[i] as Panel).add_theme_stylebox_override("panel", _cell_style(hot, cursed))


func _show_icons() -> void:
	for icon in cell_icons:
		(icon as CanvasItem).modulate.a = 1.0


func _cell_local(cell: Vector2i) -> Rect2:
	var index := cell.x * 6 + cell.y
	var panel := cell_panels[index] as Control
	var global_rect := panel.get_global_rect()
	var origin := global_rect.position - get_global_rect().position
	return Rect2(origin, global_rect.size)


func _pressed_now(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		return true
	if event is InputEventScreenTouch and event.pressed:
		return true
	return false


func _toggle_motion() -> void:
	Game.reduce_motion = not Game.reduce_motion
	Game._save_meta()
	if motion_button:
		motion_button.text = "тихо" if Game.reduce_motion else "живо"


func _burst(at: Vector2, kind: String) -> void:
	if Game.reduce_motion:
		return
	var color := Color(0.86, 0.72, 0.42)
	var bits := 4
	var wide := false
	match kind:
		"energy_drink":
			color = Color(0.55, 0.95, 0.32)
			wide = true
		"brains":
			color = Color(0.92, 0.34, 0.48)
		"bandage":
			color = Color(0.95, 0.93, 0.88)
		"pot_lid", "crowbar":
			color = Color(0.72, 0.74, 0.76)
		"rifle":
			color = Color(0.95, 0.82, 0.45)
			wide = true
		_:
			color = Color(0.86, 0.7, 0.4)
	for i in bits:
		var crumb := ColorRect.new()
		crumb.color = color
		crumb.size = Vector2(3, 9) if wide else Vector2(5, 3)
		crumb.position = at
		crumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(crumb)
		var angle := TAU * float(i) / float(bits)
		var dest := at + Vector2(cos(angle), sin(angle)) * (14.0 + float(i) * 2.0) + Vector2(0, 10)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(crumb, "position", dest, 0.26)
		tw.tween_property(crumb, "modulate:a", 0.0, 0.26)
		tw.finished.connect(crumb.queue_free)


func _combo_mark(combo: int, at: Vector2) -> void:
	var mark := _line("×%d" % combo, 22 + mini(combo, 3) * 6, display)
	var heat := clampf(0.35 + float(combo) * 0.12, 0.4, 1.0)
	mark.add_theme_color_override("font_color", Color(1.0, 0.92 - heat * 0.35, 0.45))
	mark.position = at + Vector2(8, -6 - float(combo) * 4.0)
	mark.pivot_offset = Vector2(12, 12)
	mark.scale = Vector2(0.7, 0.7)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mark, "position:y", mark.position.y - 22.0 - float(combo) * 6.0, 0.32)
	tw.tween_property(mark, "scale", Vector2(1.15, 1.15), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mark, "modulate:a", 0.0, 0.34)
	tw.finished.connect(mark.queue_free)


func _shake(amount: float) -> void:
	if Game.reduce_motion or amount <= 0.0:
		return
	var tw := create_tween()
	tw.tween_property(self, "position:x", amount, 0.03)
	tw.tween_property(self, "position:x", -amount * 0.6, 0.04)
	tw.tween_property(self, "position:x", 0.0, 0.04)


func _play_enemy_beat(fight) -> void:
	var hit: Dictionary = fight.hero_hit if fight != null else {}
	if not bool(hit.get("acted", false)):
		return
	enemy_beat = true
	skip_enemy = false
	var hurt := int(hit.get("hurt", 0))
	var absorbed := int(hit.get("absorbed", 0))
	var blocked := bool(hit.get("blocked", false))
	if not Game.reduce_motion and photo != null:
		photo.pivot_offset = photo.size * 0.5
		var lunge := create_tween()
		lunge.tween_property(photo, "scale", Vector2(1.16, 1.16), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lunge.tween_property(photo, "scale", Vector2.ONE, 0.16)
		if intent != null:
			intent.add_theme_color_override("font_color", Palette.MARKER)
		await _beat_wait(0.28)
		if is_instance_valid(lunge):
			lunge.kill()
		photo.scale = Vector2.ONE
	_show_fx_combo(0, _control_point(hero_label))
	var gained_shield := int(hit.get("enemy_shield", 0))
	if gained_shield > 0:
		_pop_chip(_enemy_point(), "res://art/tiles/pot_lid.png", "+%d" % gained_shield, Color(0.82, 0.86, 0.9))
		Sfx.play_var("battle/shield", 3, -5.0)
	if hurt > 0:
		_pulse_vignette(Color(0.72, 0.05, 0.04, 0.5))
		_shake(6.0)
		_float_up(_control_point(hero_label), "-%d" % hurt, Palette.MARKER, 34)
		Sfx.play_var("battle/enemy_hit", 3, -3.0)
	elif absorbed > 0 or blocked:
		_pulse_vignette(Color(0.45, 0.52, 0.58, 0.45))
		Sfx.play_var("battle/shield", 3, -6.0)
		if blocked:
			_float_up(_control_point(hero_label), Game.L("blocked"), Color(0.75, 0.8, 0.84), 28)
		else:
			_pop_chip(_control_point(hero_label), "res://art/tiles/pot_lid.png", "-%d" % absorbed, Color(0.82, 0.86, 0.9))
	if intent != null:
		intent.add_theme_color_override("font_color", Palette.INK)
	await _beat_wait(0.32 if not Game.reduce_motion else 0.16)
	if vignette != null and not pose_lock:
		vignette.color = Color(0, 0, 0, 0)
	enemy_beat = false
	skip_enemy = false


func _beat_wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skip_enemy:
		var slice := minf(0.05, left)
		await get_tree().create_timer(slice).timeout
		left -= slice


func _pulse_vignette(color: Color) -> void:
	if vignette == null:
		return
	vignette.color = Color(color.r, color.g, color.b, 0.0)
	if Game.reduce_motion:
		vignette.color = color
		return
	var tw := create_tween()
	tw.tween_property(vignette, "color", color, 0.08)
	tw.tween_property(vignette, "color", Color(color.r, color.g, color.b, 0.0), 0.22)


func pose_enemy_hit() -> void:
	pose_lock = true
	if photo != null:
		photo.pivot_offset = photo.size * 0.5
		photo.scale = Vector2(1.28, 1.28)
	if vignette != null:
		vignette.color = Color(0.72, 0.05, 0.04, 0.42)
	if intent != null:
		intent.add_theme_color_override("font_color", Palette.MARKER)
	var number := _line("-4", 36, display)
	number.add_theme_color_override("font_color", Color("ffb4a8"))
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.z_index = 20
	number.position = Vector2(150, 34)
	add_child(number)


func _react(before_hp: int, before_enemy: int, before_shield: int, fight) -> void:
	var dealt := before_enemy - int(fight.enemy.get("hp", before_enemy))
	var hurt := before_hp - int(fight.hp)
	var healed := int(fight.hp) - before_hp
	var shielded := int(fight.shield) - before_shield
	if dealt > 0 and mob_card != null:
		var base := mob_card.rotation
		var pop := create_tween()
		pop.tween_property(mob_card, "rotation", base + 0.04, 0.05)
		pop.tween_property(mob_card, "rotation", base, 0.08)
	if hurt > 0 and hero_label != null:
		var shake := create_tween()
		shake.tween_property(hero_label, "modulate", Color(1, 0.4, 0.35), 0.06)
		shake.tween_property(hero_label, "modulate", Color.WHITE, 0.12)
	if healed > 0 or shielded > 0:
		var target: Control = hero_label
		target.pivot_offset = target.size * 0.5
		var pop := create_tween()
		pop.tween_property(target, "scale", Vector2(1.25, 1.25), 0.08)
		pop.tween_property(target, "scale", Vector2.ONE, 0.12)


func _cast(spell_id: String) -> void:
	if Time.get_ticks_msec() - last_gesture_ms < 90:
		return
	last_gesture_ms = Time.get_ticks_msec()
	Sfx.note_input()
	if Game.battle != null and Game.battle.cast(spell_id):
		_show_fx_combo(0, _control_point(spell_buttons.get("strike", self)))
		if Game.battle.over and Game.battle.victory:
			Sfx.play_var("battle/enemy_death", 3, -2.0)
		selected = Vector2i(-1, -1)
		refresh()


func _leave() -> void:
	if Game.battle == null or not Game.battle.over:
		return
	Sfx.note_input()
	finished.emit(Game.battle.victory)


func _viewport_point(point: Vector2) -> Vector2:
	if _hits_board(point):
		return point
	var win := Vector2(DisplayServer.window_get_size())
	var view := get_viewport().get_visible_rect().size
	if win.x > 2.0 and view.x > 2.0 and (absf(win.x - view.x) > 2.0 or absf(win.y - view.y) > 2.0):
		var scaled := Vector2(point.x / win.x * view.x, point.y / win.y * view.y)
		if _hits_board(scaled):
			return scaled
	return point


func _hits_board(point: Vector2) -> bool:
	if grid != null and grid.get_global_rect().grow(12.0).has_point(point):
		return true
	return _cell_at(point).x >= 0


func _cell_at(point: Vector2) -> Vector2i:
	var nearest := Vector2i(-1, -1)
	var nearest_d := 1.0e12
	for i in cell_panels.size():
		var rect := (cell_panels[i] as Control).get_global_rect()
		if rect.has_point(point):
			return Vector2i(i / 6, i % 6)
		var dist := rect.get_center().distance_squared_to(point)
		if dist < nearest_d:
			nearest_d = dist
			nearest = Vector2i(i / 6, i % 6)
	if grid != null and grid.get_global_rect().grow(12.0).has_point(point):
		return nearest
	return Vector2i(-1, -1)


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


func _publish_debug() -> void:
	if not OS.is_debug_build() or not OS.has_feature("web"):
		return
	var view := get_viewport().get_visible_rect().size
	if view.x < 2.0:
		view = Vector2(720, 1280)
	var bits: PackedStringArray = []
	for panel in cell_panels:
		var center := (panel as Control).get_global_rect().get_center()
		bits.append("%.1f,%.1f" % [center.x / view.x, center.y / view.y])
	var fight = Game.battle
	var log := ""
	var hp := 0
	var over := false
	if fight:
		log = str(fight.log_line).replace("'", "").replace("\n", " ")
		hp = int(fight.hp)
		over = bool(fight.over)
	var js := "window.DOOR_CELLS='%s';window.DOOR_LOG='%s';window.DOOR_HP=%d;window.DOOR_OVER=%s;window.DOOR_KIND='%s';" % ["|".join(bits), log, hp, "true" if over else "false", last_kind]
	JavaScriptBridge.eval(js, true)


func _tile_texture(kind: String) -> Texture2D:
	if kind == "rifle":
		kind = "rifle_ammo"
	var path := "res://art/tiles/%s.png" % kind
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _apply_backdrop() -> void:
	var path := "res://art/bg/apartment.webp"
	if Game.chapter == 2:
		path = "res://art/bg/roof.webp"
	elif Game.chapter >= 3:
		path = "res://art/bg/road.webp"
	if not ResourceLoader.exists(path):
		return
	var picture: Texture2D = load(path)
	scene_bg.texture = picture
	if card_scene != null:
		card_scene.texture = picture


func _portrait(kind: String) -> Texture2D:
	var path := "res://art/mobs/%s.png" % kind
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _paint_button(button: Button, _fill: Color, _border: Color) -> void:
	var chalk = preload("res://scripts/chalk_style.gd")
	button.add_theme_stylebox_override("normal", chalk.button(8))
	button.add_theme_stylebox_override("hover", chalk.button(8))
	button.add_theme_stylebox_override("pressed", chalk.button(8))
	button.add_theme_stylebox_override("disabled", chalk.button(8))
	button.add_theme_stylebox_override("focus", chalk.button(8))
	button.add_theme_color_override("font_color", Palette.PAPER_ON_INK)
	button.add_theme_color_override("font_hover_color", Palette.PAPER_ON_INK)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)


func _frame(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(width)
	style.border_color = border
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 4
	style.shadow_offset = Vector2(3, 4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


func _cell_style(hot: bool, cursed: bool) -> StyleBoxTexture:
	return preload("res://scripts/chalk_style.gd").cell(hot, cursed)


func _hp_bar() -> Control:
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(120, 28)
	bar.clip_contents = true
	var empty := NinePatchRect.new()
	empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	empty.offset_left = 4
	empty.offset_top = 4
	empty.offset_right = -4
	empty.offset_bottom = -4
	empty.texture = HP_EMPTY
	empty.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	empty.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(empty)
	var fill := ColorRect.new()
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.offset_left = 4
	fill.offset_top = 4
	fill.offset_right = -4
	fill.offset_bottom = -4
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = HP_FILL_SHADER
	mat.set_shader_parameter("fill_tex", HP_FILL)
	mat.set_shader_parameter("edge_mask", HP_EDGE_MASK)
	mat.set_shader_parameter("mask_px", 28.0)
	mat.set_shader_parameter("mask_edge", 8.0 / 28.0)
	mat.set_shader_parameter("ratio", 1.0)
	mat.set_shader_parameter("bar_px", 180.0)
	fill.material = mat
	fill.resized.connect(func() -> void:
		mat.set_shader_parameter("bar_px", maxf(fill.size.x, 1.0))
	)
	bar.add_child(fill)
	var frame := NinePatchRect.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.texture = HP_FRAME
	frame.patch_margin_left = 16
	frame.patch_margin_top = 16
	frame.patch_margin_right = 16
	frame.patch_margin_bottom = 16
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(frame)
	bar.set_meta("hp_mat", mat)
	bar.set_meta("hp_fill", fill)
	return bar


func _set_fill(ratio: float) -> void:
	if enemy_hp_mat == null:
		return
	enemy_hp_mat.set_shader_parameter("ratio", clampf(ratio, 0.0, 1.0))
	if enemy_hp_fill != null:
		enemy_hp_mat.set_shader_parameter("bar_px", maxf(enemy_hp_fill.size.x, 1.0))


func _figure_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/figure_read.gdshader")
	mat.set_shader_parameter("shade", Palette.PAPER_SHADE)
	return mat


func _tile_tint(kind: String) -> Color:
	match kind:
		"baguette", "pan":
			return Color(1.0, 0.92, 0.78)
		"crowbar":
			return Color(0.82, 0.8, 0.78)
		"rifle", "rifle_ammo":
			return Color(0.95, 0.82, 0.62)
		"bandage":
			return Color(0.94, 0.91, 0.84)
		"brains":
			return Color(1.0, 0.78, 0.8)
		"energy_drink":
			return Color(0.78, 0.9, 0.88)
		"pot_lid":
			return Color(0.78, 0.78, 0.76)
		_:
			return Color.WHITE


func _show_hint() -> void:
	if hint_label == null:
		return
	var lines := [Game.L("hint0"), Game.L("hint1"), Game.L("hint2")]
	var step := int(Game.battle_hints)
	hint_label.text = lines[step] if step >= 0 and step < lines.size() else ""


func _show_tile_tip(cell: Vector2i) -> void:
	if tile_tip == null:
		tile_tip = _single_line("", 16)
		tile_tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tile_tip.offset_top = -48
		tile_tip.offset_bottom = -8
		tile_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(tile_tip)
	var fight = Game.battle
	if fight == null:
		return
	var type := str(fight.board.cell(cell.x, cell.y))
	if type == "baguette":
		type = Game.attack_tile()
	var tips := {
		"baguette": Game.L("tip_baguette"),
		"pan": Game.L("tip_pan"),
		"crowbar": Game.L("tip_crowbar"),
		"rifle": Game.L("tip_rifle"),
		"bandage": Game.L("tip_bandage"),
		"pot_lid": Game.L("tip_pot_lid"),
		"energy_drink": Game.L("tip_energy_drink"),
		"brains": Game.L("tip_brains"),
	}
	tile_tip.text = str(tips.get(type, ""))
	tile_tip.visible = tile_tip.text != ""


func _play_tile_sounds(types: Array) -> void:
	var heard := {}
	for raw in types:
		var tile := str(raw)
		if heard.has(tile):
			continue
		heard[tile] = true
		var id := ""
		match tile:
			"brains":
				id = "battle/match_brains"
			"bandage":
				id = "battle/match_bandage"
			"energy_drink":
				id = "battle/match_energy"
			"pot_lid":
				id = "battle/match_lid"
			"baguette", "pan", "crowbar", "rifle", "rifle_ammo":
				id = "battle/match_baguette"
		if id != "":
			Sfx.play_var(id, 3, -7.0)


func _play_outcome_sound(won: bool) -> void:
	var id := "battle/win" if won else "battle/lose"
	var wait := 0.34 if won else 0.05
	get_tree().create_timer(wait).timeout.connect(func() -> void:
		Sfx.play_var(id, 3, -3.0)
	)


func _show_fx_combo(combo: int, origin: Vector2) -> void:
	var fight = Game.battle
	if fight == null:
		return
	var keep: Array = []
	var batch: Array = []
	for item in fight.fx:
		if int(item.get("combo", -1)) == combo:
			batch.append(item)
		else:
			keep.append(item)
	fight.fx = keep
	var slot := 0
	for item in batch:
		var shift := Vector2(float(slot) * 18.0, float(slot) * -8.0)
		_spawn_fx(item, origin + shift, shift)
		slot += 1
	if slot > 0:
		_poke_counters()


func _spawn_fx(item: Dictionary, origin: Vector2, shift: Vector2) -> void:
	var kind := str(item.get("kind", ""))
	var n := int(item.get("n", 0))
	var signed := "%+d" % n
	match kind:
		"damage":
			_float_up(_enemy_point() + shift, "-%d" % absi(n), Palette.MARKER, 36)
			Sfx.play_var("battle/strike", 3, -3.0)
		"heal":
			_float_up(_control_point(hero_label) + shift, "+%d" % n, Color("7dce57"), 32)
			Sfx.play_var("battle/heal", 3, -4.0)
		"shield":
			_pop_chip(_control_point(hero_label) + shift, "res://art/tiles/pot_lid.png", "+%d" % n, Color(0.82, 0.86, 0.9))
			Sfx.play_var("battle/shield", 3, -4.0)
		"energy":
			_fly_chip(origin, energy_label, "res://art/ui/lightning.png", signed, Color("e2b84a"))
		"ammo":
			_fly_chip(origin, ammo_label, "res://art/ui/stat_ammo.png", signed, Color("f3ead7"))
		"food":
			_fly_chip(origin, food_label, "res://art/ui/stat_food.png", signed, Color("f3ead7"))
		"lure":
			_fly_chip(origin, weapon_label, "res://art/tiles/brains.png", "+%d" % n, Color(0.95, 0.55, 0.62))
		_:
			_float_up(origin, signed, Palette.INK, 28)


func _float_up(at: Vector2, text: String, color: Color, size: int) -> void:
	var number := _line(text, size, display)
	number.add_theme_color_override("font_color", color)
	_shadow_label(number)
	number.position = at
	number.z_index = 40
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.scale = Vector2(0.82, 0.82)
	add_child(number)
	var rise := 16.0 if Game.reduce_motion else 54.0
	var time := 0.32 if Game.reduce_motion else 0.68
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(number, "position:y", number.position.y - rise, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(number, "scale", Vector2(1.08, 1.08), minf(0.16, time)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(number, "modulate:a", 0.0, time * 0.55).set_delay(time * 0.45)
	tw.finished.connect(number.queue_free)


func _pop_chip(at: Vector2, icon_path: String, text: String, color: Color) -> void:
	var chip := _fx_chip(icon_path, text, color)
	chip.position = at
	chip.scale = Vector2(0.55, 0.55)
	add_child(chip)
	var rise := 8.0 if Game.reduce_motion else 30.0
	var time := 0.3 if Game.reduce_motion else 0.58
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(chip, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(chip, "position:y", chip.position.y - rise, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(chip, "modulate:a", 0.0, time * 0.5).set_delay(time * 0.5)
	tw.finished.connect(chip.queue_free)


func _fly_chip(origin: Vector2, target: Control, icon_path: String, text: String, color: Color) -> void:
	var chip := _fx_chip(icon_path, text, color)
	var start := origin if origin != Vector2.ZERO else _control_point(grid)
	chip.position = start
	chip.scale = Vector2(0.75, 0.75)
	add_child(chip)
	var dest := _control_point(target)
	var time := 0.24 if Game.reduce_motion else 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(chip, "position", dest, time)
	tw.tween_property(chip, "scale", Vector2(0.9, 0.9), time)
	tw.chain().tween_property(chip, "modulate:a", 0.0, 0.14)
	tw.finished.connect(chip.queue_free)
	if target == null or Game.reduce_motion:
		return
	target.pivot_offset = target.size * 0.5
	var pulse := create_tween()
	pulse.tween_interval(time * 0.82)
	pulse.tween_property(target, "scale", Vector2(1.16, 1.16), 0.08)
	pulse.tween_property(target, "scale", Vector2.ONE, 0.1)


func _fx_chip(icon_path: String, text: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.z_index = 40
	row.add_theme_constant_override("separation", 2)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(26, 26)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	row.add_child(icon)
	var label := _line(text, 24, display)
	label.add_theme_color_override("font_color", color)
	_shadow_label(label)
	row.add_child(label)
	return row


func _control_point(host: Control) -> Vector2:
	if host == null:
		return Vector2(80, 40)
	var spot := host.get_global_rect()
	return get_global_transform().affine_inverse() * (spot.position + Vector2(4, 0))


func _enemy_point() -> Vector2:
	var host: Control = photo if photo != null else mob_card
	if host == null:
		return Vector2(180, 180)
	var spot := host.get_global_rect()
	var mark := spot.position + Vector2(spot.size.x * 0.58, spot.size.y * 0.46)
	return get_global_transform().affine_inverse() * mark


func _poke_counters() -> void:
	var fight = Game.battle
	if fight == null:
		return
	if food_label != null:
		food_label.text = str(int(Game.stats.get("food", 0)))
	if ammo_label != null:
		ammo_label.text = str(int(Game.stats.get("ammo", 0)))
	if hero_label != null:
		var shield := int(fight.shield)
		hero_label.text = "%d+%d" % [int(fight.hp), shield] if shield > 0 else "%d" % int(fight.hp)
	if energy_label != null:
		_paint_energy(int(fight.energy))
	if enemy_name != null and fight.enemy.has("hp"):
		var enemy_max := maxi(1, int(fight.enemy.get("max_hp", 1)))
		var extra := ""
		if int(fight.minion_hp) > 0:
			extra = " +%d" % int(fight.minion_hp)
		enemy_name.text = "%d/%d%s" % [int(fight.enemy["hp"]), enemy_max, extra]
		_set_fill(float(int(fight.enemy["hp"])) / float(enemy_max))
	if weapon_label != null:
		var weapon_name := str(fight.weapon_title())
		var lure := int(fight.lure)
		weapon_label.text = weapon_name if lure <= 0 else Game.L("next_hit") % [weapon_name, lure]


func _process(_delta: float) -> void:
	if gesture_from.x >= 0 and not gesture_fired and not hold_shown and Time.get_ticks_msec() - hold_since > 450:
		hold_shown = true
		_show_tile_tip(gesture_from)
	if not is_visible_in_tree() or Game.battle == null:
		return
	var enemy_max := maxi(1, int(Game.battle.enemy.get("max_hp", 1)))
	_set_fill(float(int(Game.battle.enemy["hp"])) / float(enemy_max))
	if OS.is_debug_build() and OS.has_feature("web"):
		_publish_debug()


func _single_line(text: String, size: int) -> Label:
	var label := _line(text, size, display)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _line(text: String, size: int, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Palette.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _shadow_label(label: Label) -> void:
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_constant_override("shadow_outline_size", 4)
