extends Control
## Горизонтальная комната: картинка на весь экран, белый текст поверх.

signal moved(to: String)
signal looked
signal closed_look
signal acted(action_id: String)
signal help_pressed
signal chosen(object_id: String, choice_id: String)
signal mitya_picked(which: String)

const SpotIcon := preload("res://scripts/spot_icon.gd")
const WHITE := Color(1, 1, 1, 1)
const SOFT := Color(0.91, 0.91, 0.90, 0.92)
const EXIT_NAMES := {
	"corridor": "Коридор",
	"balcony": "Балкон",
	"hall": "Зал",
	"kitchen": "Кухня",
	"entry": "Прихожая",
	"bath": "Ванна",
	"toilet": "Туалет",
	"closet": "Чулан",
}

var display: Font
var body: Font
var night_photo: TextureRect
var day_photo: TextureRect
var light_tint: ColorRect
var ink_mat: ShaderMaterial
var shade: ColorRect
var shade_mat: ShaderMaterial
var hud_chapter: Label
var hud_stats: Label
var hud_path: Label
var hud_clock: Label
var title_label: Label
var desc_label: Label
var result_label: Label
var actions_box: VBoxContainer
var legend_box: HBoxContainer
var spot_layer: Control
var card_id := ""
var exit_to := ""
var shown_room := ""
var mitya_layer: Control
var mitya_night: TextureRect
var mitya_day: TextureRect
var mitya_photo: TextureRect
var mitya_shade: ColorRect
var mitya_kicker: Label
var mitya_title: Label
var mitya_text: Label
var mitya_room: Label
var mitya_choices: VBoxContainer
var mitya_back: Button
var help_button: Button


func setup(display_font: Font, body_font: Font, _stats: Control = null) -> void:
	display = display_font
	body = body_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_art()
	_build_mitya()
	_build_hud()
	_build_copy()
	resized.connect(_relayout)


func refresh() -> void:
	var chapter := Game.chapter
	hud_chapter.text = "Глава %d · %s" % [chapter, Game.chapter_title(chapter)]
	hud_clock.text = World.clock_text()
	hud_path.text = "Путь наверх %d/4" % Game.path_step()
	hud_stats.text = "Еда %d   ·   Здоровье %d   ·   Рассудок %d/%d   ·   Патроны %d" % [
		int(Game.stats.get("food", 0)),
		int(Game.stats.get("health", 0)),
		int(Game.stats.get("sanity", 0)),
		Game.stat_max("sanity"),
		int(Game.stats.get("ammo", 0)),
	]
	var here: Dictionary = World.room()
	if shown_room != str(here.get("id", "")):
		shown_room = str(here.get("id", ""))
		card_id = ""
		exit_to = ""
	if card_id != "" and not _room_has_object(card_id):
		card_id = ""
	if card_id != "":
		for obj in World.inspect_objects():
			if str(obj.get("id", "")) == card_id and bool(obj.get("done", false)) and World.show_result:
				card_id = ""
				break
	if exit_to != "" and not _room_has_exit(exit_to):
		exit_to = ""
	_show_art(here)
	_fill_copy()
	_sync_spots()
	_sync_mitya()
	apply_light()
	_relayout()


func open_card(id: String) -> void:
	card_id = id
	exit_to = ""
	World.mark_seen(id)
	_fill_copy()
	_sync_spots()
	apply_light()
	_relayout()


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
	if mitya_layer != null and mitya_layer.visible and not World.mitya_peephole:
		_copy_light(mitya_night, mitya_day)


func _build_art() -> void:
	ink_mat = ShaderMaterial.new()
	ink_mat.shader = preload("res://shaders/ink_photo.gdshader")
	ink_mat.set_shader_parameter("ink", Color(0.12, 0.10, 0.09))
	ink_mat.set_shader_parameter("marker", Color(0.72, 0.22, 0.18))
	night_photo = _scene_rect()
	day_photo = _scene_rect()
	light_tint = ColorRect.new()
	light_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	light_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_tint.color = Color(0, 0, 0, 0)
	add_child(night_photo)
	add_child(day_photo)
	add_child(light_tint)
	shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade_mat = ShaderMaterial.new()
	shade_mat.shader = preload("res://shaders/read_gradient.gdshader")
	shade.material = shade_mat
	add_child(shade)
	spot_layer = Control.new()
	spot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	spot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spot_layer)


func _build_hud() -> void:
	hud_chapter = _label("", 28, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	hud_stats = _label("", 26, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	hud_path = _label("", 24, SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_clock = _label("", 28, WHITE, display, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(hud_chapter)
	add_child(hud_stats)
	add_child(hud_path)
	add_child(hud_clock)
	help_button = _text_button("?", 28, SOFT)
	help_button.visible = false
	help_button.pressed.connect(func() -> void: help_pressed.emit())
	add_child(help_button)


func _build_copy() -> void:
	title_label = _label("", 48, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label = _label("", 26, WHITE, body, HORIZONTAL_ALIGNMENT_LEFT)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	result_label = _label("", 24, SOFT, body, HORIZONTAL_ALIGNMENT_LEFT)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	actions_box = VBoxContainer.new()
	actions_box.add_theme_constant_override("separation", 10)
	legend_box = HBoxContainer.new()
	legend_box.add_theme_constant_override("separation", 28)
	legend_box.alignment = BoxContainer.ALIGNMENT_END
	for pair in [["eye", "Осмотреть"], ["hand", "Взять / потрогать"], ["door", "Перейти"]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := SpotIcon.new()
		icon.kind = str(pair[0])
		icon.glyph = 22.0
		icon.custom_minimum_size = Vector2(36, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon)
		cell.add_child(_label(str(pair[1]), 20, SOFT, body, HORIZONTAL_ALIGNMENT_LEFT))
		legend_box.add_child(cell)
	add_child(title_label)
	add_child(desc_label)
	add_child(result_label)
	add_child(actions_box)
	add_child(legend_box)


func _build_mitya() -> void:
	mitya_layer = Control.new()
	mitya_layer.visible = false
	mitya_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	mitya_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	mitya_night = _scene_rect()
	mitya_day = _scene_rect()
	mitya_photo = _scene_rect()
	mitya_photo.visible = false
	mitya_shade = ColorRect.new()
	mitya_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	mitya_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/read_gradient.gdshader")
	mat.set_shader_parameter("focus", 1.0)
	mat.set_shader_parameter("bottom_start", 0.42)
	mat.set_shader_parameter("left_alpha", 0.18)
	mitya_shade.material = mat
	mitya_layer.add_child(mitya_night)
	mitya_layer.add_child(mitya_day)
	mitya_layer.add_child(mitya_photo)
	mitya_layer.add_child(mitya_shade)
	mitya_kicker = _label("Тук. Тук-тук.", 28, SOFT, display, HORIZONTAL_ALIGNMENT_LEFT)
	mitya_title = _label("Стук в дверь", 64, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	mitya_text = _label("", 30, WHITE, body, HORIZONTAL_ALIGNMENT_LEFT)
	mitya_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mitya_room = _label("Прихожая", 40, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	mitya_choices = VBoxContainer.new()
	mitya_choices.add_theme_constant_override("separation", 14)
	for pair in [["open", "›  Открыть"], ["shut", "›  Не открывать"], ["peek", "›  В глазок"]]:
		var which := str(pair[0])
		var button := _text_button(str(pair[1]), 36, WHITE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func() -> void: mitya_picked.emit(which))
		mitya_choices.add_child(button)
	mitya_back = _text_button("‹  К двери", 28, SOFT)
	mitya_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mitya_back.visible = false
	mitya_back.pressed.connect(func() -> void: mitya_picked.emit("back"))
	mitya_layer.add_child(mitya_kicker)
	mitya_layer.add_child(mitya_title)
	mitya_layer.add_child(mitya_text)
	mitya_layer.add_child(mitya_room)
	mitya_layer.add_child(mitya_choices)
	mitya_layer.add_child(mitya_back)
	add_child(mitya_layer)


func _fill_copy() -> void:
	for child in actions_box.get_children():
		child.queue_free()
	var focused := card_id != "" or exit_to != ""
	shade_mat.set_shader_parameter("focus", 1.0 if focused else 0.0)
	shade_mat.set_shader_parameter("bottom_start", 0.47 if focused else 0.62)
	legend_box.visible = not focused and not World.mitya_open
	result_label.visible = false
	if exit_to != "":
		var label := exit_to
		var enabled := true
		var sub := ""
		for item in World.exits():
			if str(item.get("to", "")) == exit_to:
				label = str(item.get("label", exit_to))
				enabled = bool(item.get("enabled", false))
				sub = str(item.get("sub", ""))
				break
		title_label.text = label
		desc_label.text = sub if sub != "" else "Можно перейти."
		if enabled:
			var dest := exit_to
			actions_box.add_child(_action_line("›  Перейти: %s" % label, func() -> void: moved.emit(dest)))
		actions_box.add_child(_action_line("‹  Назад", _clear_focus, true))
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
			title_label.text = str(picked.get("title", picked.get("label", "")))
			desc_label.text = str(picked.get("text", ""))
			var oid := card_id
			for item in picked.get("choices", []):
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var cid := str(item.get("id", ""))
				actions_box.add_child(_action_line("›  %s" % str(item.get("label", "")), func() -> void: chosen.emit(oid, cid)))
			actions_box.add_child(_action_line("‹  Назад", _clear_focus, true))
			return
	var here: Dictionary = World.room()
	title_label.text = str(here.get("name", "Комната"))
	desc_label.text = str(here.get("desc", ""))
	if World.show_result and World.last_result != "":
		result_label.text = World.last_result
		result_label.visible = true


func _clear_focus() -> void:
	card_id = ""
	exit_to = ""
	_fill_copy()
	_sync_spots()
	_relayout()


func _sync_spots() -> void:
	if spot_layer == null:
		return
	spot_layer.visible = not World.mitya_open
	for child in spot_layer.get_children():
		child.queue_free()
	if World.mitya_open:
		return
	var focused := card_id != "" or exit_to != ""
	for obj in World.inspect_objects():
		var id := str(obj.get("id", ""))
		var spot := World.object_spot(id)
		if spot.is_empty():
			continue
		var selected := id == card_id
		if focused and not selected:
			if id == "table" or float(spot.get("y", 0.5)) > 0.68:
				continue
		var marked := bool(obj.get("hot", false)) and not bool(obj.get("seen", false)) and not bool(obj.get("done", false))
		spot_layer.add_child(_spot_button(id, str(spot.get("icon", "eye")), marked, bool(obj.get("done", false)), false, selected, focused and not selected))
	if not focused:
		for item in World.exits():
			var to_id := str(item.get("to", ""))
			var spot := World.exit_spot(to_id)
			if spot.is_empty():
				spot = {"x": 0.08, "y": 0.50}
			spot_layer.add_child(_spot_button(to_id, "door", false, not bool(item.get("enabled", false)), true, to_id == exit_to, false, str(item.get("label", to_id))))
	_place_spots()


func _spot_button(id: String, kind: String, hot: bool, dim: bool, is_exit: bool, selected: bool, faded: bool, caption: String = "") -> Control:
	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.custom_minimum_size = Vector2(88, 72)
	host.size = Vector2(220, 72)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	button.flat = true
	button.custom_minimum_size = Vector2(72, 72)
	button.size = Vector2(72, 72)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	var icon := SpotIcon.new()
	icon.kind = kind
	icon.hot = hot and not is_exit
	icon.dim = dim or faded
	icon.selected = selected
	icon.glyph = 40.0
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(icon)
	host.add_child(button)
	if is_exit and caption != "":
		var name := _label(caption, 24, SOFT, display, HORIZONTAL_ALIGNMENT_LEFT)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(name)
		host.set_meta("caption", name)
	var spot := World.exit_spot(id) if is_exit else World.object_spot(id)
	if spot.is_empty():
		spot = {"x": 0.08, "y": 0.50}
	host.set_meta("nx", clampf(float(spot.get("x", 0.5)), 0.04, 0.96))
	host.set_meta("ny", clampf(float(spot.get("y", 0.5)), 0.06, 0.94))
	host.set_meta("exit", is_exit)
	if is_exit:
		button.pressed.connect(func() -> void:
			exit_to = id
			card_id = ""
			_fill_copy()
			_sync_spots()
			_relayout()
		)
	else:
		button.pressed.connect(func() -> void:
			card_id = id
			exit_to = ""
			World.mark_seen(id)
			_fill_copy()
			_sync_spots()
			apply_light()
			_relayout()
		)
	return host


func _place_spots() -> void:
	if spot_layer == null:
		return
	var art := _art_rect()
	if art.size.x < 32.0 or art.size.y < 32.0:
		return
	for child in spot_layer.get_children():
		if not (child is Control):
			continue
		var host := child as Control
		var nx := float(host.get_meta("nx", 0.5))
		var ny := float(host.get_meta("ny", 0.5))
		var cx := art.position.x + nx * art.size.x
		var cy := art.position.y + ny * art.size.y
		host.position = Vector2(cx - 36.0, cy - 36.0)
		host.size = Vector2(220, 72)
		var button := host.get_child(0) as Control
		if button != null:
			button.position = Vector2.ZERO
			button.size = Vector2(72, 72)
		if host.has_meta("caption"):
			var name: Label = host.get_meta("caption")
			var to_right := nx > 0.72
			name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if to_right else HORIZONTAL_ALIGNMENT_LEFT
			if to_right:
				name.position = Vector2(-168, 16)
				name.size = Vector2(160, 40)
				host.position.x = cx - 36.0
			else:
				name.position = Vector2(76, 16)
				name.size = Vector2(160, 40)


func _art_rect() -> Rect2:
	var view := size
	var tex: Texture2D = night_photo.texture if night_photo != null else null
	if tex == null:
		return Rect2(Vector2.ZERO, view)
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	if tw < 1.0 or th < 1.0:
		return Rect2(Vector2.ZERO, view)
	var scale := maxf(view.x / tw, view.y / th)
	var drawn := Vector2(tw * scale, th * scale)
	var origin := (view - drawn) * 0.5
	return Rect2(origin, drawn)


func _relayout() -> void:
	var view := size
	if view.x < 32.0 or view.y < 32.0:
		return
	var safe := _safe()
	hud_chapter.position = Vector2(safe.position.x, safe.position.y)
	hud_chapter.size = Vector2(view.x * 0.55, 36)
	hud_stats.position = Vector2(safe.position.x, safe.position.y + 40)
	hud_stats.size = Vector2(view.x * 0.62, 34)
	hud_clock.size = Vector2(220, 36)
	hud_clock.position = Vector2(safe.end.x - 220, safe.position.y)
	hud_path.size = Vector2(280, 34)
	hud_path.position = Vector2(safe.end.x - 220 - 292, safe.position.y + 2)
	help_button.position = Vector2(safe.end.x - 48, safe.position.y + 78)
	help_button.size = Vector2(48, 40)
	var copy_w := minf(820.0, view.x * 0.46)
	var bottom := safe.end.y
	title_label.position = Vector2(safe.position.x, bottom - 210)
	title_label.size = Vector2(copy_w, 58)
	desc_label.position = Vector2(safe.position.x, bottom - 148)
	desc_label.size = Vector2(copy_w, 100)
	result_label.position = Vector2(safe.position.x, bottom - 250)
	result_label.size = Vector2(copy_w, 40)
	if result_label.visible:
		title_label.position.y = bottom - 248
		desc_label.position.y = bottom - 186
	var actions_w := minf(520.0, view.x * 0.32)
	actions_box.position = Vector2(safe.end.x - actions_w, bottom - 230)
	actions_box.size = Vector2(actions_w, 220)
	legend_box.position = Vector2(safe.end.x - 620, bottom - 42)
	legend_box.size = Vector2(620, 36)
	_place_spots()
	_layout_mitya(safe)


func _layout_mitya(safe: Rect2) -> void:
	if mitya_layer == null:
		return
	var view := size
	mitya_room.position = Vector2(safe.position.x, safe.end.y - 64)
	mitya_room.size = Vector2(420, 52)
	var tx := maxf(safe.position.x + 520.0, view.x * 0.42)
	var tw := minf(900.0, safe.end.x - tx)
	mitya_kicker.position = Vector2(tx, view.y * 0.26)
	mitya_kicker.size = Vector2(tw, 40)
	mitya_title.position = Vector2(tx, view.y * 0.31)
	mitya_title.size = Vector2(tw, 78)
	mitya_text.position = Vector2(tx, view.y * 0.42)
	mitya_text.size = Vector2(tw, 140)
	mitya_choices.position = Vector2(tx, view.y * 0.58)
	mitya_choices.size = Vector2(tw, 240)
	mitya_back.position = Vector2(tx, view.y * 0.72)
	mitya_back.size = Vector2(tw, 56)


func _safe() -> Rect2:
	var view := size
	var pad_x := 48.0
	var pad_y := 28.0
	var aspect := view.x / maxf(view.y, 1.0)
	if aspect > 1.85:
		pad_x = 72.0 + (aspect - 1.85) * 80.0
	var inset := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x > 0 and inset.size.x > 0 and inset.size.x < win.x:
		var sx := view.x / float(win.x)
		pad_x = maxf(pad_x, float(inset.position.x) * sx + 16.0)
		pad_x = maxf(pad_x, float(win.x - inset.end.x) * sx + 16.0)
	return Rect2(Vector2(pad_x, pad_y), Vector2(view.x - pad_x * 2.0, view.y - pad_y * 2.0))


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


func _sync_mitya() -> void:
	if mitya_layer == null:
		return
	mitya_layer.visible = World.mitya_open
	spot_layer.visible = not World.mitya_open
	legend_box.visible = not World.mitya_open and card_id == "" and exit_to == ""
	title_label.visible = not World.mitya_open
	desc_label.visible = not World.mitya_open
	actions_box.visible = not World.mitya_open
	result_label.visible = result_label.visible and not World.mitya_open
	if not World.mitya_open:
		return
	var peek := World.mitya_peephole
	mitya_photo.visible = peek
	mitya_night.visible = not peek
	mitya_day.visible = not peek
	if peek:
		mitya_photo.texture = _load_tex(World.mitya_image())
		mitya_kicker.text = "Глазок"
		mitya_title.text = "Лестница"
	else:
		var art: Dictionary = World.room_art("entry")
		mitya_night.texture = _load_tex(str(art.get("night", "")))
		mitya_day.texture = _load_tex(str(art.get("day", "")))
		mitya_night.material = null
		_copy_light(mitya_night, mitya_day)
		mitya_kicker.text = "Тук. Тук-тук."
		mitya_title.text = "Стук в дверь"
	mitya_text.text = World.mitya_line()
	mitya_choices.visible = not peek
	mitya_back.visible = peek


func _copy_light(night: TextureRect, day: TextureRect) -> void:
	var light: Dictionary = World.daylight()
	var amount := float(light.get("day", 0.0))
	var has_day := day.texture != null
	day.visible = has_day
	night.visible = true
	if has_day:
		day.modulate = Color(1, 1, 1, amount)
		night.modulate = Color.WHITE
	else:
		var lift := float(light.get("lift", 1.0))
		night.modulate = Color(lift, lift, lift, 1.0)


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


func _scene_rect() -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	return load(path) as Texture2D


func _action_line(text: String, cb: Callable, muted: bool = false) -> Button:
	var button := _text_button(text, 28 if muted else 32, SOFT if muted else WHITE)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(cb)
	return button


func _text_button(text: String, font_size: int, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_override("font", display)
	button.add_theme_font_size_override("font_size", font_size)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.88))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.92, 0.88))
	button.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	button.add_theme_constant_override("shadow_offset_x", 0)
	button.add_theme_constant_override("shadow_offset_y", 2)
	button.add_theme_constant_override("shadow_outline_size", 10)
	return button


func _label(text: String, size: int, color: Color, font: Font, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
