extends Control
## Карточный бой: белый текст слева, враг справа, карты внизу.

signal finished(won: bool)
signal help_requested

const WHITE := Color(1, 1, 1, 1)
const SOFT := Color(0.91, 0.91, 0.90, 0.92)

var display: Font
var body: Font
var night_photo: TextureRect
var shade: ColorRect
var shade_mat: ShaderMaterial
var hud_chapter: Label
var hud_stats: Label
var hud_path: Label
var hud_clock: Label
var enemy_name: Label
var enemy_hp: Label
var intent: Label
var turn_label: Label
var hero_line: Label
var energy_label: Label
var log_label: Label
var deck_label: Label
var discard_label: Label
var end_button: Button
var flee_button: Button
var enemy_art: TextureRect
var cards_host: Control
var reward_layer: Control
var reward_title: Label
var reward_cards: HBoxContainer
var reward_skip: Button
var reward_mode := ""
var pending_card := ""
var replace_mode := false
var finishing := false


func setup(display_font: Font, body_font: Font) -> void:
	display = display_font
	body = body_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	night_photo = TextureRect.new()
	night_photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	night_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	night_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	night_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(night_photo)
	shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade_mat = ShaderMaterial.new()
	shade_mat.shader = preload("res://shaders/read_gradient.gdshader")
	shade_mat.set_shader_parameter("bottom_start", 0.40)
	shade_mat.set_shader_parameter("bottom_alpha", 0.90)
	shade_mat.set_shader_parameter("left_alpha", 0.43)
	shade.material = shade_mat
	add_child(shade)
	enemy_art = TextureRect.new()
	enemy_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(enemy_art)
	hud_chapter = _label("", 28, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	hud_stats = _label("", 26, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	hud_path = _label("", 24, SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_clock = _label("", 28, WHITE, display, HORIZONTAL_ALIGNMENT_RIGHT)
	enemy_name = _label("", 44, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	enemy_hp = _label("", 26, SOFT, body, HORIZONTAL_ALIGNMENT_LEFT)
	intent = _label("", 34, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	intent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	turn_label = _label("Ваш ход", 32, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	hero_line = _label("", 26, WHITE, body, HORIZONTAL_ALIGNMENT_LEFT)
	energy_label = _label("", 30, WHITE, display, HORIZONTAL_ALIGNMENT_LEFT)
	log_label = _label("", 22, SOFT, body, HORIZONTAL_ALIGNMENT_LEFT)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck_label = _label("", 22, SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT)
	discard_label = _label("", 22, SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT)
	end_button = _text_button("Завершить ход  ›", 30, WHITE)
	end_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	end_button.pressed.connect(_on_end)
	flee_button = _text_button("Сбежать", 24, SOFT)
	flee_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	flee_button.pressed.connect(_on_flee)
	cards_host = Control.new()
	cards_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in [hud_chapter, hud_stats, hud_path, hud_clock, enemy_name, enemy_hp, intent, turn_label, hero_line, energy_label, log_label, deck_label, discard_label, end_button, flee_button, cards_host]:
		add_child(node)
	_build_reward()
	resized.connect(_relayout)


func apply_locale() -> void:
	refresh()


func refresh() -> void:
	var fight = Game.battle
	if fight == null:
		return
	_show_room()
	hud_chapter.text = "Глава %d · %s" % [Game.chapter, Game.chapter_title(Game.chapter)]
	hud_clock.text = World.clock_text() if World.running else ""
	hud_path.text = "Путь наверх %d/4" % Game.path_step()
	hud_stats.text = "Еда %d   ·   Здоровье %d   ·   Рассудок %d/%d   ·   Патроны %d" % [
		int(Game.stats.get("food", 0)),
		int(Game.stats.get("health", 0)),
		int(Game.stats.get("sanity", 0)),
		Game.stat_max("sanity"),
		int(Game.stats.get("ammo", 0)),
	]
	enemy_name.text = str(fight.enemy.get("name", "Враг"))
	enemy_hp.text = "Здоровье %d/%d" % [int(fight.enemy.get("hp", 0)), int(fight.enemy.get("max_hp", 0))]
	intent.text = fight.intent_line()
	turn_label.text = "Ваш ход" if str(fight.turn) == "player" and not fight.over else ("Победа" if fight.victory else "Бой")
	hero_line.text = "Здоровье %d/%d   ·   Блок %d" % [int(fight.hp), fight.hero_max(), int(fight.block)]
	energy_label.text = "Энергия %d/3" % int(fight.energy)
	log_label.text = str(fight.log_line)
	deck_label.text = "Колода %d" % fight.draw_pile.size()
	discard_label.text = "Сброс %d" % fight.discard.size()
	var portrait := str(fight.enemy.get("portrait", ""))
	enemy_art.texture = load(portrait) if portrait != "" and ResourceLoader.exists(portrait) else null
	_fill_cards()
	_relayout()
	if not fight.over:
		finishing = false
	elif not finishing and not reward_layer.visible:
		_finish_later()


func pose_win_brief() -> void:
	refresh()


func pose_enemy_hit() -> void:
	refresh()


func show_reward(mode: String, card_id: String = "") -> void:
	reward_mode = mode
	pending_card = card_id
	replace_mode = false
	reward_layer.visible = true
	if mode == "victory":
		reward_title.text = "После боя: взять карту?"
		_fill_reward_choices(Game.roll_reward_pair())
		reward_skip.text = "‹  Не брать"
		reward_skip.visible = true
	elif mode == "item":
		var info: Dictionary = Game.card_info(card_id)
		reward_title.text = "Добавить «%s» в колоду?" % str(info.get("name", card_id))
		_fill_item_offer(card_id)
		reward_skip.text = "‹  Не брать"
		reward_skip.visible = true
	_relayout()


func hide_reward() -> void:
	reward_layer.visible = false
	reward_mode = ""
	pending_card = ""
	replace_mode = false


func _build_reward() -> void:
	reward_layer = Control.new()
	reward_layer.visible = false
	reward_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	reward_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward_layer.add_child(dim)
	reward_title = _label("", 36, WHITE, display, HORIZONTAL_ALIGNMENT_CENTER)
	reward_cards = HBoxContainer.new()
	reward_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_cards.add_theme_constant_override("separation", 24)
	reward_skip = _text_button("‹  Не брать", 28, SOFT)
	reward_skip.pressed.connect(_on_reward_skip)
	reward_layer.add_child(reward_title)
	reward_layer.add_child(reward_cards)
	reward_layer.add_child(reward_skip)
	add_child(reward_layer)


func _fill_cards() -> void:
	for child in cards_host.get_children():
		cards_host.remove_child(child)
		child.free()
	var fight = Game.battle
	if fight == null or fight.over:
		return
	for i in range(fight.hand.size()):
		var index := i
		var id := str(fight.hand[i])
		cards_host.add_child(_card_button(id, fight.can_play(i), func() -> void: _on_card(index)))


func _card_button(id: String, playable: bool, cb: Callable) -> Button:
	var info: Dictionary = Game.card_info(id)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.text = ""
	button.clip_contents = true
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.05, 0.05, 0.64)
	plate.border_color = Color(1, 1, 1, 0.75 if playable else 0.28)
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(8)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	plate.content_margin_top = 12
	plate.content_margin_bottom = 12
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, plate)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_top = 10
	box.offset_right = -16
	box.offset_bottom = -10
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost := _label(str(info.get("cost", 0)), 40, WHITE if playable else SOFT, display, HORIZONTAL_ALIGNMENT_LEFT)
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cost)
	top.add_child(_label(str(info.get("kind", "")), 18, SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT))
	box.add_child(top)
	var title := _label(str(info.get("name", id)), 22, WHITE if playable else SOFT, display, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var effect := _label(str(info.get("text", "")), 20, WHITE if playable else SOFT, body, HORIZONTAL_ALIGNMENT_LEFT)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	box.add_child(effect)
	var extra := str(info.get("extra", ""))
	if extra != "":
		box.add_child(_label(extra, 20, WHITE if playable else SOFT, display, HORIZONTAL_ALIGNMENT_LEFT))
	button.add_child(box)
	button.pressed.connect(cb)
	return button


func _fill_reward_choices(ids: Array) -> void:
	for child in reward_cards.get_children():
		child.queue_free()
	for item in ids:
		var id := str(item)
		var card := _card_button(id, true, func() -> void: _on_reward_pick(id))
		card.custom_minimum_size = Vector2(280, 260)
		reward_cards.add_child(card)


func _fill_item_offer(card_id: String) -> void:
	for child in reward_cards.get_children():
		child.queue_free()
	if not replace_mode:
		var add := _text_button("›  Добавить", 32, WHITE)
		add.pressed.connect(func() -> void: _on_reward_pick(card_id))
		reward_cards.add_child(add)
		if Game.deck.size() > 0:
			var swap := _text_button("›  Заменить карту", 32, WHITE)
			swap.pressed.connect(_show_replace_list)
			reward_cards.add_child(swap)
		return
	reward_title.text = "Какую карту заменить?"
	var seen: Dictionary = {}
	for item in Game.deck:
		var id := str(item)
		if seen.has(id):
			continue
		seen[id] = true
		var info: Dictionary = Game.card_info(id)
		var line := _text_button("›  %s" % str(info.get("name", id)), 28, WHITE)
		line.pressed.connect(func() -> void: _on_replace(id, card_id))
		reward_cards.add_child(line)


func _show_replace_list() -> void:
	replace_mode = true
	_fill_item_offer(pending_card)
	_relayout()


func _on_card(index: int) -> void:
	if Game.battle == null or reward_layer.visible:
		return
	Game.battle.play_card(index)
	Sfx.play("ui/tap", -6.0)
	refresh()


func _on_end() -> void:
	if Game.battle == null or Game.battle.over or reward_layer.visible:
		return
	Game.battle.end_turn()
	Sfx.play("ui/page", -8.0)
	refresh()


func _on_flee() -> void:
	if Game.battle == null or reward_layer.visible:
		return
	if Game.battle.flee():
		Sfx.play("ui/bad", -6.0)
		refresh()
	else:
		log_label.text = str(Game.battle.log_line)


func _on_reward_pick(id: String) -> void:
	if reward_mode == "victory":
		Game.add_card(id)
		hide_reward()
		finished.emit(true)
		return
	if reward_mode == "item":
		Game.add_card(id)
		Game.mark_card_offered(id)
		hide_reward()
		finished.emit(true)


func _on_replace(old_id: String, new_id: String) -> void:
	Game.replace_card(old_id, new_id)
	Game.mark_card_offered(new_id)
	hide_reward()
	finished.emit(true)


func _on_reward_skip() -> void:
	if reward_mode == "item" and pending_card != "":
		Game.mark_card_offered(pending_card)
	hide_reward()
	finished.emit(true)


func _finish_later() -> void:
	finishing = true
	await get_tree().create_timer(0.45).timeout
	if Game.battle == null or not Game.battle.over:
		finishing = false
		return
	if reward_layer.visible:
		return
	if Game.battle.victory:
		show_reward("victory")
		return
	finished.emit(bool(Game.battle.victory))


func _show_room() -> void:
	var path := ""
	if World.running:
		var art: Dictionary = World.room_art()
		path = str(art.get("night", ""))
	if path == "" or not ResourceLoader.exists(path):
		path = Game.illustration_path({"scene": "quiet"})
	night_photo.texture = load(path) if path != "" and ResourceLoader.exists(path) else null


func _relayout() -> void:
	var view := size
	if view.x < 32.0:
		return
	var pad := 56.0
	if view.x / maxf(view.y, 1.0) > 1.85:
		pad = 88.0
	hud_chapter.position = Vector2(pad, 28)
	hud_chapter.size = Vector2(view.x * 0.55, 36)
	hud_stats.position = Vector2(pad, 68)
	hud_stats.size = Vector2(view.x * 0.62, 34)
	hud_clock.size = Vector2(220, 36)
	hud_clock.position = Vector2(view.x - pad - 220, 28)
	hud_path.size = Vector2(280, 34)
	hud_path.position = Vector2(view.x - pad - 512, 30)
	enemy_name.position = Vector2(pad, 168)
	enemy_name.size = Vector2(620, 54)
	enemy_hp.position = Vector2(pad, 224)
	enemy_hp.size = Vector2(620, 34)
	intent.position = Vector2(pad, 278)
	intent.size = Vector2(640, 80)
	turn_label.position = Vector2(pad, 390)
	turn_label.size = Vector2(520, 42)
	hero_line.position = Vector2(pad, 436)
	hero_line.size = Vector2(620, 36)
	energy_label.position = Vector2(pad, 478)
	energy_label.size = Vector2(420, 40)
	log_label.position = Vector2(pad, 524)
	log_label.size = Vector2(620, 60)
	var art_w := minf(820.0, view.x * 0.46)
	enemy_art.position = Vector2(view.x - art_w - 40.0, 150)
	enemy_art.size = Vector2(art_w, 430)
	var n := cards_host.get_child_count()
	var gap := 18.0
	var right_col := 250.0
	var avail := view.x - pad * 2.0 - right_col
	var cw := 280.0
	if n > 0:
		cw = minf(320.0, (avail - gap * float(maxi(n - 1, 0))) / float(n))
	cw = maxf(cw, 210.0)
	var ch := minf(292.0, view.y * 0.30)
	cards_host.position = Vector2(pad, view.y - ch - 28.0)
	cards_host.size = Vector2(avail, ch)
	for i in range(n):
		var card := cards_host.get_child(i) as Control
		card.position = Vector2(float(i) * (cw + gap), 0)
		card.size = Vector2(cw, ch)
		card.custom_minimum_size = Vector2(cw, ch)
	deck_label.position = Vector2(view.x - pad - 220, view.y - ch - 8)
	deck_label.size = Vector2(220, 30)
	discard_label.position = Vector2(view.x - pad - 220, view.y - ch + 26)
	discard_label.size = Vector2(220, 30)
	flee_button.position = Vector2(view.x - pad - 240, view.y - 132)
	flee_button.size = Vector2(240, 40)
	end_button.position = Vector2(view.x - pad - 320, view.y - 84)
	end_button.size = Vector2(320, 52)
	if reward_layer.visible:
		reward_title.position = Vector2(pad, view.y * 0.16)
		reward_title.size = Vector2(view.x - pad * 2.0, 50)
		reward_cards.position = Vector2(pad, view.y * 0.28)
		reward_cards.size = Vector2(view.x - pad * 2.0, 320)
		reward_skip.position = Vector2(view.x * 0.5 - 140, view.y * 0.72)
		reward_skip.size = Vector2(280, 48)


func _text_button(text: String, font_size: int, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_override("font", display)
	button.add_theme_font_size_override("font_size", font_size)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.88))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.92, 0.88))
	button.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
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
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
