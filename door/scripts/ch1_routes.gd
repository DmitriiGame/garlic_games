extends SceneTree
## Короткий проход по маршрутам главы 1: JSON, флаги, финалы, без долгого бота.


func _initialize() -> void:
	var game: Node = root.get_node_or_null("Game")
	if game == null:
		push_error("Нет автозагрузки Game")
		quit(1)
		return
	var errors: Array[String] = []
	if not game.load_data():
		errors.append("events.json не читается")
		_finish(errors)
		return
	_check_shape(game, errors)
	_check_text(game, errors)
	_check_finales(game, errors)
	_check_routes(game, errors)
	_check_rolls(game, errors)
	_check_milestones(game, errors)
	_walk(game, errors)
	_finish(errors)


func _finish(errors: Array[String]) -> void:
	if errors.is_empty():
		print("CH1 OK")
		quit(0)
		return
	for err in errors:
		push_error(err)
	print("CH1 FAIL ", errors.size())
	quit(1)


func _check_shape(game: Node, errors: Array[String]) -> void:
	var need := [
		"new_intro", "new_silence", "new_gap", "new_p1_rules", "new_cupboard",
		"new_water_1", "new_p2_lock", "new_rain", "new_hole",
		"new_scout_loggia", "new_scout_shaft", "new_scout_fire", "new_scout_stairs",
		"new_water_3", "new_p4_ready_stairs", "new_bunker_door", "new_gazon_returns",
		"new_last_night", "new_finale_loggias", "new_finale_shaft", "new_finale_fire",
		"new_lower_floors",
	]
	for id in need:
		if not game.by_id.has(id):
			errors.append("нет карточки %s" % id)
	if str(game.meta.get("opening_event", "")) != "new_intro":
		errors.append("пролог не new_intro")
	game.start_run(1)
	if str(game.pending.get("id", "")) != "new_intro":
		errors.append("ход 1: %s" % game.pending.get("id", ""))


func _check_text(game: Node, errors: Array[String]) -> void:
	var knock: Dictionary = game.by_id["knock_soft"]
	if str(knock.get("setup", "")).find("\n—") < 0:
		errors.append("в стуке нет прямой речи с новой строки")
	game.flags = {"saw_gap": true}
	var raisa: Dictionary = game._materialize(game.by_id["trader_shells"])
	if game._fill(str(raisa.get("setup", ""))).find("Через двор теперь близко") < 0:
		errors.append("Раиса молчит про дом напротив")
	game.flags = {}
	raisa = game._materialize(game.by_id["trader_shells"])
	if game._fill(str(raisa.get("setup", ""))).find("Через двор") >= 0:
		errors.append("Раиса говорит про дом без флага")
	game.flags = {"hole_grew": true}
	var low: Dictionary = game._materialize(game.by_id["new_lower_floors"])
	if game._fill(str(low.get("a", {}).get("death_line", ""))).find("на краю") < 0:
		errors.append("край ямы не попал в концовку")
	game.flags = {"rain_seen": true}
	var wet: Dictionary = game._materialize(game.by_id["new_scout_loggia"])
	var wet_flags: Array = wet.get("a", {}).get("set_flags", [])
	if not wet_flags.has("loggia_wet"):
		errors.append("мокрая лоджия не ставит флаг")
	game.flags = {"rain_seen": true, "loggia_dry": true}
	var dry: Dictionary = game._materialize(game.by_id["new_scout_loggia"])
	if dry.get("a", {}).get("set_flags", []).has("loggia_wet"):
		errors.append("сухая лоджия всё ещё мокрая")


func _check_finales(game: Node, errors: Array[String]) -> void:
	var cases := [
		{"flags": ["route_chosen", "route_stairs", "p3_route"], "id": "flat_falls"},
		{"flags": ["route_chosen", "route_loggias", "p3_route"], "id": "new_finale_loggias"},
		{"flags": ["route_chosen", "route_shaft", "p3_route"], "id": "new_finale_shaft"},
		{"flags": ["route_chosen", "route_fire", "p3_route"], "id": "new_finale_fire"},
		{"flags": ["route_chosen", "route_stairs", "slept_late"], "id": "new_lower_floors"},
		{"flags": [], "id": "new_lower_floors"},
	]
	for row in cases:
		_arm(game, row.flags)
		var finale: Dictionary = game._finale_event()
		if str(finale.get("id", "")) != str(row.id):
			errors.append("финал %s вместо %s" % [finale.get("id", ""), row.id])


func _check_routes(game: Node, errors: Array[String]) -> void:
	var routes := [
		{"flags": ["route_chosen", "route_stairs"], "id": "flat_falls", "roof": "roof_loud"},
		{"flags": ["route_chosen", "route_loggias"], "id": "new_finale_loggias", "roof": "roof_friends"},
		{"flags": ["route_chosen", "route_loggias", "loggia_wet"], "id": "new_finale_loggias", "roof": "roof_friends"},
		{"flags": ["route_chosen", "route_shaft"], "id": "new_finale_shaft", "roof": "roof_machine"},
		{"flags": ["route_chosen", "route_shaft", "shaft_wrong"], "id": "new_finale_shaft", "roof": "roof_machine"},
		{"flags": ["route_chosen", "route_fire"], "id": "new_finale_fire", "roof": "roof_kid"},
		{"flags": ["route_chosen", "route_fire", "yard_hole"], "id": "new_finale_fire", "roof": "roof_kid"},
	]
	for row in routes:
		for which in ["a", "b"]:
			_arm(game, row.flags)
			game.stats["health"] = 40
			game.stats["sanity"] = 6
			game.stats["food"] = 6
			game.stats["ammo"] = 4
			game.pending = game._materialize(game.by_id[str(row.id)])
			var reveal: Dictionary = game.choose(which)
			if bool(reveal.get("battle_gate", false)):
				game.begin_battle()
				if game.battle == null or not game.battle.autoplay():
					errors.append("%s %s бой не выигран" % [row.id, which])
					continue
				reveal = game.finish_battle(true)
			if bool(reveal.get("dead", false)) or not game.chapter_break:
				errors.append("%s %s не выводит на крышу" % [row.id, which])
				continue
			if not game.flags.get(str(row.roof), false):
				errors.append("%s не ставит %s" % [row.id, row.roof])
			if game.ending_peaceful:
				errors.append("%s открывает экран смерти" % row.id)
	_arm(game, ["zina_bunker"])
	game.day = 27
	game.pending = game.by_id["new_bunker_door"]
	game.stats["health"] = 40
	var bunker: Dictionary = game.choose("a")
	if not bool(bunker.get("dead", false)) or game.ending_title != "Бункер без номера":
		errors.append("бункер: %s" % game.ending_title)
	elif not game.ending_peaceful:
		errors.append("бункер выглядит как смерть")
	_arm(game, ["believed_soldier", "evac_lie"])
	game.day = 27
	game.pending = game.by_id["new_gazon_returns"]
	game.stats["health"] = 40
	var noon: Dictionary = game.choose("a")
	if not bool(noon.get("dead", false)) or game.ending_title != "Полдень":
		errors.append("полдень: %s" % game.ending_title)
	_arm(game, [])
	game.day = 30
	game.pending = game._materialize(game.by_id["new_lower_floors"])
	game.stats["health"] = 40
	var water: Dictionary = game.choose("b")
	if not bool(water.get("dead", false)) or game.ending_title != "Нижние этажи":
		errors.append("нижние этажи: %s" % game.ending_title)
	if int(game.stats.get("health", 0)) <= 0:
		errors.append("нижние этажи списали здоровье")
	elif not game.ending_peaceful:
		errors.append("нижние этажи выглядят как смерть")
	game.start_run(9)
	game.lang = "ru"
	game._apply_lang_meta()
	if game.chapter_title(1) != "Пока дом дышит":
		errors.append("глава называется %s" % game.chapter_title(1))
	game.stats["health"] = 40
	game.stats["sanity"] = 6
	game._conclude({"kill": true, "text": "Зеркало не врало.", "death_title": "Зеркало не врёт", "death_line": "Ты открыл назло себе."}, {}, "mirror_day", "b")
	if game.ending_peaceful or game.ending_title != "Зеркало не врёт":
		errors.append("именная смерть стала концовкой")


func _check_rolls(game: Node, errors: Array[String]) -> void:
	game.start_run(4)
	var saw_food := false
	var saw_bug := false
	var raw: Dictionary = game.by_id["new_cupboard"]["a"]
	for i in 80:
		game.rng.seed = 1000 + i
		var branch: Dictionary = game._resolve_branch(raw)
		if branch.has("battle"):
			saw_bug = true
			if str(branch.get("battle", {}).get("enemy", "")) != "cockroach":
				errors.append("в шкафу не таракан")
		elif int(branch.get("effects", {}).get("food", 0)) == 2:
			saw_food = true
	if not saw_food or not saw_bug:
		errors.append("шкаф не даёт оба исхода")
	game.flags = {"yard_hole": true}
	var cost: Dictionary = game._conditional_effects(game.by_id["new_finale_fire"]["a"])
	if int(cost.get("health", 0)) != -1:
		errors.append("край ямы не стоит здоровья")
	game.flags["hole_bridged"] = true
	cost = game._conditional_effects(game.by_id["new_finale_fire"]["a"])
	if int(cost.get("health", 0)) != 0:
		errors.append("доска не отменяет цену края")


func _check_milestones(game: Node, errors: Array[String]) -> void:
	_arm(game, [])
	game.day = 10
	game.seen["new_p1_rules"] = 4
	var card: Dictionary = game._pick("")
	if str(card.get("id", "")) != "new_p1_rules":
		errors.append("ход 10 не держит правила: %s" % card.get("id", ""))
	game.flags["p1_rules"] = true
	card = game._pick("")
	if str(card.get("id", "")) != "new_p2_lock":
		errors.append("после правил не замок: %s" % card.get("id", ""))
	game.day = 15
	game.seen["new_p2_lock"] = 3
	card = game._pick("")
	if str(card.get("id", "")) != "new_p2_lock":
		errors.append("ход 15 не держит замок: %s" % card.get("id", ""))
	game.flags["p2_lock"] = true
	game.day = 24
	game.seen["new_scout_stairs"] = 2
	card = game._pick("")
	if str(card.get("id", "")) != "new_scout_stairs":
		errors.append("ход 24 не держит путь: %s" % card.get("id", ""))
	game.flags["route_chosen"] = true
	game.flags["route_stairs"] = true
	game.flags["p3_route"] = true
	game.day = 28
	game.seen["new_p4_ready_stairs"] = 2
	card = game._pick("")
	if str(card.get("id", "")) != "new_p4_ready_stairs":
		errors.append("ход 28 не держит сборы: %s" % card.get("id", ""))
	game.flags["p4_ready"] = true
	card = game._pick("")
	if str(card.get("id", "")).begins_with("new_p4"):
		errors.append("веха 4 повторяется")


func _walk(game: Node, errors: Array[String]) -> void:
	game.start_run(11)
	game.stats["health"] = 40
	game.stats["sanity"] = 8
	game.stats["food"] = 8
	game.stats["ammo"] = 4
	var guard := 0
	while not game.run_over and not game.chapter_break and guard < 40:
		var event_id := str(game.pending.get("id", ""))
		if event_id == "":
			errors.append("пустая карточка на ходе %d" % game.day)
			return
		var which := "b" if event_id == "new_bunker_door" or event_id == "new_gazon_returns" or event_id == "cult_due" else "a"
		if event_id == "new_last_night":
			which = "a"
		game.stats["health"] = maxi(int(game.stats.get("health", 0)), 24)
		game.stats["sanity"] = maxi(int(game.stats.get("sanity", 0)), 4)
		game.stats["food"] = maxi(int(game.stats.get("food", 0)), 4)
		var reveal: Dictionary = game.choose(which)
		if bool(reveal.get("battle_gate", false)):
			game.begin_battle()
			var won := false
			if game.battle != null:
				won = game.battle.autoplay()
			reveal = game.finish_battle(won)
		if game.chapter_break:
			break
		guard += 1
	if guard >= 40 and not game.chapter_break and not game.run_over:
		errors.append("проход застрял")
	elif game.chapter_break:
		game.advance_chapter()
		if str(game.pending.get("id", "")) != "roof_wake":
			errors.append("после квартиры не крыша, а %s" % game.pending.get("id", ""))
		elif str(game.pending.get("setup", "")).find("рубероиде") < 0:
			errors.append("крыша без нового пробуждения")


func _arm(game: Node, flags: Array) -> void:
	game.start_run(3)
	game.chapter = 1
	game.day = 30
	game.run_over = false
	game.won = false
	game.chapter_break = false
	for flag in flags:
		game.flags[str(flag)] = true
		game.flag_order.append(str(flag))
