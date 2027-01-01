extends Control
## Плавающая панель отладки. Игрокам не видна, пока её не откроют.
## Значения живут в user://settings.cfg, секция debug. Секция audio не трогается.
## Смена карточки: три режима со своими параметрами. Шанс — вес на каждый переход.

signal changed
signal flash_requested
signal room_requested(room_id: String)
signal clock_shift(delta: int)
signal grid_toggled
signal mitya_requested

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "debug"

var unlocked := false
var fade_chance := 57.0
var fade_out := 0.45
var fade_in := 0.70
var fade_delay := 0.30
var glitch_chance := 12.0
var glitch_strength := 1.05
var glitch_duration := 1.15
var glitch_delay := 0.30
var both_chance := 25.0
var both_out := 0.45
var both_in := 0.70
var both_strength := 0.30
var both_duration := 0.95
var both_delay := 0.30
var glitch_mul := 0.75
var idle := 0.24
var interval_min := 2.80
var interval_max := 6.40
var max_intensity := 0.92
var menu_on := true
var menu_mul := 0.55
var cards_on := true
var cards_mul := 0.25
var battle_on := true
var battle_mul := 0.15
var last_mode := 0

var _glitch
var _font: Font
var _loading := false
var _dbg: Button
var _sheet: PanelContainer
var _scroll: ScrollContainer
var _readout: Label
var _hint: Label
var _sliders: Dictionary = {}
var _values: Dictionary = {}
var _checks: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func setup(glitch, font: Font) -> void:
	_glitch = glitch
	_font = font


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_load()
	_refresh_readout()
	if _glitch != null:
		tune_for("menu")


func unlock(show_panel: bool) -> void:
	unlocked = true
	if _dbg != null:
		_dbg.visible = true
	if show_panel and _sheet != null:
		_sheet.visible = true
	_save()
	_refresh_readout()


func open_panel() -> void:
	unlock(true)


func set_scroll(ratio: float) -> void:
	if _scroll == null:
		return
	var bar := _scroll.get_v_scroll_bar()
	if bar == null:
		return
	bar.value = lerpf(bar.min_value, bar.max_value, clampf(ratio, 0.0, 1.0))


func reset() -> void:
	var keep := unlocked
	_defaults()
	unlocked = keep
	if _dbg != null:
		_dbg.visible = unlocked
	if _sheet != null and not unlocked:
		_sheet.visible = false
	commit()


func commit() -> void:
	_loading = true
	_push_ui()
	_loading = false
	_save()
	_refresh_readout()
	changed.emit()


func wants(kind: String) -> bool:
	match kind:
		"menu":
			return menu_on
		"cards":
			return cards_on
		"battle":
			return battle_on
		_:
			return false


func tune_for(kind: String) -> void:
	if _glitch == null:
		return
	var mul := glitch_mul
	match kind:
		"menu":
			mul *= menu_mul
		"cards":
			mul *= cards_mul
		"battle":
			mul *= battle_mul
	_glitch.tune(idle, interval_min, interval_max, max_intensity, mul)


## Случайный режим смены. Все нули — фейд.
func roll_transition() -> Dictionary:
	var mode := _roll_mode()
	last_mode = mode
	_refresh_readout()
	return _pack_mode(mode)


func values_text() -> String:
	return "\n".join([
		"фейд шанс %d (%d%%)" % [int(round(fade_chance)), int(round(_share(fade_chance)))],
		"фейд погасание %.2f с" % fade_out,
		"фейд появление %.2f с" % fade_in,
		"фейд задержка %.2f с" % fade_delay,
		"помехи шанс %d (%d%%)" % [int(round(glitch_chance)), int(round(_share(glitch_chance)))],
		"помехи сила %.2f" % glitch_strength,
		"помехи длительность %.2f с" % glitch_duration,
		"помехи задержка %.2f с" % glitch_delay,
		"фейд+помехи шанс %d (%d%%)" % [int(round(both_chance)), int(round(_share(both_chance)))],
		"фейд+помехи погасание %.2f с" % both_out,
		"фейд+помехи появление %.2f с" % both_in,
		"фейд+помехи сила %.2f" % both_strength,
		"фейд+помехи длительность %.2f с" % both_duration,
		"фейд+помехи задержка %.2f с" % both_delay,
		"общая сила %.2f" % glitch_mul,
		"покой %.2f" % idle,
		"интервал %.2f–%.2f с" % [interval_min, interval_max],
		"потолок %.2f" % max_intensity,
		"меню %s ×%.2f" % [_on_off(menu_on), menu_mul],
		"карточки %s ×%.2f" % [_on_off(cards_on), cards_mul],
		"бой %s ×%.2f" % [_on_off(battle_on), battle_mul],
		"плитки %s" % _on_off(World.inspect_grid),
	])


func _defaults() -> void:
	fade_chance = 57.0
	fade_out = 0.45
	fade_in = 0.70
	fade_delay = 0.30
	glitch_chance = 12.0
	glitch_strength = 1.05
	glitch_duration = 1.15
	glitch_delay = 0.30
	both_chance = 25.0
	both_out = 0.45
	both_in = 0.70
	both_strength = 0.30
	both_duration = 0.95
	both_delay = 0.30
	glitch_mul = 0.75
	World.set_cost("move", 15)
	World.set_cost("look_first", 30)
	World.set_cost("look_again", 10)
	World.set_cost("take", 15)
	World.set_cost("search", 30)
	World.set_cost("fix", 60)
	World.set_cost("battle", 30)
	World.set_cost("sleep", 240)
	World.armed = false
	World.inspect_grid = false
	World.follow_light()
	idle = 0.24
	interval_min = 2.80
	interval_max = 6.40
	max_intensity = 0.92
	menu_on = true
	menu_mul = 0.55
	cards_on = true
	cards_mul = 0.25
	battle_on = true
	battle_mul = 0.15
	last_mode = 0


func _roll_mode() -> int:
	var total := fade_chance + glitch_chance + both_chance
	if total <= 0.001:
		return 0
	var roll := _rng.randf() * total
	if roll < fade_chance:
		return 0
	if roll < fade_chance + glitch_chance:
		return 1
	return 2


func _pack_mode(mode: int) -> Dictionary:
	match mode:
		1:
			var half := glitch_duration * 0.5
			return {
				"mode": 1,
				"delay": glitch_delay,
				"out": half,
				"in": glitch_duration - half,
				"glitch": glitch_duration,
				"strength": glitch_strength,
			}
		2:
			return {
				"mode": 2,
				"delay": both_delay,
				"out": both_out,
				"in": both_in,
				"glitch": both_duration,
				"strength": both_strength,
			}
		_:
			return {
				"mode": 0,
				"delay": fade_delay,
				"out": fade_out,
				"in": fade_in,
				"glitch": 0.0,
				"strength": 0.0,
			}


func _share(weight: float) -> float:
	var total := fade_chance + glitch_chance + both_chance
	if total <= 0.001:
		return 0.0
	return weight / total * 100.0


func _build_ui() -> void:
	_dbg = Button.new()
	_dbg.text = "DBG"
	_dbg.focus_mode = Control.FOCUS_NONE
	_dbg.visible = false
	_dbg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dbg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dbg.offset_left = 12
	_dbg.offset_top = 200
	_dbg.offset_right = 84
	_dbg.offset_bottom = 240
	_paint(_dbg, Color(0.12, 0.09, 0.08, 0.92), Color(0.95, 0.9, 0.82))
	_dbg.add_theme_font_size_override("font_size", 16)
	_dbg.pressed.connect(_on_dbg)
	add_child(_dbg)

	_sheet = PanelContainer.new()
	_sheet.visible = false
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.anchor_left = 1.0
	_sheet.anchor_top = 0.0
	_sheet.anchor_right = 1.0
	_sheet.anchor_bottom = 1.0
	_sheet.offset_left = -344.0
	_sheet.offset_top = 8.0
	_sheet.offset_right = -8.0
	_sheet.offset_bottom = -8.0
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.04, 0.03, 0.86)
	plate.border_color = Color(0.72, 0.55, 0.38, 0.45)
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(8)
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	plate.content_margin_top = 8
	plate.content_margin_bottom = 8
	_sheet.add_theme_stylebox_override("panel", plate)
	add_child(_sheet)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_child(_scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(300, 0)
	box.add_theme_constant_override("separation", 4)
	_scroll.add_child(box)

	box.add_child(_caption("Отладка", 20))
	box.add_child(_caption("Смена карточки", 16))
	box.add_child(_rule())
	box.add_child(_caption("Фейд", 17))
	_add_slider(box, "fade_chance", "Шанс", 0.0, 100.0, 1.0, true)
	_add_slider(box, "fade_out", "Погасание", 0.0, 1.5, 0.05, false)
	_add_slider(box, "fade_in", "Появление", 0.0, 1.5, 0.05, false)
	_add_slider(box, "fade_delay", "Задержка", 0.0, 2.0, 0.05, false)
	box.add_child(_rule())
	box.add_child(_caption("Помехи", 17))
	_add_slider(box, "glitch_chance", "Шанс", 0.0, 100.0, 1.0, true)
	_add_slider(box, "glitch_strength", "Сила", 0.0, 2.0, 0.05, false)
	_add_slider(box, "glitch_duration", "Длительность", 0.0, 3.0, 0.05, false)
	_add_slider(box, "glitch_delay", "Задержка", 0.0, 2.0, 0.05, false)
	box.add_child(_rule())
	box.add_child(_caption("Фейд + помехи", 17))
	_add_slider(box, "both_chance", "Шанс", 0.0, 100.0, 1.0, true)
	_add_slider(box, "both_out", "Погасание", 0.0, 1.5, 0.05, false)
	_add_slider(box, "both_in", "Появление", 0.0, 1.5, 0.05, false)
	_add_slider(box, "both_strength", "Сила помех", 0.0, 2.0, 0.05, false)
	_add_slider(box, "both_duration", "Длительность", 0.0, 3.0, 0.05, false)
	_add_slider(box, "both_delay", "Задержка", 0.0, 2.0, 0.05, false)
	box.add_child(_rule())
	box.add_child(_caption("Помехи экрана", 16))
	_add_slider(box, "mul", "Общая сила", 0.0, 2.0, 0.05, false)
	_add_slider(box, "idle", "Покой", 0.0, 1.0, 0.01, false)
	_add_slider(box, "imin", "Интервал от", 0.2, 12.0, 0.1, false)
	_add_slider(box, "imax", "Интервал до", 0.2, 20.0, 0.1, false)
	_add_slider(box, "peak", "Потолок вспышки", 0.0, 1.0, 0.01, false)
	_add_check(box, "menu", "В меню")
	_add_slider(box, "menu_mul", "Сила в меню", 0.0, 2.0, 0.05, false)
	_add_check(box, "cards", "На карточках")
	_add_slider(box, "cards_mul", "Сила на карточках", 0.0, 2.0, 0.05, false)
	_add_check(box, "battle", "В бою")
	_add_slider(box, "battle_mul", "Сила в бою", 0.0, 2.0, 0.05, false)
	box.add_child(_rule())
	box.add_child(_caption("Мир", 16))
	_add_check(box, "world", "Режим мира")
	_add_check(box, "inspect_grid", "Плитки осмотра")
	_add_slider(box, "w_move", "Переход", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_look1", "Осмотр", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_look2", "Осмотр снова", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_take", "Взять", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_search", "Поиск", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_fix", "Починить", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_battle", "Бой", 0.0, 240.0, 5.0, false)
	_add_slider(box, "w_sleep", "Сон", 0.0, 480.0, 15.0, false)
	var rooms := HBoxContainer.new()
	rooms.add_theme_constant_override("separation", 6)
	for pair in [["hall", "Зал"], ["corridor", "Коридор"], ["kitchen", "Кухня"], ["entry", "Вход"], ["bath", "Ванна"]]:
		var jump := _action(pair[1])
		var dest := str(pair[0])
		jump.pressed.connect(func() -> void: room_requested.emit(dest))
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rooms.add_child(jump)
	box.add_child(rooms)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 6)
	for pair in [["balcony", "Балкон"], ["toilet", "Туалет"], ["closet", "Чулан"]]:
		var jump := _action(pair[1])
		var dest := str(pair[0])
		jump.pressed.connect(func() -> void: room_requested.emit(dest))
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.add_child(jump)
	box.add_child(more)
	var mitya := _action("Стук Мити")
	mitya.pressed.connect(func() -> void: mitya_requested.emit())
	box.add_child(mitya)
	var clock := HBoxContainer.new()
	clock.add_theme_constant_override("separation", 6)
	for step in [[15, "+15"], [60, "+60"], [-60, "−60"]]:
		var shift := _action(str(step[1]))
		var delta := int(step[0])
		shift.pressed.connect(func() -> void: clock_shift.emit(delta))
		shift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clock.add_child(shift)
	box.add_child(clock)
	_add_check(box, "light_clock", "Свет по часам")
	_add_slider(box, "light_min", "Время суток", 0.0, 1439.0, 5.0, true)

	var flash := _action("Вспышка")
	flash.pressed.connect(func() -> void: flash_requested.emit())
	box.add_child(flash)
	var reset_button := _action("Сбросить")
	reset_button.pressed.connect(reset)
	box.add_child(reset_button)
	var copy_button := _action("Скопировать")
	copy_button.pressed.connect(_copy)
	box.add_child(copy_button)
	_hint = _caption("", 14)
	box.add_child(_hint)
	_readout = _caption("", 14)
	_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_readout)
	_loading = true
	_push_ui()
	_loading = false


func _on_dbg() -> void:
	if _sheet == null:
		return
	_sheet.visible = not _sheet.visible
	if _sheet.visible:
		_refresh_readout()


func _add_slider(box: VBoxContainer, id: String, title: String, lo: float, hi: float, step: float, wide: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := _caption(title, 15)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var value := _caption("0", 15)
	value.custom_minimum_size = Vector2(118 if wide else 58, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	box.add_child(row)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 26)
	slider.value_changed.connect(func(v: float) -> void: _on_slider(id, v))
	box.add_child(slider)
	_sliders[id] = slider
	_values[id] = value


func _add_check(box: VBoxContainer, id: String, title: String) -> void:
	var check := CheckButton.new()
	check.text = title
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override("font_size", 16)
	check.add_theme_color_override("font_color", Color(0.95, 0.91, 0.84))
	if _font != null:
		check.add_theme_font_override("font", _font)
	check.toggled.connect(func(on: bool) -> void: _on_check(id, on))
	box.add_child(check)
	_checks[id] = check


func _on_slider(id: String, v: float) -> void:
	if _loading:
		return
	match id:
		"fade_chance":
			fade_chance = v
		"fade_out":
			fade_out = v
		"fade_in":
			fade_in = v
		"fade_delay":
			fade_delay = v
		"glitch_chance":
			glitch_chance = v
		"glitch_strength":
			glitch_strength = v
		"glitch_duration":
			glitch_duration = v
		"glitch_delay":
			glitch_delay = v
		"both_chance":
			both_chance = v
		"both_out":
			both_out = v
		"both_in":
			both_in = v
		"both_strength":
			both_strength = v
		"both_duration":
			both_duration = v
		"both_delay":
			both_delay = v
		"mul":
			glitch_mul = v
		"idle":
			idle = v
		"imin":
			interval_min = v
			if interval_min > interval_max:
				interval_max = interval_min
				_loading = true
				(_sliders["imax"] as HSlider).value = interval_max
				_loading = false
		"imax":
			interval_max = v
			if interval_max < interval_min:
				interval_min = interval_max
				_loading = true
				(_sliders["imin"] as HSlider).value = interval_min
				_loading = false
		"peak":
			max_intensity = v
		"menu_mul":
			menu_mul = v
		"cards_mul":
			cards_mul = v
		"battle_mul":
			battle_mul = v
		"w_move", "w_look1", "w_look2", "w_take", "w_search", "w_fix", "w_battle", "w_sleep":
			World.set_cost(_world_key(id), int(round(v)))
		"light_min":
			World.set_light_minute(int(round(v)))
			_loading = true
			_set_check("light_clock", false)
			_loading = false
	if id.ends_with("chance"):
		_show_value("fade_chance")
		_show_value("glitch_chance")
		_show_value("both_chance")
	else:
		_show_value(id)
		if id == "imin" or id == "imax":
			_show_value("imin")
			_show_value("imax")
	_store()


func _on_check(id: String, on: bool) -> void:
	if _loading:
		return
	match id:
		"menu":
			menu_on = on
		"cards":
			cards_on = on
		"battle":
			battle_on = on
		"world":
			World.armed = on
		"inspect_grid":
			World.inspect_grid = on
			if on:
				World.looking = false
			grid_toggled.emit()
		"light_clock":
			if on:
				World.follow_light()
				_loading = true
				_set_slider("light_min", float(World.minute_of_day()))
				_loading = false
			elif World.light_follow:
				World.set_light_minute(int(round((_sliders["light_min"] as HSlider).value)))
	_store()


func _store() -> void:
	_save()
	_refresh_readout()
	changed.emit()


func _push_ui() -> void:
	_set_slider("fade_chance", fade_chance)
	_set_slider("fade_out", fade_out)
	_set_slider("fade_in", fade_in)
	_set_slider("fade_delay", fade_delay)
	_set_slider("glitch_chance", glitch_chance)
	_set_slider("glitch_strength", glitch_strength)
	_set_slider("glitch_duration", glitch_duration)
	_set_slider("glitch_delay", glitch_delay)
	_set_slider("both_chance", both_chance)
	_set_slider("both_out", both_out)
	_set_slider("both_in", both_in)
	_set_slider("both_strength", both_strength)
	_set_slider("both_duration", both_duration)
	_set_slider("both_delay", both_delay)
	_set_slider("mul", glitch_mul)
	_set_slider("idle", idle)
	_set_slider("imin", interval_min)
	_set_slider("imax", interval_max)
	_set_slider("peak", max_intensity)
	_set_slider("menu_mul", menu_mul)
	_set_slider("cards_mul", cards_mul)
	_set_slider("battle_mul", battle_mul)
	_set_check("menu", menu_on)
	_set_check("cards", cards_on)
	_set_check("battle", battle_on)
	_set_check("world", World.armed)
	_set_check("inspect_grid", World.inspect_grid)
	_set_slider("w_move", float(World.cost_of("move")))
	_set_slider("w_look1", float(World.cost_of("look_first")))
	_set_slider("w_look2", float(World.cost_of("look_again")))
	_set_slider("w_take", float(World.cost_of("take")))
	_set_slider("w_search", float(World.cost_of("search")))
	_set_slider("w_fix", float(World.cost_of("fix")))
	_set_slider("w_battle", float(World.cost_of("battle")))
	_set_slider("w_sleep", float(World.cost_of("sleep")))
	_set_check("light_clock", World.light_follow)
	_set_slider("light_min", float(World.minute_of_day() if World.light_follow else World.light_minute))
	_show_value("fade_chance")
	_show_value("glitch_chance")
	_show_value("both_chance")


func _set_slider(id: String, v: float) -> void:
	if not _sliders.has(id):
		return
	(_sliders[id] as HSlider).value = v
	_show_value(id)


func _show_value(id: String) -> void:
	if not _values.has(id):
		return
	if id.ends_with("chance"):
		(_values[id] as Label).text = _chance_text(id)
		return
	if id == "light_min":
		var mins := int(round((_sliders[id] as HSlider).value))
		(_values[id] as Label).text = "%02d:%02d" % [int(mins / 60) % 24, mins % 60]
		return
	if id.begins_with("w_"):
		(_values[id] as Label).text = "%d мин" % int(round((_sliders[id] as HSlider).value))
		return
	if not _sliders.has(id):
		return
	(_values[id] as Label).text = "%.2f" % (_sliders[id] as HSlider).value


func _chance_text(id: String) -> String:
	var raw := 0.0
	match id:
		"fade_chance":
			raw = fade_chance
		"glitch_chance":
			raw = glitch_chance
		"both_chance":
			raw = both_chance
	return "%d · %d%%" % [int(round(raw)), int(round(_share(raw)))]


func _set_check(id: String, on: bool) -> void:
	if _checks.has(id):
		(_checks[id] as CheckButton).button_pressed = on


func _refresh_readout() -> void:
	if _readout == null:
		return
	var text := values_text()
	text += "\nпоследний: %s" % _mode_name(last_mode)
	if fade_chance + glitch_chance + both_chance <= 0.001:
		text += "\nвсе шансы 0: будет фейд"
	if Game.reduce_motion:
		text += "\nтихо: помехи приглушены"
	if World.light_follow and _sliders.has("light_min") and not _loading:
		_loading = true
		_set_check("light_clock", true)
		_set_slider("light_min", float(World.minute_of_day()))
		_loading = false
	if World.running:
		var light: Dictionary = World.daylight()
		text += "\n%s · ход %d" % [World.clock_text(), World.turns]
		text += "\nсвет %s %.2f" % [str(light.get("phase", "")), float(light.get("day", 0.0))]
		text += "\nарки вход %d · интервал %d" % [World.arcs_due("enter").size(), World.arcs_due("interval").size()]
	elif World.armed:
		text += "\nрежим мира включён"
	_readout.text = text


func touch() -> void:
	_refresh_readout()


func _copy() -> void:
	var text := values_text()
	DisplayServer.clipboard_set(text)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.clipboard.writeText(%s)" % JSON.stringify(text), true)
	if _hint != null:
		_hint.text = "Скопировано"


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK or not cfg.has_section(SECTION):
		return
	unlocked = bool(cfg.get_value(SECTION, "unlocked", false))
	glitch_mul = _clampf(cfg, "glitch_mul", glitch_mul, 0.0, 2.0)
	idle = _clampf(cfg, "idle", idle, 0.0, 1.0)
	interval_min = _clampf(cfg, "interval_min", interval_min, 0.2, 12.0)
	interval_max = _clampf(cfg, "interval_max", interval_max, 0.2, 20.0)
	max_intensity = _clampf(cfg, "max_intensity", max_intensity, 0.0, 1.0)
	menu_on = bool(cfg.get_value(SECTION, "menu", menu_on))
	menu_mul = _clampf(cfg, "menu_mul", menu_mul, 0.0, 2.0)
	cards_on = bool(cfg.get_value(SECTION, "cards", cards_on))
	cards_mul = _clampf(cfg, "cards_mul", cards_mul, 0.0, 2.0)
	battle_on = bool(cfg.get_value(SECTION, "battle", battle_on))
	battle_mul = _clampf(cfg, "battle_mul", battle_mul, 0.0, 2.0)
	World.armed = bool(cfg.get_value(SECTION, "world_armed", World.armed))
	World.inspect_grid = bool(cfg.get_value(SECTION, "inspect_grid", false))
	World.light_follow = bool(cfg.get_value(SECTION, "light_follow", true))
	World.light_minute = clampi(int(cfg.get_value(SECTION, "light_minute", World.clock_minute())), 0, 24 * 60 - 1)
	_load_world_costs(cfg)
	if cfg.has_section_key(SECTION, "fade_chance"):
		_load_modes(cfg)
	else:
		_migrate_modes(cfg)
	if interval_max < interval_min:
		interval_max = interval_min
	_loading = true
	_push_ui()
	_loading = false
	if _dbg != null:
		_dbg.visible = unlocked


func _load_modes(cfg: ConfigFile) -> void:
	fade_chance = _clampf(cfg, "fade_chance", fade_chance, 0.0, 100.0)
	fade_out = _clampf(cfg, "fade_out", fade_out, 0.0, 1.5)
	fade_in = _clampf(cfg, "fade_in", fade_in, 0.0, 1.5)
	fade_delay = _clampf(cfg, "fade_delay", fade_delay, 0.0, 2.0)
	glitch_chance = _clampf(cfg, "glitch_chance", glitch_chance, 0.0, 100.0)
	glitch_strength = _clampf(cfg, "glitch_strength", glitch_strength, 0.0, 2.0)
	glitch_duration = _clampf(cfg, "glitch_duration", glitch_duration, 0.0, 3.0)
	glitch_delay = _clampf(cfg, "glitch_delay", glitch_delay, 0.0, 2.0)
	both_chance = _clampf(cfg, "both_chance", both_chance, 0.0, 100.0)
	both_out = _clampf(cfg, "both_out", both_out, 0.0, 1.5)
	both_in = _clampf(cfg, "both_in", both_in, 0.0, 1.5)
	both_strength = _clampf(cfg, "both_strength", both_strength, 0.0, 2.0)
	both_duration = _clampf(cfg, "both_duration", both_duration, 0.0, 3.0)
	both_delay = _clampf(cfg, "both_delay", both_delay, 0.0, 2.0)


func _migrate_modes(cfg: ConfigFile) -> void:
	var old_delay := _clampf(cfg, "card_delay", 0.0, 0.0, 2.0)
	var old_out := _clampf(cfg, "fade_out", 0.3, 0.0, 1.5)
	var old_in := _clampf(cfg, "fade_in", 0.3, 0.0, 1.5)
	var old_mode := clampi(int(cfg.get_value(SECTION, "transition", 0)), 0, 2)
	var span := clampf(old_out + old_in, 0.0, 3.0)
	fade_out = old_out
	fade_in = old_in
	fade_delay = old_delay
	fade_chance = 100.0 if old_mode == 0 else 0.0
	glitch_delay = old_delay
	glitch_strength = glitch_mul
	glitch_duration = span
	glitch_chance = 100.0 if old_mode == 1 else 0.0
	both_out = old_out
	both_in = old_in
	both_delay = old_delay
	both_strength = glitch_mul
	both_duration = span
	both_chance = 100.0 if old_mode == 2 else 0.0


func _save() -> void:
	if not unlocked:
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SECTION, "unlocked", true)
	cfg.set_value(SECTION, "fade_chance", fade_chance)
	cfg.set_value(SECTION, "fade_out", fade_out)
	cfg.set_value(SECTION, "fade_in", fade_in)
	cfg.set_value(SECTION, "fade_delay", fade_delay)
	cfg.set_value(SECTION, "glitch_chance", glitch_chance)
	cfg.set_value(SECTION, "glitch_strength", glitch_strength)
	cfg.set_value(SECTION, "glitch_duration", glitch_duration)
	cfg.set_value(SECTION, "glitch_delay", glitch_delay)
	cfg.set_value(SECTION, "both_chance", both_chance)
	cfg.set_value(SECTION, "both_out", both_out)
	cfg.set_value(SECTION, "both_in", both_in)
	cfg.set_value(SECTION, "both_strength", both_strength)
	cfg.set_value(SECTION, "both_duration", both_duration)
	cfg.set_value(SECTION, "both_delay", both_delay)
	cfg.set_value(SECTION, "glitch_mul", glitch_mul)
	cfg.set_value(SECTION, "idle", idle)
	cfg.set_value(SECTION, "interval_min", interval_min)
	cfg.set_value(SECTION, "interval_max", interval_max)
	cfg.set_value(SECTION, "max_intensity", max_intensity)
	cfg.set_value(SECTION, "menu", menu_on)
	cfg.set_value(SECTION, "menu_mul", menu_mul)
	cfg.set_value(SECTION, "cards", cards_on)
	cfg.set_value(SECTION, "cards_mul", cards_mul)
	cfg.set_value(SECTION, "battle", battle_on)
	cfg.set_value(SECTION, "battle_mul", battle_mul)
	cfg.set_value(SECTION, "world_armed", World.armed)
	cfg.set_value(SECTION, "inspect_grid", World.inspect_grid)
	cfg.set_value(SECTION, "light_follow", World.light_follow)
	cfg.set_value(SECTION, "light_minute", World.light_minute)
	for key in ["move", "look_first", "look_again", "take", "search", "fix", "battle", "sleep"]:
		cfg.set_value(SECTION, "world_" + key, World.cost_of(key))
	if cfg.has_section_key(SECTION, "card_delay"):
		cfg.erase_section_key(SECTION, "card_delay")
	if cfg.has_section_key(SECTION, "transition"):
		cfg.erase_section_key(SECTION, "transition")
	cfg.save(SETTINGS_PATH)


func _world_key(id: String) -> String:
	match id:
		"w_move":
			return "move"
		"w_look1":
			return "look_first"
		"w_look2":
			return "look_again"
		"w_take":
			return "take"
		"w_search":
			return "search"
		"w_fix":
			return "fix"
		"w_battle":
			return "battle"
		"w_sleep":
			return "sleep"
		_:
			return ""


func _load_world_costs(cfg: ConfigFile) -> void:
	var caps := {
		"move": 240.0,
		"look_first": 240.0,
		"look_again": 240.0,
		"take": 240.0,
		"search": 240.0,
		"fix": 240.0,
		"battle": 240.0,
		"sleep": 480.0,
	}
	for key in caps.keys():
		var saved := "world_" + str(key)
		if not cfg.has_section_key(SECTION, saved):
			continue
		World.set_cost(str(key), int(round(clampf(float(cfg.get_value(SECTION, saved, World.cost_of(str(key)))), 0.0, float(caps[key])))))


func _clampf(cfg: ConfigFile, key: String, fallback: float, lo: float, hi: float) -> float:
	return clampf(float(cfg.get_value(SECTION, key, fallback)), lo, hi)


func _caption(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.84))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if _font != null:
		label.add_theme_font_override("font", _font)
	return label


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.72, 0.55, 0.38, 0.35)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _action(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 40)
	button.add_theme_font_size_override("font_size", 16)
	_paint(button, Color(0.2, 0.16, 0.13, 0.95), Color(0.96, 0.91, 0.84))
	return button


func _paint(button: Button, bg: Color, ink: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(5)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	if _font != null:
		button.add_theme_font_override("font", _font)


func _mode_name(index: int) -> String:
	match index:
		1:
			return "Помехи"
		2:
			return "Фейд + помехи"
		_:
			return "Фейд"


func _on_off(on: bool) -> String:
	return "вкл" if on else "выкл"
