extends Control
## Портретный интерфейс: титр, день, раскрытие, карточка конца, правка текстов.

const Palette := preload("res://scripts/door_theme.gd")
const GlitchOverlay := preload("res://scripts/glitch.gd")
const DebugPanel := preload("res://scripts/debug_panel.gd")
const DESK := Palette.DESK
const INK := Palette.INK
const PAPER := Palette.PAPER_ON_INK
const MUTED := Palette.MUTED
const BLOOD := Palette.MARKER
const MOSS := Palette.INK
const AMBER := Palette.MARKER

var display: Font
var body: Font
var column: Control
var page_host: Control
var screens: Dictionary = {}
var current: Control
var intro_index := 0
var intro_body: Label
var intro_next: Button
var lang_button: Button
var start_button: Button
var edit_button: Button
var skip_intro: Button
var tutorial_close: Button
var offer_take: Button
var offer_swaps: Array[Button] = []
var title_a: Label
var title_b: Label
var title_tag: Label
var sound_caption: Label
var music_caption: Label
var and_then: Label
var tutorial_layer: Control
var tutorial_image: TextureRect
var tutorial_follow: Callable
var offer_layer: Control
var start_layer: Control
var start_box: VBoxContainer
var offer_card: PanelContainer
var offer_icon: TextureRect
var offer_title: Label
var offer_blurb: Label
var offer_flavor: Label
var loadout_layer: Control
var loadout_box: VBoxContainer
var card_offer_layer: Control
var card_offer_title: Label
var card_offer_box: VBoxContainer
var pending_item_card := ""
var card_replace_mode := false
var day_photo: TextureRect
var day_art: Panel
var reveal_art: Panel
var day_stamp: Label
var reveal_stamp: Label
var day_title: Label
var day_path: Label
var reveal_path: Label
var day_text: RichTextLabel
var path_shown := -1
var choice_a: Button
var choice_b: Button
var reveal_text: RichTextLabel
var reveal_notes: Label
var delta_box: HBoxContainer
var reveal_photo: TextureRect
var end_photo: TextureRect
var end_mark: Label
var end_rule: ColorRect
var next_button: Button
var end_kicker: Label
var end_day: Label
var end_title: Label
var end_line: Label
var end_bits: VBoxContainer
var end_stats: HBoxContainer
var end_seed: Label
var end_again: Button
var end_fresh: Button
var end_same: Button
var continue_button: Button
var chapter_kicker: Label
var chapter_number: Label
var chapter_name: Label
var chapter_line: Label
var chapter_stats: HBoxContainer
var chapter_bits: VBoxContainer
var chapter_next: Button
var mute_buttons: Array[Button] = []
var stat_captions: Array[Label] = []
var stat_numbers: Dictionary = {}
var stat_labels: Array = []
var type_label: RichTextLabel
var type_left: int = 0
var wash: ColorRect
var stat_shown: Dictionary = {}
var stat_tweens: Dictionary = {}
var editor: Control
var shot_mode: bool = false
var screen_tween: Tween
var transition_token := 0
var transition_force := false
var transition_mid := Callable()
var _pending_mid := Callable()
var input_locked := false
var input_shield: Control
var _glitch
var _debug
var _pressing_title := false
var _press_left := 0.0


func _ready() -> void:
	var debug_shot := OS.get_environment("DOOR_DEBUG_SHOT")
	if debug_shot != "":
		Game.lang = "ru"
		Game._apply_lang_meta()
	shot_mode = OS.get_environment("DOOR_SHOT") != ""
	var unbounded := load("res://fonts/Unbounded.ttf") as Font
	display = unbounded if unbounded != null else _font("res://fonts/Caveat.ttf", 700)
	var manrope := load("res://fonts/Manrope.ttf") as Font
	body = manrope if manrope != null else load("res://fonts/Neucha.ttf")
	_build()
	if OS.has_feature("web") and _web_href().find("debug=1") >= 0 and _debug != null:
		_debug.unlock(true)
	_show_screen(screens.title)
	if debug_shot != "":
		_capture_debug(debug_shot)
		return
	if OS.get_environment("DOOR_DEBUG_CHECK") == "1":
		_debug_self_check()
		return
	if OS.get_environment("DOOR_GLITCH_SHOT") != "":
		_capture_glitch(OS.get_environment("DOOR_GLITCH_SHOT"))
		return
	if OS.get_environment("DOOR_WORLD_SHOT") == "1":
		_capture_world()
		return
	if OS.get_environment("DOOR_INSPECT_SHOT") == "1":
		_capture_inspect()
		return
	if OS.get_environment("DOOR_LANDSCAPE_SHOT") == "1":
		_capture_landscape()
		return
	if _world_requested():
		World.armed = true
		_enter_world("hall", true)
		return
	if shot_mode:
		_run_shots()
	elif OS.has_feature("web"):
		if not _maybe_debug_fight() and OS.is_debug_build():
			_maybe_web_card()


func _font(path: String, weight: int) -> Font:
	var file := load(path) as Font
	var variation := FontVariation.new()
	variation.base_font = file
	variation.variation_opentype = {"wght": weight}
	return variation


func _process(delta: float) -> void:
	if type_label != null and type_left > 0:
		var step := maxi(1, int(delta / 0.012))
		type_left = maxi(0, type_left - step)
		var total := maxi(type_label.get_total_character_count(), type_label.text.length())
		type_label.visible_characters = maxi(0, total - type_left)
	if _pressing_title:
		_press_left -= delta
		if _press_left <= 0.0:
			_pressing_title = false
			if _debug != null:
				_debug.open_panel()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if input_locked:
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
			return
	if event is InputEventMouseButton and event.pressed and type_left > 0:
		_skip_type()
		return
	if event is InputEventScreenTouch and event.pressed and type_left > 0:
		_skip_type()
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_M:
		_on_mute()
	elif current == screens.day and key.keycode == KEY_1:
		_on_choice("a")
	elif current == screens.day and key.keycode == KEY_2:
		_on_choice("b")
	elif current == screens.reveal and (key.keycode == KEY_SPACE or key.keycode == KEY_ENTER):
		_on_next()
	elif current == screens.chapter and (key.keycode == KEY_SPACE or key.keycode == KEY_ENTER):
		_on_chapter_next()
	elif current == screens.title and (key.keycode == KEY_ENTER or key.keycode == KEY_SPACE):
		_on_start()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = DESK
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	column = Control.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	get_viewport().size_changed.connect(_fit_column)
	_fit_column()

	var paper := preload("res://scripts/notebook.gd").new()
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(paper)
	page_host = Control.new()
	page_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(page_host)

	screens.title = _build_title()
	screens.intro = _build_intro()
	screens.day = _build_day()
	screens.reveal = _build_reveal()
	screens.chapter = _build_chapter()
	screens["end"] = _build_end()
	var battle_view := preload("res://scripts/card_battle_view.gd").new()
	battle_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	battle_view.setup(display, body)
	battle_view.visible = false
	battle_view.finished.connect(_on_battle_done)
	page_host.add_child(battle_view)
	screens.battle = battle_view
	battle_view.help_requested.connect(func() -> void: _show_tutorial("story", Callable()))
	_build_overlays()
	editor = preload("res://scripts/editor_ui.gd").new()
	editor.set_anchors_preset(Control.PRESET_FULL_RECT)
	editor.visible = false
	editor.setup(func() -> void: _show_screen(screens.title))
	page_host.add_child(editor)
	wash = ColorRect.new()
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.color = Palette.MARKER
	wash.modulate.a = 0.0
	page_host.add_child(wash)
	input_shield = Control.new()
	input_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	input_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	input_shield.visible = false
	page_host.add_child(input_shield)
	_glitch = GlitchOverlay.new()
	_glitch.name = "Glitch"
	_glitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_glitch)
	_debug = DebugPanel.new()
	_debug.name = "DebugPanel"
	_debug.setup(_glitch, body)
	_debug.changed.connect(_sync_glitch_screen)
	_debug.flash_requested.connect(_on_debug_flash)
	_debug.room_requested.connect(_on_debug_room)
	_debug.clock_shift.connect(_on_debug_clock)
	_debug.mitya_requested.connect(_on_debug_mitya)
	_debug.rat_fight_requested.connect(_on_debug_rat)
	_glitch.overlay_settled.connect(_sync_glitch_screen)
	column.add_child(_debug)
	var room := preload("res://scripts/room_view.gd").new()
	room.name = "Room"
	room.setup(display, body)
	room.visible = false
	room.moved.connect(_on_room_move)
	room.looked.connect(_on_room_look)
	room.closed_look.connect(_on_room_back)
	room.acted.connect(_on_room_act)
	room.chosen.connect(_on_inspect_choice)
	room.mitya_picked.connect(_on_mitya)
	room.help_pressed.connect(func() -> void: _show_tutorial("story", Callable()))
	page_host.add_child(room)
	screens.room = room
	screens.editor = editor
	for key in ["title", "day", "reveal", "chapter", "end", "battle", "intro", "room"]:
		screens[key].visible = false


func _fit_column() -> void:
	column.offset_left = 0
	column.offset_top = 0
	column.offset_right = 0
	column.offset_bottom = 0


func _build_intro() -> Control:
	var screen := _screen()
	var box := _column(screen)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_body = _label("", 28, INK, body, HORIZONTAL_ALIGNMENT_LEFT)
	intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var plate := PanelContainer.new()
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(16))
	plate.add_child(intro_body)
	box.add_child(plate)
	intro_next = _button(Game.L("next"), true, 78)
	intro_next.pressed.connect(_intro_advance)
	box.add_child(intro_next)
	var skip := _button(Game.L("skip"), false, 64)
	skip_intro = skip
	skip.pressed.connect(func() -> void: _enter_story())
	box.add_child(skip)
	return screen


func _intro_lines() -> PackedStringArray:
	if Game.lang == "en":
		return PackedStringArray([
			"For weeks the courtyard has been wrong. The lights flicker on Tuesdays, the lift calls itself, and the queue at the corner shop has stopped arguing. They just stand there.",
			"The television still promised 'temporary difficulties'. Then the cashier went, then the queue, then the television. Something drips on the stairs, though the pipe looks whole.",
			"You are at home. Bolt, chain, peephole. In the hall there is a fossilised baguette: you cannot bite it anymore. You can still hit with it.",
			"If someone knocks, it is your call. Three short knocks have not killed anyone yet. You have not written down anything past three.",
		])
	return PackedStringArray([
		"Последние недели двор вёл себя неправильно. Свет мигал по вторникам, лифт вызывал себя сам, в очереди в «Пятёрочке» перестали спорить — просто стояли.",
		"По телевизору ещё обещали «временные трудности». Потом пропал продавец, потом очередь, потом сам телевизор. С лестницы иногда капает, хотя стояк вроде цел.",
		"Вы сидите дома. Засов, цепочка, глазок. В прихожей — окаменелый батон: его уже не откусить, им ещё можно ударить.",
		"Если постучат — решать вам. Три коротких ещё ни у кого не отнимали жизни. Больше трёх вы пока не записывали.",
	])


func _show_intro() -> void:
	var lines := _intro_lines()
	intro_index = clampi(intro_index, 0, lines.size() - 1)
	intro_body.text = lines[intro_index]
	intro_next.text = Game.L("go") if intro_index >= lines.size() - 1 else Game.L("next")
	_show_screen(screens.intro)


func _enter_story() -> void:
	if not Game.tutorial_story:
		_show_tutorial("story", _enter_story)
		return
	if not Game.start_picked:
		_show_start_pick()
		return
	if not Game.loadout_done and not Game.unlocked.is_empty():
		_show_loadout()
		return
	_show_day()


func _apply_chrome() -> void:
	if lang_button:
		lang_button.text = "EN" if Game.lang == "ru" else "RU"
	if title_a:
		title_a.text = Game.L("title_a")
	if title_b:
		title_b.text = Game.L("title_b")
	if title_tag:
		title_tag.text = str(Game.meta.get("tagline", ""))
	if start_button:
		start_button.text = Game.L("start")
	if edit_button:
		edit_button.text = Game.L("edit")
	if skip_intro:
		skip_intro.text = Game.L("skip")
	if tutorial_close:
		tutorial_close.text = Game.L("next")
	if and_then:
		and_then.text = Game.L("and_then")
	if sound_caption:
		sound_caption.text = Game.L("sounds")
	if music_caption:
		music_caption.text = Game.L("music")
	if day_stamp:
		day_stamp.text = Game.L("highlight")
	if reveal_stamp:
		reveal_stamp.text = Game.L("highlight")
	if chapter_kicker:
		chapter_kicker.text = Game.L("chapter_done")
	if end_fresh:
		end_fresh.text = Game.L("fresh")
	if end_same:
		end_same.text = Game.L("same_seed")
	for caption in stat_captions:
		caption.text = Game.stat_label(str(caption.get_meta("stat_id")))
	_refresh_mute()


func _toggle_lang() -> void:
	Game.lang = "en" if Game.lang == "ru" else "ru"
	Game._save_meta()
	Game._apply_lang_meta()
	_apply_chrome()
	if screens.has("battle"):
		screens.battle.call("apply_locale")
	if current == screens.day:
		_show_day()
	elif current == screens.intro:
		_show_intro()


func _build_overlays() -> void:
	tutorial_layer = Control.new()
	tutorial_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	tutorial_layer.visible = false
	tutorial_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_layer.add_child(dim)
	tutorial_image = TextureRect.new()
	tutorial_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	tutorial_image.offset_left = 12
	tutorial_image.offset_top = 12
	tutorial_image.offset_right = -12
	tutorial_image.offset_bottom = -90
	tutorial_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tutorial_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tutorial_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_layer.add_child(tutorial_image)
	var close := _button(Game.L("next"), true, 70)
	tutorial_close = close
	close.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	close.offset_top = -78
	close.offset_bottom = -8
	close.pressed.connect(_close_tutorial)
	tutorial_layer.add_child(close)
	add_child(tutorial_layer)
	offer_layer = Control.new()
	offer_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	offer_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	offer_layer.visible = false
	var offer_dim := ColorRect.new()
	offer_dim.color = Color(0, 0, 0, 0.72)
	offer_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	offer_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	offer_layer.add_child(offer_dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	offer_layer.add_child(center)
	offer_card = PanelContainer.new()
	offer_card.mouse_filter = Control.MOUSE_FILTER_STOP
	offer_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("171513")
	plate.border_color = Color("8f3b32")
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(16)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	plate.content_margin_top = 16
	plate.content_margin_bottom = 16
	offer_card.add_theme_stylebox_override("panel", plate)
	center.add_child(offer_card)
	var offer_box := VBoxContainer.new()
	offer_box.add_theme_constant_override("separation", 10)
	offer_box.alignment = BoxContainer.ALIGNMENT_CENTER
	offer_card.add_child(offer_box)
	var icon_host := CenterContainer.new()
	icon_host.custom_minimum_size = Vector2(0, 96)
	icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	offer_icon = TextureRect.new()
	offer_icon.custom_minimum_size = Vector2(84, 84)
	offer_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	offer_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	offer_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_host.add_child(offer_icon)
	offer_box.add_child(icon_host)
	offer_title = _label("", 28, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	offer_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer_blurb = _label("", 20, INK, body, HORIZONTAL_ALIGNMENT_CENTER)
	offer_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer_flavor = _label("", 18, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	offer_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer_box.add_child(offer_title)
	offer_box.add_child(offer_blurb)
	offer_box.add_child(offer_flavor)
	var offer_buttons := HBoxContainer.new()
	offer_buttons.add_theme_constant_override("separation", 8)
	var take := _button(Game.L("take"), true, 58)
	offer_take = take
	take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	take.autowrap_mode = TextServer.AUTOWRAP_OFF
	take.add_theme_font_size_override("font_size", 26)
	var leave := _button(Game.L("leave"), false, 58)
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.autowrap_mode = TextServer.AUTOWRAP_OFF
	leave.add_theme_font_size_override("font_size", 26)
	take.pressed.connect(func() -> void: _resolve_offer(-1))
	leave.pressed.connect(_resolve_leave)
	offer_buttons.add_child(take)
	offer_buttons.add_child(leave)
	offer_box.add_child(offer_buttons)
	for i in 3:
		var index := i
		var swap := _button("%s %d" % [Game.L("swap"), i + 1], false, 52)
		swap.visible = false
		swap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swap.pressed.connect(func() -> void: _resolve_offer(index))
		offer_swaps.append(swap)
		offer_box.add_child(swap)
	add_child(offer_layer)
	start_layer = Control.new()
	start_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	start_layer.visible = false
	var start_dim := ColorRect.new()
	start_dim.color = Color(0, 0, 0, 0.72)
	start_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	start_layer.add_child(start_dim)
	var start_center := CenterContainer.new()
	start_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_layer.add_child(start_center)
	var start_card := PanelContainer.new()
	start_card.custom_minimum_size = Vector2(320, 0)
	var start_plate := StyleBoxFlat.new()
	start_plate.bg_color = Color("171513")
	start_plate.border_color = Color("8f3b32")
	start_plate.set_border_width_all(3)
	start_plate.set_corner_radius_all(16)
	start_plate.content_margin_left = 16
	start_plate.content_margin_right = 16
	start_plate.content_margin_top = 16
	start_plate.content_margin_bottom = 16
	start_card.add_theme_stylebox_override("panel", start_plate)
	start_center.add_child(start_card)
	start_box = VBoxContainer.new()
	start_box.add_theme_constant_override("separation", 8)
	start_card.add_child(start_box)
	add_child(start_layer)
	_build_card_offer()
	loadout_layer = _overlay_panel()
	loadout_layer.add_child(_label("", 28, INK, display, HORIZONTAL_ALIGNMENT_CENTER))
	loadout_box = VBoxContainer.new()
	loadout_layer.add_child(loadout_box)
	var go := _button(Game.L("go"), true, 74)
	go.pressed.connect(func() -> void:
		Game.confirm_loadout()
		loadout_layer.visible = false
		_show_day()
	)
	loadout_layer.add_child(go)
	add_child(loadout_layer)


func _overlay_panel() -> Control:
	var layer := PanelContainer.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.offset_left = 24
	layer.offset_top = 80
	layer.offset_right = -24
	layer.offset_bottom = -80
	layer.visible = false
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("171513")
	plate.border_color = Color("8f3b32")
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(16)
	plate.content_margin_left = 18
	plate.content_margin_right = 18
	plate.content_margin_top = 18
	plate.content_margin_bottom = 18
	layer.add_theme_stylebox_override("panel", plate)
	return layer


func _show_tutorial(which: String, follow: Callable) -> void:
	tutorial_follow = follow
	var suffix := "_en" if Game.lang == "en" else ""
	var path := "res://art/tutorial/tutorial_%s%s.png" % [which, suffix]
	if not ResourceLoader.exists(path):
		path = "res://art/tutorial/tutorial_%s.png" % which
	tutorial_image.texture = load(path)
	tutorial_layer.visible = true
	move_child(tutorial_layer, get_child_count() - 1)


func _close_tutorial() -> void:
	tutorial_layer.visible = false
	if tutorial_image.texture and str(tutorial_image.texture.resource_path).find("match3") >= 0:
		Game.tutorial_match3 = true
	else:
		Game.tutorial_story = true
	Game._save_meta()
	var follow := tutorial_follow
	tutorial_follow = Callable()
	if follow.is_valid():
		follow.call()


func _show_start_pick() -> void:
	if start_box == null or Game.start_offers.is_empty():
		Game.start_picked = true
		_show_day()
		return
	for child in start_box.get_children():
		child.queue_free()
	var title := _label(Game.L("start_pick"), 28, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_box.add_child(title)
	var hint := _label(Game.L("start_pick_hint"), 18, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_box.add_child(hint)
	for i in Game.start_offers.size():
		var gear_id := str(Game.start_offers[i])
		var index := i
		var button := _button(Game.gear_text(gear_id, "name"), true, 72)
		button.add_theme_font_size_override("font_size", 26)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		var icon_path := str(Game.gear_by_id(gear_id).get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			button.icon = load(icon_path)
		button.pressed.connect(func() -> void:
			if Game.start_picked:
				return
			Game.pick_start(index)
			start_layer.visible = false
			_enter_story()
		)
		start_box.add_child(button)
		var blurb := _label(Game.gear_text(gear_id, "blurb"), 18, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		start_box.add_child(blurb)
	start_layer.visible = true
	move_child(start_layer, get_child_count() - 1)


func _show_loadout() -> void:
	for child in loadout_box.get_children():
		child.queue_free()
	loadout_box.add_child(_label(Game.L("loadout"), 30, INK, display, HORIZONTAL_ALIGNMENT_CENTER))
	loadout_box.add_child(_label(Game.L("loadout_hint"), 20, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER))
	loadout_box.add_child(_label(Game.L("weapon_row"), 22, MUTED, display, HORIZONTAL_ALIGNMENT_CENTER))
	for id in Game.unlocked:
		var gear_id := str(id)
		if not Game._is_weapon_gear(gear_id):
			continue
		var chosen := Game.held_weapon == gear_id
		var button := _button(Game.gear_text(gear_id, "name"), chosen, 52)
		button.add_theme_font_size_override("font_size", 26)
		button.add_theme_color_override("font_color", PAPER)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 36)
		var icon_path := str(Game.gear_by_id(gear_id).get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			button.icon = load(icon_path)
		button.pressed.connect(func() -> void:
			Game.toggle_loadout(gear_id)
			_show_loadout()
		)
		loadout_box.add_child(button)
	var gear_pass := 0
	for id in Game.unlocked:
		var gear_id := str(id)
		var weapon_pick := Game._is_weapon_gear(gear_id)
		if weapon_pick:
			continue
		if gear_pass == 0:
			loadout_box.add_child(_label(Game.L("slots"), 22, MUTED, display, HORIZONTAL_ALIGNMENT_CENTER))
			gear_pass = 1
		var chosen := Game.equipped.has(gear_id)
		var button := _button(Game.gear_text(gear_id, "name"), chosen, 52)
		button.add_theme_font_size_override("font_size", 26)
		button.add_theme_color_override("font_color", PAPER)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 36)
		var icon_path := str(Game.gear_by_id(gear_id).get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			button.icon = load(icon_path)
		button.pressed.connect(func() -> void:
			Game.toggle_loadout(gear_id)
			_show_loadout()
		)
		loadout_box.add_child(button)
	loadout_layer.visible = true
	move_child(loadout_layer, get_child_count() - 1)


func _open_offer() -> void:
	if Game.offer_id == "":
		return
	var inner := clampf(get_viewport_rect().size.x - 48.0, 240.0, 400.0)
	if offer_card:
		offer_card.custom_minimum_size = Vector2(inner, 0)
	for lab in [offer_title, offer_blurb, offer_flavor]:
		if lab:
			lab.custom_minimum_size = Vector2(inner - 32.0, 0)
	offer_title.text = Game.gear_text(Game.offer_id, "name")
	offer_blurb.text = Game.gear_text(Game.offer_id, "blurb")
	offer_flavor.text = Game.gear_text(Game.offer_id, "line")
	var icon_path := str(Game.gear_by_id(Game.offer_id).get("icon", ""))
	if offer_icon:
		offer_icon.texture = load(icon_path) if icon_path != "" and ResourceLoader.exists(icon_path) else null
	var weapon_offer := Game._is_weapon_gear(Game.offer_id)
	var full := not weapon_offer and Game.equipped.size() >= 3 and not Game.equipped.has(Game.offer_id)
	if full:
		offer_flavor.text += "\n" + Game.L("offer_full")
	if offer_take:
		offer_take.visible = not full
		offer_take.text = Game.L("take")
	for i in offer_swaps.size():
		offer_swaps[i].visible = full
		offer_swaps[i].text = "%s %d" % [Game.L("swap"), i + 1]
	offer_layer.visible = true
	move_child(offer_layer, get_child_count() - 1)


func _resolve_offer(index: int) -> void:
	if Game.equipped.size() < 3:
		Game.take_offer(-1)
	else:
		Game.take_offer(index)
	if Game.equipped.size() > 3:
		Game.equipped.resize(3)
	offer_layer.visible = false
	if Game.chapter_break:
		Game.advance_chapter()
	_show_day()


func _resolve_leave() -> void:
	Game.leave_offer()
	offer_layer.visible = false
	if Game.chapter_break:
		Game.advance_chapter()
		_show_day()


func _intro_advance() -> void:
	Sfx.note_input()
	var lines := _intro_lines()
	if intro_index >= lines.size() - 1:
		_enter_story()
		return
	intro_index += 1
	_show_intro()


func _build_title() -> Control:
	var screen := _screen()
	var box := _column(screen)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var art := _art_host(220)
	box.add_child(art)
	var title_photo := _photo_in(art)
	_present_photo(title_photo, "res://art/hero.webp", false)
	title_a = _label(Game.L("title_a"), 68, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	title_b = _label(Game.L("title_b"), 96, BLOOD, display, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title_a)
	box.add_child(title_b)
	_bind_title_hold(title_a)
	_bind_title_hold(title_b)
	title_tag = _label(str(Game.meta.get("tagline", "")), 28, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	title_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title_tag)
	start_button = _button(Game.L("start"), true, 78)
	lang_button = _button("EN" if Game.lang == "ru" else "RU", false, 64)
	lang_button.pressed.connect(_toggle_lang)
	lang_button.pressed.connect(_poke_glitch)
	start_button.pressed.connect(_on_start)
	start_button.pressed.connect(_poke_glitch)
	box.add_child(lang_button)
	box.add_child(start_button)
	continue_button = _button(Game.L("continue"), false, 72)
	continue_button.pressed.connect(_on_continue)
	continue_button.pressed.connect(_poke_glitch)
	box.add_child(continue_button)
	edit_button = _button(Game.L("edit"), false, 72)
	var edit := edit_button
	edit.pressed.connect(_open_editor)
	edit.pressed.connect(_poke_glitch)
	box.add_child(edit)
	var mute := _button("", false)
	mute.custom_minimum_size = Vector2(0, 64)
	mute.pressed.connect(_on_mute)
	mute.pressed.connect(_poke_glitch)
	mute_buttons.append(mute)
	box.add_child(mute)
	box.add_child(_volume_row())
	_refresh_mute()
	return screen


func _build_day() -> Control:
	var screen := _screen()
	var box := _column(screen)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	day_title = _label("Глава 1 · Пока дом дышит · День 01", 26, INK, display, HORIZONTAL_ALIGNMENT_LEFT)
	day_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	day_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	day_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	day_title.clip_text = false
	top.add_child(day_title)
	var help := _button("?", false, 56)
	help.custom_minimum_size = Vector2(64, 56)
	help.pressed.connect(func() -> void: _show_tutorial("story", Callable()))
	top.add_child(help)
	var mute := _button(Game.L("sound"), false, 56)
	mute.autowrap_mode = TextServer.AUTOWRAP_OFF
	mute.clip_text = false
	mute.add_theme_font_size_override("font_size", 22)
	mute.custom_minimum_size = Vector2(148, 72)
	mute.pressed.connect(_on_mute)
	mute_buttons.append(mute)
	top.add_child(mute)
	box.add_child(top)
	day_path = _label("", 20, MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
	day_path.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(day_path)
	box.add_child(_stat_row())
	var art := _art_host(420)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.size_flags_stretch_ratio = 1.35
	day_art = art
	day_photo = _photo_in(art)
	day_stamp = _stamp(art)
	box.add_child(art)
	var text_panel := PanelContainer.new()
	text_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_panel.size_flags_stretch_ratio = 0.85
	text_panel.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(14))
	day_text = _rich(28)
	day_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	day_text.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_skip_type()
	)
	text_panel.add_child(day_text)
	box.add_child(text_panel)
	choice_a = _button("…", true)
	choice_a.pressed.connect(func() -> void: _on_choice("a"))
	choice_b = _button("…", false)
	choice_b.pressed.connect(func() -> void: _on_choice("b"))
	box.add_child(choice_a)
	box.add_child(choice_b)
	return screen


func _build_reveal() -> Control:
	var screen := _screen()
	var box := _column(screen)
	and_then = _label(Game.L("and_then"), 28, BLOOD, display, HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(and_then)
	reveal_path = _label("", 20, MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
	reveal_path.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(reveal_path)
	var art := _art_host(360)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reveal_art = art
	reveal_photo = _photo_in(art)
	reveal_stamp = _stamp(art)
	box.add_child(art)
	reveal_text = _rich(36)
	reveal_text.custom_minimum_size = Vector2(0, 160)
	reveal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reveal_text.size_flags_stretch_ratio = 0.8
	box.add_child(reveal_text)
	delta_box = HBoxContainer.new()
	delta_box.alignment = BoxContainer.ALIGNMENT_CENTER
	delta_box.add_theme_constant_override("separation", 16)
	box.add_child(delta_box)
	reveal_notes = _label("", 22, AMBER, body, HORIZONTAL_ALIGNMENT_CENTER)
	reveal_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(reveal_notes)
	next_button = _button(Game.L("next"), true)
	next_button.pressed.connect(_on_next)
	box.add_child(next_button)
	return screen


func _build_end() -> Control:
	var screen := _screen()
	var box := _column(screen)
	end_kicker = _label("ОТКРОЕШЬ ДВЕРЬ?", 26, BLOOD, display, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(end_kicker)
	end_day = _label("14", 92, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(end_day)
	end_title = _label("", 46, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_title)
	end_rule = ColorRect.new()
	end_rule.custom_minimum_size = Vector2(0, 3)
	end_rule.color = BLOOD
	box.add_child(end_rule)
	end_line = _label("", 26, INK, body, HORIZONTAL_ALIGNMENT_CENTER)
	end_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_line)
	var art := _art_host(200)
	end_photo = _photo_in(art)
	end_mark = _label("✗", 140, BLOOD, display, HORIZONTAL_ALIGNMENT_CENTER)
	end_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(end_mark)
	box.add_child(art)
	end_bits = VBoxContainer.new()
	end_bits.add_theme_constant_override("separation", 4)
	box.add_child(end_bits)
	end_stats = HBoxContainer.new()
	end_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	end_stats.add_theme_constant_override("separation", 14)
	box.add_child(end_stats)
	end_seed = _label("", 16, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(end_seed)
	end_again = _button(Game.L("retry"), true, 74)
	end_again.pressed.connect(_on_retry_chapter)
	box.add_child(end_again)
	end_fresh = _button(Game.L("fresh"), false, 74)
	end_fresh.pressed.connect(_on_start)
	box.add_child(end_fresh)
	end_same = _button(Game.L("same_seed"), false, 74)
	end_same.pressed.connect(_on_same_seed)
	box.add_child(end_same)
	var home := _button(Game.L("home"), false, 74)
	home.pressed.connect(func() -> void: _show_screen(screens.title))
	box.add_child(home)
	return screen


func _build_chapter() -> Control:
	var screen := _screen()
	var box := _column(screen)
	chapter_kicker = _label(Game.L("chapter_done"), 28, BLOOD, display, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(chapter_kicker)
	chapter_number = _label("1", 96, BLOOD, display, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(chapter_number)
	chapter_name = _label("Пока дом дышит", 48, INK, display, HORIZONTAL_ALIGNMENT_CENTER)
	chapter_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(chapter_name)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 3)
	rule.color = BLOOD
	box.add_child(rule)
	chapter_line = _label("", 26, INK, body, HORIZONTAL_ALIGNMENT_CENTER)
	chapter_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(chapter_line)
	var art := _art_host(240)
	var photo := _photo_in(art)
	photo.name = "ChapterPhoto"
	box.add_child(art)
	chapter_bits = VBoxContainer.new()
	chapter_bits.add_theme_constant_override("separation", 4)
	box.add_child(chapter_bits)
	chapter_stats = HBoxContainer.new()
	chapter_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	chapter_stats.add_theme_constant_override("separation", 14)
	box.add_child(chapter_stats)
	chapter_next = _button(Game.L("next"), true)
	chapter_next.pressed.connect(_on_chapter_next)
	box.add_child(chapter_next)
	return screen


func _screen() -> Control:
	var screen := MarginContainer.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("margin_left", 28)
	screen.add_theme_constant_override("margin_right", 28)
	screen.add_theme_constant_override("margin_top", 22)
	screen.add_theme_constant_override("margin_bottom", 18)
	page_host.add_child(screen)
	return screen


func _column(screen: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(box)
	return box


func _art_host(min_h: float) -> Control:
	var host := Panel.new()
	host.custom_minimum_size = Vector2(0, min_h)
	host.clip_contents = true
	host.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").panel(12))
	return host


func _stamp(host: Control) -> Label:
	var stamp := _label(Game.L("highlight"), 26, BLOOD, display, HORIZONTAL_ALIGNMENT_RIGHT)
	stamp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stamp.offset_left = -196
	stamp.offset_top = 14
	stamp.offset_right = -18
	stamp.offset_bottom = 46
	stamp.rotation_degrees = -6
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.visible = false
	host.add_child(stamp)
	return stamp


func _frame_art(host: Panel, highlight: bool) -> void:
	if host == null:
		return
	var style := host.get_theme_stylebox("panel")
	if style == null:
		return
	var copy := style.duplicate() as StyleBoxTexture
	if copy == null:
		return
	copy.modulate_color = Color(1.22, 0.74, 0.68) if highlight else Color.WHITE
	host.add_theme_stylebox_override("panel", copy)


func _photo_in(host: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ink_photo.gdshader")
	mat.set_shader_parameter("ink", Palette.INK)
	mat.set_shader_parameter("marker", Palette.MARKER)
	rect.material = mat
	host.add_child(rect)
	return rect


func _present_photo(rect: TextureRect, path: String, motion: bool) -> void:
	if rect == null:
		return
	var changed := str(rect.get_meta("path", "")) != path
	rect.set_meta("path", path)
	var texture: Texture2D = null
	if path != "" and (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		texture = load(path)
	rect.texture = texture
	if not motion:
		rect.modulate.a = 1.0
		rect.position = Vector2.ZERO
		rect.rotation_degrees = 0.0
		return
	rect.pivot_offset = rect.size * 0.5
	if rect.pivot_offset == Vector2.ZERO:
		rect.pivot_offset = Vector2(180, 160)
	if changed:
		rect.modulate.a = 0.0
		rect.position = Vector2(randf_range(-8, 8), 6)
		rect.rotation_degrees = randf_range(-0.8, 0.8)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(rect, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rect, "position", Vector2.ZERO, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rect, "rotation_degrees", 0.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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


func _rich(size: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = false
	label.scroll_active = true
	label.selection_enabled = false
	label.context_menu_enabled = false
	label.shortcut_keys_enabled = false
	label.fit_content = false
	label.scroll_following = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("normal_font", body)
	label.add_theme_font_size_override("normal_font_size", size)
	label.add_theme_color_override("default_color", INK)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	return label


func _button(text: String, primary: bool, height: int = 92) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0, height)
	button.add_theme_font_override("font", display)
	button.add_theme_font_size_override("font_size", 34)
	button.add_theme_stylebox_override("normal", _button_style(primary, false))
	button.add_theme_stylebox_override("hover", _button_style(primary, true))
	button.add_theme_stylebox_override("pressed", _button_style(primary, true))
	button.add_theme_stylebox_override("focus", _button_style(primary, true))
	button.add_theme_stylebox_override("disabled", _button_style(false, false))
	button.add_theme_color_override("font_color", PAPER if primary else INK)
	button.add_theme_color_override("font_hover_color", PAPER if primary else BLOOD)
	button.add_theme_color_override("font_pressed_color", PAPER if primary else BLOOD)
	button.add_theme_color_override("font_focus_color", PAPER if primary else INK)
	button.add_theme_color_override("font_disabled_color", MUTED)
	return button


func _button_style(primary: bool, hot: bool) -> StyleBoxTexture:
	var style: StyleBoxTexture = preload("res://scripts/chalk_style.gd").button(14)
	if primary or hot:
		style.modulate_color = Color(1.08, 0.9, 0.86)
	return style


func _stat_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icons := {
		"food": "res://art/ui/stat_food.png",
		"health": "res://art/ui/stat_health.png",
		"sanity": "res://art/ui/stat_sanity.png",
		"ammo": "res://art/ui/stat_ammo.png",
	}
	for id in Game.STAT_ORDER:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", preload("res://scripts/chalk_style.gd").button(6))
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 4)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_path := str(icons.get(id, ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			icon.texture = load(icon_path)
		line.add_child(icon)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var number := _label("0", 32, INK, display, HORIZONTAL_ALIGNMENT_LEFT)
		stat_numbers[id] = number
		stat_labels.append({"id": id, "label": number})
		stack.add_child(number)
		var name := _label(Game.stat_label(id), 16, MUTED, body, HORIZONTAL_ALIGNMENT_LEFT)
		name.set_meta("stat_id", id)
		stat_captions.append(name)
		stack.add_child(name)
		line.add_child(stack)
		cell.add_child(line)
		row.add_child(cell)
	return row


func _volume_row() -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var sounds := _slider_line(Game.L("sounds"), Sfx.volume, func(value: float) -> void:
		Sfx.set_volume(value)
	)
	sound_caption = sounds[0]
	row.add_child(sounds[1])
	var music := _slider_line(Game.L("music"), Sfx.music_volume, func(value: float) -> void:
		Sfx.set_music_volume(value)
	)
	music_caption = music[0]
	row.add_child(music[1])
	return row


func _slider_line(caption: String, current: float, apply: Callable) -> Array:
	var line := VBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	var caption_label := _label(caption, 20, MUTED, body, HORIZONTAL_ALIGNMENT_CENTER)
	line.add_child(caption_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = current * 100.0
	slider.custom_minimum_size = Vector2(0, 36)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gate := {"on": false}
	slider.value_changed.connect(func(value: float) -> void:
		if not gate.on:
			return
		Sfx.note_input()
		apply.call(value / 100.0)
	)
	slider.tree_entered.connect(func() -> void:
		slider.set_value_no_signal(current * 100.0)
		gate.on = true
	)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		Sfx.note_input()
		Sfx.play("ui/tap", -6.0)
	)
	line.add_child(slider)
	return [caption_label, line]


func _tint_stat(number: Label, id: String, value: int) -> void:
	var low := value <= 8 if id == "health" else value <= 1
	number.add_theme_color_override("font_color", BLOOD if low else INK)


func _refresh_stats(animate: bool = false) -> void:
	for entry in stat_labels:
		var id := str(entry.get("id", ""))
		var number: Label = entry.get("label")
		if number == null or not is_instance_valid(number):
			continue
		var value := int(Game.stats.get(id, 0))
		var previous := int(number.get_meta("shown", value))
		number.set_meta("shown", value)
		stat_shown[id] = value
		var tween_key := str(number.get_instance_id())
		if stat_tweens.has(tween_key) and stat_tweens[tween_key] != null:
			(stat_tweens[tween_key] as Tween).kill()
		if not animate or previous == value:
			number.text = _stat_text(id, value)
			_tint_stat(number, id, value)
			continue
		var tween := create_tween()
		stat_tweens[tween_key] = tween
		var stat_id := id
		var label := number
		tween.tween_method(func(shown: float) -> void:
			if not is_instance_valid(label):
				return
			var shown_now := int(round(shown))
			label.text = _stat_text(stat_id, shown_now)
			_tint_stat(label, stat_id, shown_now)
		, float(previous), float(value), 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		label.pivot_offset = label.size * 0.5
		var settle := create_tween()
		settle.tween_property(label, "scale", Vector2(1.06, 1.06), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		settle.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _soft_reaction(bad: bool, leaf: TextureRect = null) -> void:
	if leaf == null:
		leaf = reveal_photo if reveal_photo != null else day_photo
	if leaf != null:
		leaf.pivot_offset = leaf.size * 0.5 if leaf.size != Vector2.ZERO else Vector2(180, 140)
		var tilt := 0.7 if bad else 0.3
		var sway := create_tween()
		sway.tween_property(leaf, "rotation_degrees", tilt, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sway.tween_property(leaf, "rotation_degrees", -tilt * 0.45, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sway.tween_property(leaf, "rotation_degrees", 0.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not bad or wash == null:
		return
	wash.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(wash, "modulate:a", 0.08, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(wash, "modulate:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _pop(node: Control) -> void:
	node.modulate.a = 0.0
	node.pivot_offset = node.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "scale", Vector2(1.04, 1.04), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(node, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show_screen(screen: Control) -> void:
	if screen == null:
		return
	var force := transition_force
	var mid := transition_mid
	transition_force = false
	transition_mid = Callable()
	if current == screen and not force:
		_interrupt_transition()
		_finish_transition(screen, null)
		return
	_interrupt_transition()
	_pending_mid = mid if force else Callable()
	var previous := current
	transition_token += 1
	var token := transition_token
	var delay := 0.0
	var out_t := 0.3
	var in_t := 0.3
	var mode := 0
	var glitch_t := 0.0
	var strength := 1.0
	var boot := previous == null or not is_instance_valid(previous)
	if boot and _debug != null:
		in_t = clampf(_debug.fade_in, 0.0, 1.5)
	elif _debug != null:
		var spec: Dictionary = _debug.roll_transition()
		delay = clampf(float(spec["delay"]), 0.0, 2.0)
		out_t = clampf(float(spec["out"]), 0.0, 1.5)
		in_t = clampf(float(spec["in"]), 0.0, 1.5)
		mode = clampi(int(spec["mode"]), 0, 2)
		glitch_t = clampf(float(spec["glitch"]), 0.0, 3.0)
		strength = clampf(float(spec["strength"]), 0.0, 2.0)
	_lock_input()
	if screen == screens.title:
		_refresh_title()
	if boot:
		screen.visible = true
		current = screen
		if in_t <= 0.001:
			screen.modulate.a = 1.0
			_finish_transition(screen, null)
			return
		screen.modulate.a = 0.0
		var boot_in := create_tween()
		screen_tween = boot_in
		boot_in.tween_property(screen, "modulate:a", 1.0, in_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		boot_in.tween_callback(func() -> void:
			if token != transition_token:
				return
			_finish_transition(screen, null)
		)
		return
	var tween := create_tween()
	screen_tween = tween
	if delay > 0.001:
		tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		_begin_leave(screen, previous, token, mode, out_t, in_t, glitch_t, strength)
	)


func _lock_input() -> void:
	input_locked = true
	if input_shield == null:
		return
	input_shield.visible = true
	page_host.move_child(input_shield, page_host.get_child_count() - 1)


func _unlock_input() -> void:
	input_locked = false
	if input_shield != null:
		input_shield.visible = false


func _interrupt_transition() -> void:
	transition_token += 1
	if screen_tween != null and is_instance_valid(screen_tween) and screen_tween.is_valid():
		var dying := screen_tween
		screen_tween = null
		dying.kill()
	# Прерванный кроссфейд не должен оставлять видимый экран на нуле.
	_restore_visible_screen()


func _begin_leave(screen: Control, previous: Control, token: int, mode: int, out_t: float, in_t: float, glitch_t: float, strength: float) -> void:
	if token != transition_token or not is_inside_tree():
		return
	var fade_alpha := mode != 1
	var burst_on := false
	if mode != 0 and glitch_t >= 0.02 and _glitch != null:
		burst_on = _glitch.play_transition(glitch_t, strength)
		if not burst_on:
			fade_alpha = true
	elif mode == 1:
		fade_alpha = true
	var tail := 0.0
	if burst_on:
		tail = maxf(0.0, glitch_t - out_t - in_t)
	if fade_alpha and out_t > 0.001 and is_instance_valid(previous):
		var fade_out := create_tween()
		screen_tween = fade_out
		fade_out.tween_property(previous, "modulate:a", 0.0, out_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fade_out.tween_callback(func() -> void: _swap_in(screen, previous, token, fade_alpha, in_t, tail))
		return
	if out_t > 0.001 and is_instance_valid(previous):
		var hold := create_tween()
		screen_tween = hold
		hold.tween_interval(out_t)
		hold.tween_callback(func() -> void: _swap_in(screen, previous, token, fade_alpha, in_t, tail))
		return
	_swap_in(screen, previous, token, fade_alpha, in_t, tail)


func _swap_in(screen: Control, previous: Control, token: int, fade_alpha: bool, in_t: float, tail: float) -> void:
	if token != transition_token or not is_inside_tree():
		return
	if _pending_mid.is_valid():
		var mid := _pending_mid
		_pending_mid = Callable()
		mid.call()
	if is_instance_valid(previous) and previous != screen:
		previous.visible = false
		previous.modulate.a = 1.0
	screen.visible = true
	current = screen
	_sync_glitch_screen()
	if fade_alpha and in_t > 0.001:
		screen.modulate.a = 0.0
		var fade_in := create_tween()
		screen_tween = fade_in
		fade_in.tween_property(screen, "modulate:a", 1.0, in_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fade_in.tween_callback(func() -> void:
			if token != transition_token:
				return
			_after_visual(screen, previous, token, tail)
		)
		return
	screen.modulate.a = 1.0
	if in_t > 0.001:
		var hold := create_tween()
		screen_tween = hold
		hold.tween_interval(in_t)
		hold.tween_callback(func() -> void:
			if token != transition_token:
				return
			_after_visual(screen, previous, token, tail)
		)
		return
	_after_visual(screen, previous, token, tail)


func _after_visual(screen: Control, previous: Control, token: int, tail: float) -> void:
	if token != transition_token or not is_inside_tree():
		return
	if tail > 0.001:
		var hold := create_tween()
		screen_tween = hold
		hold.tween_interval(tail)
		hold.tween_callback(func() -> void:
			if token != transition_token:
				return
			_finish_transition(screen, previous)
		)
		return
	_finish_transition(screen, previous)


func _finish_transition(screen: Control, previous: Control) -> void:
	screen_tween = null
	if previous != null and previous != screen and is_instance_valid(previous):
		previous.visible = false
		previous.modulate.a = 1.0
	current = screen
	_restore_visible_screen()
	_unlock_input()
	_sync_glitch_screen()


func _sync_glitch_screen() -> void:
	if _glitch == null or _debug == null:
		return
	var kind := _screen_kind(current)
	_debug.tune_for(kind)
	if _glitch.in_transition():
		return
	_glitch.set_live(_debug.wants(kind))
	if current == screens.get("room") and current != null:
		current.call("apply_light")


func _screen_kind(screen: Control) -> String:
	if screen == screens.title:
		return "menu"
	if screen == screens.day or screen == screens.reveal or screen == screens.get("room"):
		return "cards"
	if screen == screens.battle:
		return "battle"
	return ""


func _on_debug_flash() -> void:
	if _glitch == null or _debug == null:
		return
	_debug.tune_for(_screen_kind(current))
	_glitch.preview()


func _bind_title_hold(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.gui_input.connect(_on_title_gui)


func _on_title_gui(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_set_title_hold((event as InputEventMouseButton).pressed)
	elif event is InputEventScreenTouch:
		_set_title_hold((event as InputEventScreenTouch).pressed)


func _set_title_hold(down: bool) -> void:
	if down:
		_pressing_title = true
		_press_left = 1.5
	else:
		_pressing_title = false


func _web_href() -> String:
	if not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("String(window.location.href)", true))


func _poke_glitch() -> void:
	if _glitch == null:
		return
	_glitch.poke()


func _capture_glitch(profile: String) -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var guard := 0
	while input_locked and guard < 90:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame
	_fit_column()
	if _glitch == null:
		get_tree().quit(1)
		return
	_glitch.set_live(true)
	_glitch.debug_hold(profile)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := OS.get_environment("DOOR_GLITCH_OUT")
	if path == "":
		path = "user://glitch.png"
	var err := image.save_png(path)
	print("GLITCH_SHOT ", profile, " ", path, " ", err, " ", image.get_size())
	get_tree().quit(0 if err == OK else 1)


func _capture_debug(which: String) -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame
	_fit_column()
	if _debug == null or _glitch == null:
		get_tree().quit(1)
		return
	_debug.unlock(false)
	match which:
		"panel", "panel-mid", "panel-end":
			_debug.reset()
			_debug.open_panel()
		"cards":
			_debug.reset()
			_debug.cards_on = true
			_debug.commit()
			Game.reduce_motion = false
			Game.start_run(7)
			Game.lang = "ru"
			Game._apply_lang_meta()
			_show_day()
			_skip_type()
		"battle":
			_debug.reset()
			_debug.battle_on = true
			_debug.commit()
			Game.reduce_motion = false
			Game.tutorial_story = true
			Game.tutorial_match3 = true
			Game.start_run(4)
			Game.lang = "ru"
			Game._apply_lang_meta()
			Game.chapter = 1
			Game.battle = preload("res://scripts/battle.gd").new()
			Game.battle.start(Game, {"enemy": "pigeon", "subtype": "a"})
			screens.battle.call("refresh")
			_show_screen(screens.battle)
		_:
			get_tree().quit(1)
			return
	guard = 0
	while input_locked and guard < 240:
		await get_tree().process_frame
		guard += 1
	await get_tree().create_timer(0.15).timeout
	_fit_column()
	if which == "panel-mid":
		_debug.set_scroll(0.34)
	elif which == "panel-end":
		_debug.set_scroll(1.0)
	await get_tree().process_frame
	if which == "cards":
		_glitch.debug_hold("wave")
	elif which == "battle":
		_glitch.max_intensity = 1.0
		_glitch.debug_hold("wave")
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := OS.get_environment("DOOR_GLITCH_OUT")
	if path == "":
		path = "user://debug.png"
	var err := image.save_png(path)
	print("DEBUG_SHOT ", which, " ", path, " ", err, " ", image.get_size(), " filter ", _glitch.mouse_filter)
	get_tree().quit(0 if err == OK else 1)


func _check_weights() -> bool:
	_debug.fade_chance = 0.0
	_debug.glitch_chance = 0.0
	_debug.both_chance = 0.0
	if int(_debug.roll_transition()["mode"]) != 0:
		_check_fail("zero weights")
		return false
	_debug.both_chance = 100.0
	var both_pack: Dictionary = _debug.roll_transition()
	if int(both_pack["mode"]) != 2 or not is_equal_approx(float(both_pack["out"]), _debug.both_out):
		_check_fail("both weight")
		return false
	_debug.fade_chance = 50.0
	_debug.glitch_chance = 50.0
	_debug.both_chance = 0.0
	var saw_fade := false
	var saw_glitch := false
	for _i in 80:
		var rolled := int(_debug.roll_transition()["mode"])
		if rolled == 0:
			saw_fade = true
		elif rolled == 1:
			saw_glitch = true
		else:
			_check_fail("weight leaked")
			return false
	if not saw_fade or not saw_glitch or not is_equal_approx(_debug._share(50.0), 50.0):
		_check_fail("weights unbalanced")
		return false
	return true


func _check_migration() -> bool:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	if cfg.has_section("debug"):
		cfg.erase_section("debug")
	cfg.set_value("debug", "unlocked", true)
	cfg.set_value("debug", "transition", 1)
	cfg.set_value("debug", "card_delay", 0.4)
	cfg.set_value("debug", "fade_out", 0.2)
	cfg.set_value("debug", "fade_in", 0.3)
	cfg.set_value("debug", "glitch_mul", 1.4)
	cfg.set_value("debug", "menu", true)
	cfg.set_value("audio", "probe", 1)
	cfg.save("user://settings.cfg")
	_debug._load()
	if not is_equal_approx(_debug.glitch_chance, 100.0) or not is_equal_approx(_debug.fade_chance, 0.0) or not is_equal_approx(_debug.both_chance, 0.0):
		_check_fail("migrate glitch weight")
		return false
	if not is_equal_approx(_debug.glitch_delay, 0.4) or not is_equal_approx(_debug.glitch_duration, 0.5) or not is_equal_approx(_debug.glitch_strength, 1.4):
		_check_fail("migrate glitch params")
		return false
	if not is_equal_approx(_debug.fade_out, 0.2) or not is_equal_approx(_debug.glitch_mul, 1.4) or not _debug.menu_on:
		_check_fail("migrate kept fade and global")
		return false
	cfg.set_value("debug", "transition", 2)
	if cfg.has_section_key("debug", "fade_chance"):
		cfg.erase_section_key("debug", "fade_chance")
	cfg.save("user://settings.cfg")
	_debug._load()
	if not is_equal_approx(_debug.both_chance, 100.0) or not is_equal_approx(_debug.both_out, 0.2) or not is_equal_approx(_debug.both_duration, 0.5):
		_check_fail("migrate both")
		return false
	cfg.set_value("debug", "transition", 0)
	if cfg.has_section_key("debug", "fade_chance"):
		cfg.erase_section_key("debug", "fade_chance")
	cfg.save("user://settings.cfg")
	_debug._load()
	if not is_equal_approx(_debug.fade_chance, 100.0) or not is_equal_approx(_debug.fade_delay, 0.4) or not is_equal_approx(_debug.glitch_chance, 0.0):
		_check_fail("migrate fade")
		return false
	return true


func _debug_self_check() -> void:
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	if _debug == null or _glitch == null:
		_check_fail("no panel")
		return
	Game.reduce_motion = false
	_debug.unlock(false)
	if _glitch.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_check_fail("mouse filter")
		return
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("audio", "probe", 1)
	cfg.save("user://settings.cfg")
	if not _check_weights():
		return
	if not _check_migration():
		return
	_debug.fade_chance = 0.0
	_debug.glitch_chance = 100.0
	_debug.both_chance = 0.0
	_debug.glitch_delay = 0.12
	_debug.glitch_duration = 0.40
	_debug.glitch_strength = 1.0
	_debug.cards_on = true
	_debug.battle_on = false
	_debug.commit()
	_show_screen(screens.day)
	await get_tree().create_timer(0.05).timeout
	if not input_locked:
		_check_fail("delay did not lock")
		return
	await get_tree().create_timer(0.16).timeout
	if not _glitch.in_transition():
		_check_fail("glitch transition did not start")
		return
	if not input_locked:
		_check_fail("unlocked during burst")
		return
	await get_tree().create_timer(0.55).timeout
	if input_locked:
		_check_fail("stuck locked")
		return
	var opaque := _opaque_problem("after glitch card")
	if opaque != "":
		_check_fail(opaque)
		return
	if not _glitch.live:
		_check_fail("cards glitch off")
		return
	if not _glitch.in_transition() and _glitch.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_check_fail("cards filter")
		return
	cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		_check_fail("settings missing")
		return
	if int(cfg.get_value("audio", "probe", 0)) != 1:
		_check_fail("audio section lost")
		return
	if not is_equal_approx(float(cfg.get_value("debug", "glitch_delay", -1)), 0.12):
		_check_fail("delay not saved")
		return
	if cfg.has_section_key("debug", "card_delay") or cfg.has_section_key("debug", "transition"):
		_check_fail("old keys kept")
		return
	_debug.glitch_duration = 0.0
	_debug.glitch_delay = 0.0
	_debug.glitch_chance = 100.0
	_debug.fade_chance = 0.0
	_debug.both_chance = 0.0
	_debug.battle_on = true
	_debug.commit()
	_show_screen(screens.battle)
	await get_tree().create_timer(0.15).timeout
	if input_locked:
		_check_fail("zero duration locked")
		return
	opaque = _opaque_problem("zero duration")
	if opaque != "":
		_check_fail(opaque)
		return
	if _glitch.mouse_filter != Control.MOUSE_FILTER_IGNORE or not _glitch.live:
		_check_fail("battle filter")
		return
	_debug.fade_chance = 100.0
	_debug.glitch_chance = 0.0
	_debug.both_chance = 0.0
	_debug.fade_out = 1.2
	_debug.fade_in = 1.2
	_debug.fade_delay = 0.3
	_debug.commit()
	_show_screen(screens.title)
	await get_tree().create_timer(0.08).timeout
	_debug.fade_out = 0.06
	_debug.fade_in = 0.06
	_debug.fade_delay = 0.0
	_debug.commit()
	_show_screen(screens.day)
	var mid := _black_problem("interrupt")
	if mid != "":
		_check_fail(mid)
		return
	await get_tree().create_timer(0.35).timeout
	if input_locked:
		_check_fail("interrupt stuck")
		return
	opaque = _opaque_problem("after interrupt")
	if opaque != "":
		_check_fail(opaque)
		return
	Game.reduce_motion = true
	_debug.fade_chance = 0.0
	_debug.glitch_chance = 100.0
	_debug.both_chance = 0.0
	_debug.glitch_delay = 0.0
	_debug.glitch_duration = 0.30
	_debug.commit()
	_show_screen(screens.reveal)
	await get_tree().create_timer(0.05).timeout
	if _glitch.in_transition():
		_check_fail("reduce_motion lost")
		return
	await get_tree().create_timer(0.5).timeout
	opaque = _opaque_problem("reduce motion")
	if opaque != "":
		_check_fail(opaque)
		return
	Game.reduce_motion = false
	_debug.reset()
	if not is_equal_approx(_debug.fade_chance, 57.0) or not is_equal_approx(_debug.glitch_chance, 12.0) or not is_equal_approx(_debug.both_chance, 25.0):
		_check_fail("reset chances")
		return
	if not _debug.cards_on or not _debug.battle_on or not is_equal_approx(_debug.fade_delay, 0.30):
		_check_fail("reset values")
		return
	if not _debug.unlocked or not _debug.menu_on:
		_check_fail("reset unlock")
		return
	if not is_equal_approx(_debug.battle_mul, 0.15) or not is_equal_approx(_debug.fade_out, 0.45) or not is_equal_approx(_debug.fade_in, 0.70):
		_check_fail("reset defaults")
		return
	if not is_equal_approx(_debug.glitch_duration, 1.15) or not is_equal_approx(_debug.both_duration, 0.95):
		_check_fail("reset duration")
		return
	if not is_equal_approx(_debug.glitch_strength, 1.05) or not is_equal_approx(_debug.glitch_delay, 0.30) or not is_equal_approx(_debug.both_out, 0.45) or not is_equal_approx(_debug.both_in, 0.70) or not is_equal_approx(_debug.both_strength, 0.30) or not is_equal_approx(_debug.both_delay, 0.30):
		_check_fail("reset mode params")
		return
	if not is_equal_approx(_debug.glitch_mul, 0.75) or not is_equal_approx(_debug.idle, 0.24) or not is_equal_approx(_debug.interval_min, 2.80) or not is_equal_approx(_debug.interval_max, 6.40) or not is_equal_approx(_debug.max_intensity, 0.92) or not is_equal_approx(_debug.menu_mul, 0.55) or not is_equal_approx(_debug.cards_mul, 0.25):
		_check_fail("reset screen")
		return
	var fresh := DebugPanel.new()
	if not is_equal_approx(fresh.fade_chance, _debug.fade_chance) or not is_equal_approx(fresh.glitch_chance, _debug.glitch_chance) or not is_equal_approx(fresh.both_chance, _debug.both_chance) or not is_equal_approx(fresh.fade_out, _debug.fade_out) or not is_equal_approx(fresh.fade_in, _debug.fade_in) or not is_equal_approx(fresh.glitch_mul, _debug.glitch_mul) or not is_equal_approx(fresh.idle, _debug.idle) or fresh.cards_on != _debug.cards_on or fresh.battle_on != _debug.battle_on or not is_equal_approx(fresh.battle_mul, _debug.battle_mul):
		_check_fail("initializer drift")
		return
	print("DEBUG_CHECK ok")
	get_tree().quit(0)


func _black_problem(tag: String) -> String:
	var visible_count := 0
	for key in screens.keys():
		var node: Control = screens[key]
		if node == null or not is_instance_valid(node):
			continue
		if node.modulate.a < 0.02:
			return tag + " black " + str(key)
		if node.visible:
			visible_count += 1
	if visible_count != 1:
		return tag + " visible " + str(visible_count)
	return ""


func _opaque_problem(tag: String) -> String:
	if current == null or not current.visible or current.modulate.a < 0.99:
		return tag + " current"
	for key in screens.keys():
		var node: Control = screens[key]
		if node == null or not is_instance_valid(node):
			continue
		if node.modulate.a < 0.99:
			return tag + " alpha " + str(key)
		if node != current and node.visible:
			return tag + " extra " + str(key)
	return ""


func _check_fail(reason: String) -> void:
	print("DEBUG_CHECK fail ", reason)
	get_tree().quit(1)


func _restore_visible_screen() -> void:
	var shown := current
	if shown != null and is_instance_valid(shown):
		shown.visible = true
		shown.modulate.a = 1.0
	for key in screens.keys():
		var node: Control = screens[key]
		if node == null or node == shown or not is_instance_valid(node):
			continue
		node.visible = false
		node.modulate.a = 1.0


func _layout_speech(text: String) -> String:
	var rx := RegEx.new()
	if rx.compile("([.!?…:])[ \\t]+(—)") != OK:
		return text
	return rx.sub(text, "$1\n$2", true)


func _type_into(label: RichTextLabel, text: String) -> void:
	label.text = _layout_speech(text)
	var count := label.get_total_character_count()
	if count <= 0:
		count = text.length()
	label.visible_characters = 0
	type_label = label
	type_left = count


func _skip_type() -> void:
	if type_label == null:
		return
	type_label.visible_characters = -1
	type_left = 0


func _on_mute() -> void:
	Sfx.note_input()
	Sfx.toggle_mute()
	_refresh_mute()
	Sfx.play("ui/tap", -6.0)


func _refresh_mute() -> void:
	var caption := Game.L("quiet") if Sfx.muted else Game.L("sound")
	for button in mute_buttons:
		button.text = caption


func _on_start() -> void:
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	if World.armed and Game.chapter_mode(1) == "world":
		_enter_world("hall", true)
		return
	Game.start_run()
	intro_index = 0
	_show_intro()


func _world_requested() -> bool:
	if OS.get_environment("DOOR_WORLD") == "1":
		return true
	return _web_href().find("world=1") >= 0


func _enter_world(at: String, reset: bool) -> void:
	World.armed = true
	if reset or not World.running:
		Game.start_run()
		World.start(at if at != "" else "hall")
		_present_world(false)
		return
	if at != "":
		var before := str(World.room_id)
		World.teleport(at)
		_present_world(current == screens.room and before != str(World.room_id))
		return
	_present_world(false)


func _raise_mitya() -> void:
	if not World.running or World.battle_from_world:
		return
	if World.mitya_ready():
		World.raise_mitya()


func _present_world(travel: bool) -> void:
	_raise_mitya()
	var room := screens.get("room") as Control
	if room == null:
		return
	if travel and current == room:
		transition_force = true
		transition_mid = func() -> void:
			room.call("refresh")
			_refresh_stats(false)
			_play_room_sound()
			if _debug != null:
				_debug.touch()
		_show_screen(room)
		return
	room.call("refresh")
	_refresh_stats(false)
	_play_room_sound()
	_show_screen(room)
	if _debug != null:
		_debug.touch()


func _play_room_sound() -> void:
	var here: Dictionary = World.room()
	Sfx.play("ui/page", -10.0)
	Sfx.play(Game.sound_key({"scene": str(here.get("scene", "quiet")), "sound": str(here.get("sound", ""))}), -4.0)


func _room() -> Control:
	return screens.get("room") as Control


func _on_room_move(to_id: String) -> void:
	if input_locked or current != _room():
		return
	if not World.try_move(to_id):
		return
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	_present_world(true)


func _on_room_look() -> void:
	if input_locked or current != _room():
		return
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	World.open_look()
	_raise_mitya()
	_room().call("refresh")
	_refresh_stats(false)
	if _debug != null:
		_debug.touch()


func _on_room_back() -> void:
	if input_locked or current != _room():
		return
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	World.close_look()
	_room().call("refresh")


func _on_room_act(action_id: String) -> void:
	if input_locked or current != _room():
		return
	var before := str(World.room_id)
	var result: Dictionary = World.perform(action_id)
	if result.is_empty():
		return
	Sfx.note_input()
	Sfx.play("ui/pen", -4.0)
	_refresh_stats(true)
	var fight: Dictionary = result.get("battle", {})
	if not fight.is_empty():
		_start_world_battle(fight)
		return
	if bool(result.get("moved", false)) or str(World.room_id) != before:
		_present_world(true)
		return
	_raise_mitya()
	_room().call("refresh")
	if _debug != null:
		_debug.touch()
	_maybe_offer_item_card()


func _on_debug_room(room_id: String) -> void:
	if not World.running or current != _room():
		_enter_world(room_id, true)
		return
	var before := str(World.room_id)
	World.teleport(room_id)
	_present_world(before != str(World.room_id))


func _on_debug_clock(delta: int) -> void:
	if not World.running:
		_enter_world("hall", true)
	World.shift_minutes(delta)
	if current == _room():
		_raise_mitya()
		_room().call("refresh")
	if _debug != null:
		_debug.touch()


func _on_debug_mitya() -> void:
	if not World.running or current != _room():
		_enter_world("hall", true)
	World.force_mitya()
	if current == _room():
		_room().call("refresh")


func _on_debug_rat() -> void:
	if not World.running:
		_enter_world("kitchen", true)
	World.mitya_open = false
	World.teleport("kitchen")
	_start_world_battle({
		"enemy": "rat",
		"subtype": "a",
		"portrait": "res://art/mobs/rat_dima.png",
		"name": "Крыса",
		"blurb": "Крыса выходит на кухню.",
	})


func _on_inspect_choice(object_id: String, choice_id: String) -> void:
	if input_locked or current != _room():
		return
	var before := str(World.room_id)
	var result: Dictionary = World.choose_inspect(object_id, choice_id)
	if result.is_empty():
		return
	Sfx.note_input()
	Sfx.play("ui/pen", -4.0)
	_refresh_stats(true)
	var fight: Dictionary = result.get("battle", {})
	if not fight.is_empty():
		_start_world_battle(fight)
		return
	if bool(result.get("moved", false)) or str(World.room_id) != before:
		_present_world(true)
		return
	_raise_mitya()
	_room().call("refresh")
	if _debug != null:
		_debug.touch()
	_maybe_offer_item_card()


func _on_mitya(which: String) -> void:
	if input_locked or current != _room():
		return
	var result: Dictionary = World.mitya_pick(which)
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	if which == "peek" or which == "back":
		_room().call("refresh")
		return
	_refresh_stats(true)
	var fight: Dictionary = result.get("battle", {})
	if not fight.is_empty():
		_start_world_battle(fight)
		return
	_raise_mitya()
	_room().call("refresh")
	if _debug != null:
		_debug.touch()


func _start_world_battle(spec: Dictionary) -> void:
	World.battle_from_world = true
	var reward: Variant = spec.get("reward", {})
	if World.pending_reward.is_empty() and typeof(reward) == TYPE_DICTIONARY:
		World.pending_reward = (reward as Dictionary).duplicate(true)
	Game._battle_pack = {
		"branch": {"text": str(spec.get("blurb", "")), "effects": {}},
		"event": {"scene": str(World.room().get("scene", "quiet")), "id": "world"},
		"event_id": "world",
		"spec": spec,
		"choice": "a",
	}
	Game.battle_gate = true
	Game.awaiting_battle = false
	Game.battle = null
	_enter_battle()


func _capture_world() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	if _debug != null:
		_debug.fade_chance = 100.0
		_debug.fade_out = 0.0
		_debug.fade_in = 0.0
		_debug.fade_delay = 0.0
		_debug.glitch_chance = 0.0
		_debug.both_chance = 0.0
		_debug.cards_on = false
		_debug.commit()
	var out := OS.get_environment("DOOR_WORLD_OUT")
	if out == "":
		out = "user://"
	_enter_world("hall", true)
	Game.lang = "ru"
	Game._apply_lang_meta()
	_apply_chrome()
	World.follow_light()
	World.minutes = 22 * 60 - (8 * 60 + 15)
	_room().call("refresh")
	_refresh_stats(false)
	await _settle_shot()
	var err1 := _save_shot(out.path_join("hall_night.png"))
	World.minutes = 20 * 60 - (8 * 60 + 15)
	_room().call("refresh")
	await _settle_shot()
	var err2 := _save_shot(out.path_join("hall_dusk.png"))
	World.minutes = 12 * 60 - (8 * 60 + 15)
	World.teleport("kitchen")
	_room().call("refresh")
	_refresh_stats(false)
	await _settle_shot()
	var err3 := _save_shot(out.path_join("kitchen_day.png"))
	print("WORLD_SHOT ", err1, " ", err2, " ", err3)
	get_tree().quit(0 if err1 == OK and err2 == OK and err3 == OK else 1)


func _capture_inspect() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	if _debug != null:
		_debug.fade_chance = 100.0
		_debug.fade_out = 0.0
		_debug.fade_in = 0.0
		_debug.fade_delay = 0.0
		_debug.glitch_chance = 0.0
		_debug.both_chance = 0.0
		_debug.cards_on = false
		_debug.commit()
	var out := OS.get_environment("DOOR_INSPECT_OUT")
	if out == "":
		out = "user://"
	_enter_world("kitchen", true)
	Game.lang = "ru"
	Game._apply_lang_meta()
	_apply_chrome()
	World.follow_light()
	World.inspect_grid = false
	World.minutes = 23 * 60 + 40 - (8 * 60 + 15)
	_room().call("refresh")
	_refresh_stats(false)
	await _settle_shot()
	var err1 := _save_shot(out.path_join("kitchen_icons.png"))
	_room().call("open_card", "fridge")
	await _settle_shot()
	var err2 := _save_shot(out.path_join("kitchen_fridge.png"))
	World.teleport("hall")
	_room().call("refresh")
	_refresh_stats(false)
	await _settle_shot()
	var err_hall := _save_shot(out.path_join("hall_icons.png"))
	print("HALL_SHOT ", err_hall)
	World.force_mitya()
	_room().call("refresh")
	await _settle_shot()
	var err3 := _save_shot(out.path_join("mitya.png"))
	print("INSPECT_SHOT ", err1, " ", err2, " ", err3)
	get_tree().quit(0 if err1 == OK and err2 == OK and err3 == OK and err_hall == OK else 1)


func _settle_shot() -> void:
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame
	_fit_column()
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save_shot(path: String) -> Error:
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("SHOT ", path, " ", err, " ", image.get_size())
	return err


func _on_continue() -> void:
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	if not Game.load_checkpoint():
		Game.start_run()
	_show_day()


func _on_retry_chapter() -> void:
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	if not Game.load_checkpoint():
		Game.start_run()
	_show_day()


func _refresh_title() -> void:
	Sfx.set_duck(false)
	if continue_button == null:
		return
	var saved: Dictionary = Game.peek_checkpoint()
	continue_button.visible = not saved.is_empty()
	if saved.is_empty():
		return
	var number := int(saved.get("chapter", 1))
	continue_button.text = "%s · %s" % [Game.L("continue"), Game.chapter_title(number)]


func _on_same_seed() -> void:
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	Game.start_run(Game.seed_value)
	if not Game.start_picked:
		_show_start_pick()
		return
	_show_day()


func _open_editor() -> void:
	Sfx.note_input()
	Sfx.play("ui/tap", -6.0)
	editor.reload()
	_show_screen(screens.editor)


func _refresh_progress() -> void:
	var line := Game.progress_line()
	var step := Game.path_step()
	for label in [day_path, reveal_path]:
		if label == null:
			continue
		label.visible = line != ""
		label.text = line
	if day_path != null and line != "" and step > path_shown and path_shown >= 0:
		day_path.modulate = Color(1.2, 0.82, 0.45)
		var blink := create_tween()
		blink.tween_property(day_path, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if line != "":
		path_shown = step


func _show_day() -> void:
	Sfx.set_duck(false)
	day_title.text = Game.header_text()
	_refresh_progress()
	_refresh_stats(false)
	_refresh_mute()
	var highlight := Game.is_highlight()
	_frame_art(day_art, highlight)
	if day_stamp:
		day_stamp.visible = highlight
	_present_photo(day_photo, Game.illustration_path(), true)
	_type_into(day_text, Game.shown_setup())
	_apply_choice_button(choice_a, "a")
	_apply_choice_button(choice_b, "b")
	Sfx.play("ui/page", -10.0)
	Sfx.play(Game.sound_key(), -4.0)
	if highlight:
		Sfx.play("ui/stamp", -8.0)
	var sanity := int(Game.stats.get("sanity", 0))
	if sanity <= 2 and wash != null:
		wash.color = Color(0, 0, 0, 1)
		wash.modulate.a = 0.28
	elif sanity <= 6 and day_art != null:
		if wash != null:
			wash.modulate.a = 0.0
		var shiver := create_tween()
		shiver.tween_property(day_art, "rotation", 0.004, 0.12)
		shiver.tween_property(day_art, "rotation", 0.0, 0.16)
	elif wash != null:
		wash.modulate.a = 0.0
	_show_screen(screens.day)
	if Game.offer_id != "" and not Game.chapter_break:
		_open_offer()


func _stat_text(id: String, value: int) -> String:
	if id == "sanity":
		return "%d/%d" % [value, Game.stat_max("sanity")]
	return str(value)


func _apply_choice_button(button: Button, which: String) -> void:
	var view: Dictionary = Game.choice_view(which)
	button.disabled = not bool(view.enabled)
	if button.disabled:
		var missing: Array = view.missing
		button.text = "%s\n%s: %s" % [Game.shown_choice(which, "label"), Game.L("missing"), ", ".join(missing)]
	else:
		button.text = Game.shown_choice(which, "label")
		if bool(view.get("flash", false)):
			button.text = Game.L("not_now")
			var real := Game.shown_choice(which, "label")
			var flash := create_tween()
			flash.tween_interval(0.45)
			flash.tween_callback(func() -> void:
				if is_instance_valid(button):
					button.text = real
			)


func _on_choice(which: String) -> void:
	if input_locked or current != screens.day:
		return
	var button := choice_a if which == "a" else choice_b
	if button == null or button.disabled:
		return
	# Повторный тап по той же кнопке и по кнопке под кроссфейдом не принимается.
	_lock_input()
	choice_a.disabled = true
	choice_b.disabled = true
	_skip_type()
	Sfx.note_input()
	Sfx.play("ui/pen", -4.0)
	var reveal: Dictionary = Game.choose(which)
	if OS.is_debug_build() and OS.has_feature("web"):
		JavaScriptBridge.eval("window.DOOR_EVENT=%s;" % var_to_str("%s battle=%s" % [str(reveal.get("event_id", "")), str(reveal.get("battle", false))]), true)
	_show_reveal(reveal)


func _on_battle_done(won: bool) -> void:
	var fled := Game.battle != null and bool(Game.battle.fled)
	if World.battle_from_world:
		World.battle_from_world = false
		if fled:
			Game.awaiting_battle = false
			Game.battle_gate = false
			Game.battle = null
			World.pending_reward = {}
			World.last_result = "Вы сбежали. Еда и рассудок потрачены."
			World.show_result = true
			_present_world(false)
			return
		if not won:
			Game.finish_battle(false)
			_show_end()
			return
		Game.awaiting_battle = false
		Game.battle_gate = false
		Game.battle = null
		World.grant_pending_reward()
		_present_world(false)
		return
	if fled:
		var fled_reveal: Dictionary = Game.finish_battle_flee()
		_show_reveal(fled_reveal)
		return
	var reveal: Dictionary = Game.finish_battle(won)
	if bool(reveal.get("dead", false)):
		_show_end()
		return
	_show_reveal(reveal)


func _show_reveal(reveal: Dictionary) -> void:
	var body := Game.shown_outcome(reveal)
	if bool(reveal.get("battle_gate", false)):
		var lead := Game.shown_lead(reveal)
		if lead != "":
			body += "\n\n" + lead
	_type_into(reveal_text, body)
	var notes: Array = reveal.get("notes", [])
	reveal_notes.text = "\n".join(notes)
	for child in delta_box.get_children():
		child.queue_free()
	var deltas: Dictionary = reveal.get("deltas", {})
	for id in Game.STAT_ORDER:
		if not deltas.has(id) or int(deltas[id]) == 0:
			continue
		var amount := int(deltas[id])
		var chip := _label(
			"%s%d %s" % ["+" if amount > 0 else "−", absi(amount), Game.stat_label(id)],
			28,
			MOSS if amount > 0 else BLOOD,
			display,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		chip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		delta_box.add_child(chip)
		_pop(chip)
	_refresh_stats(true)
	_present_photo(reveal_photo, str(reveal.get("image", Game.illustration_path())), true)
	var highlight := bool(reveal.get("highlight", false))
	_frame_art(reveal_art, highlight)
	if reveal_stamp:
		reveal_stamp.visible = highlight
	var bad := bool(reveal.get("bad", false)) or bool(reveal.get("dead", false))
	_soft_reaction(bad)
	if bool(reveal.get("battle_gate", false)):
		next_button.text = Game.L("to_fight")
		Sfx.play("ui/bad", -6.0)
	elif bool(reveal.get("dead", false)):
		next_button.text = Game.L("the_end")
		Sfx.play("ui/bad", -2.0)
	elif bool(reveal.get("won", false)):
		next_button.text = Game.L("result")
		Sfx.play("ui/good", -2.0)
	elif bool(reveal.get("chapter_break", false)):
		next_button.text = Game.L("chapter_done")
		Sfx.play("ui/good", -2.0)
	elif bad:
		next_button.text = Game.L("next")
		Sfx.play("ui/bad", -2.0)
	else:
		next_button.text = Game.L("next")
		Sfx.play("ui/good", -2.0)
	if next_button:
		next_button.disabled = false
	_refresh_progress()
	_show_screen(screens.reveal)


func _enter_battle() -> void:
	Game.begin_battle()
	Game.tutorial_match3 = true
	screens.battle.call("refresh")
	_show_screen(screens.battle)


func _on_next() -> void:
	if input_locked or current != screens.reveal:
		return
	_lock_input()
	if next_button:
		next_button.disabled = true
	Sfx.note_input()
	Sfx.play("ui/tap", -8.0)
	if Game.battle_gate:
		_enter_battle()
		return
	if Game.run_over:
		_show_end()
	elif Game.chapter_break:
		_show_chapter()
	else:
		_show_day()


func _show_chapter() -> void:
	Sfx.set_duck(false)
	var report: Dictionary = Game.chapter_report
	var number := int(report.get("number", Game.chapter))
	var roof := number == 1
	chapter_kicker.text = Game.L("ending_kicker") if roof else Game.L("chapter_done")
	chapter_kicker.add_theme_color_override("font_color", INK if roof else BLOOD)
	chapter_number.text = "%02d" % number
	chapter_number.visible = not roof
	chapter_name.text = str(report.get("name", Game.chapter_title(number)))
	chapter_name.add_theme_font_size_override("font_size", 64 if roof else 48)
	chapter_line.text = str(report.get("line", ""))
	chapter_next.text = str(report.get("next", "Дальше"))
	for child in chapter_bits.get_children():
		child.queue_free()
	for bit in Game.epitaphs(3):
		chapter_bits.add_child(_label(bit, 24, INK, body, HORIZONTAL_ALIGNMENT_CENTER))
	for child in chapter_stats.get_children():
		child.queue_free()
	for id in Game.STAT_ORDER:
		var value := int(Game.stats.get(id, 0))
		chapter_stats.add_child(_label("%s %d" % [Game.stat_label(id), value], 28, BLOOD if (id == "health" and value <= 8) or (id != "health" and value <= 1) else INK, display, HORIZONTAL_ALIGNMENT_CENTER))
	var photo := screens.chapter.find_child("ChapterPhoto", true, false) as TextureRect
	_present_photo(photo, str(Game.last_reveal.get("image", "res://art/hero.webp")), true)
	if chapter_next:
		chapter_next.disabled = false
	Sfx.play("ui/good", -4.0)
	_show_screen(screens.chapter)


func _on_chapter_next() -> void:
	if input_locked or current != screens.chapter:
		return
	_lock_input()
	if chapter_next:
		chapter_next.disabled = true
	Sfx.note_input()
	Sfx.play("ui/tap", -8.0)
	if Game.offer_id != "":
		_open_offer()
		return
	Game.advance_chapter()
	_show_day()


func _show_end() -> void:
	Sfx.set_duck(true)
	var won := Game.won
	var peaceful := Game.ending_peaceful and not won
	var calm := won or peaceful
	end_kicker.text = Game.L("series_closed") if won else (Game.L("ending_kicker") if peaceful else Game.L("series_cut"))
	end_kicker.add_theme_color_override("font_color", INK if calm else BLOOD)
	end_day.text = "%02d" % Game.day
	end_day.add_theme_font_size_override("font_size", 36 if peaceful else 92)
	end_day.add_theme_color_override("font_color", INK if calm else BLOOD)
	end_title.text = Game.ending_title
	end_title.add_theme_font_size_override("font_size", 64 if peaceful else 46)
	end_title.add_theme_color_override("font_color", INK if calm else BLOOD)
	end_line.text = Game.ending_line
	if end_rule:
		end_rule.color = INK if calm else BLOOD
	for child in end_bits.get_children():
		child.queue_free()
	for bit in Game.epitaphs(4):
		end_bits.add_child(_label(bit, 24, INK, body, HORIZONTAL_ALIGNMENT_CENTER))
	for child in end_stats.get_children():
		child.queue_free()
	for id in Game.STAT_ORDER:
		var value := int(Game.stats.get(id, 0))
		end_stats.add_child(_label("%s %d" % [Game.stat_label(id), value], 28, BLOOD if (id == "health" and value <= 8) or (id != "health" and value <= 1) else INK, display, HORIZONTAL_ALIGNMENT_CENTER))
	end_seed.text = Game.L("seed_line") % [Game.seed_value, Game.chapter, Game.day, Game.total_day()]
	if end_again:
		end_again.text = Game.L("again") if calm else Game.L("retry")
	if end_fresh:
		end_fresh.visible = not won
		end_fresh.text = Game.L("fresh")
	var photo := "res://art/hero.webp" if won else str(Game.last_reveal.get("image", "res://art/hero.webp"))
	_present_photo(end_photo, photo, true)
	if end_mark:
		end_mark.visible = not peaceful
		end_mark.text = "V" if won else "X"
		end_mark.add_theme_color_override("font_color", BLOOD if not calm else INK)
		end_mark.modulate.a = 0.0
		if not peaceful:
			var ink := create_tween()
			ink.tween_property(end_mark, "modulate:a", 0.55, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_soft_reaction(not calm, end_photo)
	if won:
		Sfx.play("ui/win", -2.0)
	elif peaceful:
		Sfx.play("ui/good", -2.0)
	else:
		Sfx.play("ui/death", -2.0)
	_show_screen(screens["end"])


func _run_shots() -> void:
	if OS.get_environment("DOOR_SHOT") == "ch1":
		await _shot_ch1()
		get_tree().quit()
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_fit_column()
	await get_tree().create_timer(0.35).timeout
	await _shot("01-title")
	Game.start_run(7)
	_show_day()
	_skip_type()
	await get_tree().create_timer(0.25).timeout
	await _shot("02-day")
	_on_choice("a")
	_skip_type()
	await get_tree().create_timer(0.25).timeout
	await _shot("03-reveal")
	Game.run_over = true
	Game.won = false
	Game.day = 14
	Game.ending_title = "Тебя съели на пороге"
	Game.ending_line = "Он сказал, что он из ЖЭКа. ЖЭК теперь с зубами."
	Game.stats = {"food": 0, "health": 0, "sanity": 2, "ammo": 1}
	Game.flags = {"has_dog": true, "refused_neighbor": true, "trader_fair": true}
	Game.flag_order.clear()
	Game.flag_order.append("refused_neighbor")
	Game.flag_order.append("has_dog")
	Game.flag_order.append("trader_fair")
	_show_end()
	await get_tree().create_timer(0.35).timeout
	await _shot("04-death")
	Game.won = true
	Game.day = 30
	Game.ending_title = str(Game.meta.get("win_title", "Дверь осталась при тебе"))
	Game.ending_line = str(Game.meta.get("win_line", ""))
	Game.stats = {"food": 4, "health": 3, "sanity": 2, "ammo": 1}
	_show_end()
	await get_tree().create_timer(0.35).timeout
	await _shot("05-win")
	Game.start_run(11)
	Game.chapter = 2
	Game.day = 7
	if Game.by_id.has("rope_seen"):
		Game.pending = Game.by_id["rope_seen"]
	_show_day()
	_skip_type()
	await get_tree().create_timer(0.25).timeout
	await _shot("06-chapter2")
	Game.start_run(4)
	Game.day = 8
	if Game.by_id.has("basement"):
		Game.pending = Game.by_id["basement"]
	elif Game.by_id.has("window"):
		Game.pending = Game.by_id["window"]
	_show_day()
	_on_choice("a")
	await get_tree().create_timer(0.35).timeout
	await _shot("07-battle")
	Game.chapter = 2
	Game.battle = preload("res://scripts/card_battle.gd").new()
	Game.battle.start(Game, {"enemy": "pigeon", "subtype": "a"})
	screens.battle.call("refresh")
	_show_screen(screens.battle)
	await get_tree().create_timer(0.35).timeout
	await _shot("09-pigeon")
	if Game.by_id.has("pigeon_ultimatum"):
		Game.pending = Game.by_id["pigeon_ultimatum"]
	_show_day()
	_skip_type()
	await get_tree().create_timer(0.25).timeout
	await _shot("07-highlight")
	Game.chapter = 1
	Game.day = 30
	Game.chapter_break = true
	Game._mark_chapter_break()
	Game.last_reveal = {"image": "res://art/scenes/door.webp"}
	Game.stats = {"food": 4, "health": 3, "sanity": 4, "ammo": 2}
	_show_chapter()
	await get_tree().create_timer(0.35).timeout
	await _shot("08-chapter")
	get_tree().quit()


func _maybe_debug_fight() -> bool:
	if not OS.has_feature("web"):
		return false
	var href := str(JavaScriptBridge.eval("String(window.location.href)", true))
	if href.find("lang=en") >= 0:
		Game.lang = "en"
	elif href.find("lang=ru") >= 0:
		Game.lang = "ru"
	Game._apply_lang_meta()
	Game._save_meta()
	_apply_chrome()
	if screens.has("battle"):
		screens.battle.call("apply_locale")
	if href.find("trans=1") >= 0:
		_debug_transition()
		return true
	if href.find("offer=1") >= 0:
		_debug_offer()
		return true
	if href.find("loadout=1") >= 0:
		_debug_loadout()
		return true
	if href.find("story=1") >= 0:
		_debug_story()
		return true
	if href.find("pick=1") >= 0:
		_debug_start_pick()
		return true
	if href.find("fight=1") < 0 and href.find("slots=") < 0:
		return false
	_debug_fight()
	return true


func _debug_fight() -> void:
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.start_run(4)
	var href := str(JavaScriptBridge.eval("String(window.location.href)", true))
	if href.find("lang=en") >= 0:
		Game.lang = "en"
	elif href.find("lang=ru") >= 0:
		Game.lang = "ru"
	Game._apply_lang_meta()
	Game.loadout_done = true
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.equipped.clear()
	Game.artifacts.clear()
	Game.held_weapon = ""
	if href.find("slots=mixed") >= 0:
		Game.held_weapon = "rifle"
		Game.equipped = ["chain", "pepper", "patch"]
	elif href.find("slots=actives") >= 0:
		Game.held_weapon = "rifle"
		Game.equipped = ["chain", "flashlight", "whistle"]
	Game.stats["ammo"] = 2
	Game._pack_artifacts()
	Game._sync_strike()
	Game.run_effects.clear()
	Game.day = 8
	Game.chapter = 1
	Game._battle_pack = {"spec": {"reward": {"food": 1}, "enemy": "cockroach", "blurb": "В открытую дверь вбежал таракан."}}
	Game.battle = preload("res://scripts/card_battle.gd").new()
	Game.battle.start(Game, {"enemy": "cockroach", "subtype": "a"})
	Game.battle.energy = 3
	var frac_at := href.find("hpfrac=")
	if frac_at >= 0:
		var rest := href.substr(frac_at + 7)
		var amp := rest.find("&")
		if amp >= 0:
			rest = rest.substr(0, amp)
		var frac := clampf(rest.to_float(), 0.0, 1.0)
		var max_hp := maxi(1, int(Game.battle.enemy.get("max_hp", 1)))
		Game.battle.enemy["hp"] = int(round(float(max_hp) * frac))
	screens.battle.call("apply_locale")
	screens.battle.call("refresh")
	_show_screen(screens.battle)
	if href.find("brief=1") >= 0:
		screens.battle.call("pose_win_brief")
	elif href.find("hit=1") >= 0:
		screens.battle.call("pose_enemy_hit")


func _debug_transition() -> void:
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.start_run(4)
	Game.lang = "ru"
	Game._apply_lang_meta()
	Game.tutorial_story = true
	Game.loadout_done = true
	if Game.by_id.has("dog_whimper"):
		Game.pending = Game.by_id["dog_whimper"]
	var reveal: Dictionary = Game.choose("a")
	_apply_chrome()
	_show_reveal(reveal)
	_skip_type()


func _debug_offer() -> void:
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.start_run(13)
	var href := str(JavaScriptBridge.eval("String(window.location.href)", true))
	if href.find("lang=en") >= 0:
		Game.lang = "en"
	elif href.find("lang=ru") >= 0:
		Game.lang = "ru"
	Game._apply_lang_meta()
	Game.tutorial_story = true
	Game.loadout_done = true
	Game.day = 13
	Game.chapter = 1
	Game.equipped.clear()
	Game.offer_id = "coffee"
	_apply_chrome()
	_show_day()
	_skip_type()


func _debug_loadout() -> void:
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.start_run(3)
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.unlocked = ["coffee", "pan", "crowbar", "rifle", "pepper", "patch", "chain"]
	Game.equipped = ["rifle", "pepper", "chain"]
	Game._save_meta()
	_apply_chrome()
	_show_loadout()


func _debug_start_pick() -> void:
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.start_run(7)
	Game.lang = "ru"
	Game._apply_lang_meta()
	Game.tutorial_story = true
	Game.loadout_done = true
	_apply_chrome()
	_show_start_pick()


func _debug_story() -> void:
	Game.lang = "en"
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game._save_meta()
	Game.start_run(2)
	Game.lang = "en"
	Game._apply_lang_meta()
	Game.tutorial_story = true
	Game.loadout_done = true
	Game.offer_id = ""
	if Game.by_id.has("knock_soft"):
		Game.pending = Game.by_id["knock_soft"]
	_apply_chrome()
	_show_day()
	_skip_type()


func _maybe_web_card() -> void:
	if not OS.has_feature("web"):
		return
	var query := str(JavaScriptBridge.eval("window.location.search", true))
	var won := "card=win" in query
	if "card=death" not in query and not won:
		return
	await get_tree().process_frame
	Game.start_run(7)
	Game.run_over = true
	Game.won = won
	Game.day = 30 if won else 14
	if won:
		Game.ending_title = str(Game.meta.get("win_title", "Дверь осталась при тебе"))
		Game.ending_line = str(Game.meta.get("win_line", ""))
	else:
		Game.ending_title = "Тебя съели на пороге"
		Game.ending_line = "Он сказал, что он из ЖЭКа. ЖЭК теперь с зубами."
	Game.stats = {"food": 0, "health": 0, "sanity": 2, "ammo": 1} if not won else {"food": 4, "health": 3, "sanity": 2, "ammo": 1}
	Game.last_reveal = {"image": "res://art/scenes/door.webp"}
	_show_end()


func _shot_ch1() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_fit_column()
	Game.start_run(7)
	Game.lang = "ru"
	Game._apply_lang_meta()
	Game.tutorial_story = true
	Game.tutorial_match3 = true
	Game.loadout_done = true
	Game.offer_id = ""
	Game.chapter = 1
	Game.day = 11
	Game.flags = {"p1_rules": true, "p2_lock": true, "water_1": true}
	Game.flag_order = ["p1_rules", "p2_lock", "water_1"]
	Game.pending = Game.by_id["knock_soft"]
	_show_day()
	_skip_type()
	await get_tree().create_timer(0.85).timeout
	await _shot("ch1-speech")
	Game.pending = Game.by_id["new_bunker_door"]
	Game.day = 27
	Game.stats["health"] = 40
	Game.stats["sanity"] = 6
	Game.stats["food"] = 4
	Game.choose("a")
	_show_end()
	await get_tree().create_timer(0.85).timeout
	await _shot("ch1-ending")


func _build_card_offer() -> void:
	card_offer_layer = Control.new()
	card_offer_layer.visible = false
	card_offer_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_offer_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_offer_layer.add_child(dim)
	card_offer_title = _label("", 36, Color.WHITE, display, HORIZONTAL_ALIGNMENT_CENTER)
	card_offer_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card_offer_title.offset_top = 180
	card_offer_title.offset_bottom = 240
	card_offer_title.offset_left = -420
	card_offer_title.offset_right = 420
	card_offer_layer.add_child(card_offer_title)
	card_offer_box = VBoxContainer.new()
	card_offer_box.set_anchors_preset(Control.PRESET_CENTER)
	card_offer_box.offset_left = -280
	card_offer_box.offset_right = 280
	card_offer_box.offset_top = -40
	card_offer_box.offset_bottom = 260
	card_offer_box.add_theme_constant_override("separation", 12)
	card_offer_layer.add_child(card_offer_box)
	add_child(card_offer_layer)


func _maybe_offer_item_card() -> void:
	if card_offer_layer == null or card_offer_layer.visible:
		return
	if Game.can_offer_card("knife"):
		_show_item_card("knife")
		return
	if Game.can_offer_card("trap"):
		_show_item_card("trap")


func _show_item_card(card_id: String) -> void:
	pending_item_card = card_id
	card_replace_mode = false
	_fill_item_card_offer()
	card_offer_layer.visible = true
	move_child(card_offer_layer, get_child_count() - 1)


func _fill_item_card_offer() -> void:
	for child in card_offer_box.get_children():
		child.queue_free()
	var info: Dictionary = Game.card_info(pending_item_card)
	if card_replace_mode:
		card_offer_title.text = "Какую карту заменить?"
		var seen: Dictionary = {}
		for item in Game.deck:
			var id := str(item)
			if seen.has(id):
				continue
			seen[id] = true
			var old := Game.card_info(id)
			var line := _offer_line("›  %s" % str(old.get("name", id)))
			var old_id := id
			line.pressed.connect(func() -> void:
				Game.replace_card(old_id, pending_item_card)
				Game.mark_card_offered(pending_item_card)
				card_offer_layer.visible = false
			)
			card_offer_box.add_child(line)
		return
	card_offer_title.text = "Добавить «%s» в колоду?" % str(info.get("name", pending_item_card))
	if Game.deck.size() < 15:
		var add := _offer_line("›  Добавить")
		add.pressed.connect(func() -> void:
			Game.add_card(pending_item_card)
			Game.mark_card_offered(pending_item_card)
			card_offer_layer.visible = false
		)
		card_offer_box.add_child(add)
	var swap := _offer_line("›  Заменить карту")
	swap.pressed.connect(func() -> void:
		card_replace_mode = true
		_fill_item_card_offer()
	)
	card_offer_box.add_child(swap)
	var skip := _offer_line("‹  Не брать")
	skip.pressed.connect(func() -> void:
		Game.mark_card_offered(pending_item_card)
		card_offer_layer.visible = false
	)
	card_offer_box.add_child(skip)


func _offer_line(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_override("font", display)
	button.add_theme_font_size_override("font_size", 30)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.88))
	button.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	button.add_theme_constant_override("shadow_outline_size", 8)
	return button


func _capture_landscape() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var guard := 0
	while input_locked and guard < 180:
		await get_tree().process_frame
		guard += 1
	if _debug != null:
		_debug.fade_chance = 100.0
		_debug.fade_out = 0.0
		_debug.fade_in = 0.0
		_debug.fade_delay = 0.0
		_debug.glitch_chance = 0.0
		_debug.both_chance = 0.0
		_debug.cards_on = false
		_debug.commit()
	var out := OS.get_environment("DOOR_LANDSCAPE_OUT")
	if out == "":
		out = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(out)
	_enter_world("kitchen", true)
	Game.lang = "ru"
	Game._apply_lang_meta()
	_apply_chrome()
	World.follow_light()
	World.minutes = 23 * 60 + 40 - (8 * 60 + 15)
	Game.stats["food"] = 8
	Game.stats["health"] = 40
	Game.stats["sanity"] = 6
	Game.stats["ammo"] = 2
	_room().call("refresh")
	_refresh_stats(false)
	_room().call("open_card", "fridge")
	await _settle_shot()
	var err1 := _save_shot(out.path_join("kitchen_selected.png"))
	World.force_mitya()
	_room().call("refresh")
	await _settle_shot()
	var err2 := _save_shot(out.path_join("mitya_knock.png"))
	World.mitya_open = false
	Game.stats["food"] = 8
	Game.stats["health"] = 40
	Game.stats["sanity"] = 6
	Game.stats["ammo"] = 2
	_start_world_battle({
		"enemy": "rat",
		"subtype": "a",
		"portrait": "res://art/mobs/rat_dima.png",
		"name": "Крыса",
	})
	if Game.battle != null:
		for i in range(Game.battle.hand.size()):
			if str(Game.battle.hand[i]) == "barricade":
				Game.battle.play_card(i)
				break
		screens.battle.call("refresh")
	await _settle_shot()
	var err3 := _save_shot(out.path_join("battle.png"))
	print("LANDSCAPE_SHOT ", err1, " ", err2, " ", err3)
	get_tree().quit(0 if err1 == OK and err2 == OK and err3 == OK else 1)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/door-shots")
	var err := image.save_png("/tmp/door-shots/%s.png" % shot_name)
	print("shot ", shot_name, " ", err, " ", image.get_width(), "x", image.get_height())
