extends SceneTree
## Проверка комнат без окна: часы, выходы, действия, условия, арки.


func _initialize() -> void:
	var game: Node = root.get_node_or_null("Game")
	var world: Node = root.get_node_or_null("World")
	var errors: Array[String] = []
	if game == null or world == null:
		push_error("нет Game или World")
		quit(1)
		return
	game.load_data()
	if str(game.chapter_mode(1)) != "world":
		errors.append("у главы 1 нет mode world")
	if str(game.chapter_mode(2)) != "cards":
		errors.append("глава 2 не на карточках")
	if not world.load_world():
		errors.append("мир не читается")
	game.start_run(3)
	world.start("hall")
	if world.room_id != "hall":
		errors.append("старт не в зале")
	if world.clock_text() != "Пн 08:15":
		errors.append("часы старта %s" % world.clock_text())
	if world.try_move("entry"):
		errors.append("прихожая открылась")
	if not world.try_move("corridor"):
		errors.append("нет хода в коридор")
	if world.minutes != 15 or world.turns != 1 or world.clock_text() != "Пн 08:30":
		errors.append("переход %s ход %d" % [world.clock_text(), world.turns])
	var open_exits := 0
	for item in world.exits():
		if bool(item.get("enabled", false)):
			open_exits += 1
	if open_exits != 4:
		errors.append("в коридоре открыто выходов %d" % open_exits)
	world.locks["corridor|bath"] = "boarded"
	var bath_sub := ""
	for item in world.exits():
		if str(item.get("to", "")) == "bath":
			bath_sub = str(item.get("sub", ""))
	if bath_sub != "заколочен":
		errors.append("ванна не заколочена (%s)" % bath_sub)
	if not world.try_move("kitchen"):
		errors.append("нет хода на кухню")
	var labels: Array[String] = []
	for action in world.visible_actions():
		labels.append(str(action.get("label", "")))
	if ", ".join(labels) != "Стол, Плита, Шкаф":
		errors.append("кухня показала %s" % ", ".join(labels))
	var look: Dictionary = world.open_look()
	if not bool(look.get("paid", false)) or int(look.get("minutes", 0)) != 30:
		errors.append("первый осмотр %s" % str(look))
	var turns_after := int(world.turns)
	world.close_look()
	var again: Dictionary = world.open_look()
	if bool(again.get("paid", false)) or int(world.turns) != turns_after:
		errors.append("повтор списка списал время")
	world.close_look()
	var table: Dictionary = world.perform("table")
	if not bool(table.get("ok", false)) or not game.has_item("knife"):
		errors.append("нож не взят")
	if not game.flags.get("has_knife", false):
		errors.append("нет флага has_knife")
	if game.item_strike_bonus() != 1:
		errors.append("нож не даёт +1")
	var stove: Dictionary = world.perform("stove")
	if not game.flags.get("gas_known", false) or not bool(stove.get("ok", false)):
		errors.append("плита не сработала")
	var after_stove: Array[String] = []
	for action in world.visible_actions():
		after_stove.append(str(action.get("id", "")))
	if not after_stove.has("gas_on") or after_stove.has("table") or after_stove.has("stove"):
		errors.append("после плиты %s" % str(after_stove))
	var before_sanity := int(game.stats.get("sanity", 0))
	world.perform("gas_on")
	if int(game.stats.get("sanity", 0)) != before_sanity - 1:
		errors.append("газ не снял рассудок")
	game.stats["food"] = 0
	world.perform("cupboard")
	if int(game.stats.get("food", 0)) != 2:
		errors.append("шкаф дал еды %s" % str(game.stats.get("food", 0)))
	world.queued_battle = {}
	world.apply_effects({"chance_battle": {"p": 1, "enemy": "cockroach", "blurb": "Таракан."}})
	if str(world.queued_battle.get("enemy", "")) != "cockroach":
		errors.append("шанс боя не сработал")
	world.queued_battle = {}
	world.apply_effects({"chance_battle": {"p": 0, "enemy": "cockroach"}})
	if not world.queued_battle.is_empty():
		errors.append("нулевой шанс дал бой")
	world.minutes = 7 * 60
	if not world._when_ok({"min_hour": 7, "has_item": "knife", "room": "kitchen"}):
		errors.append("условие часа и ножа не прошло")
	if world._when_ok({"max_hour": 3}):
		errors.append("max_hour пропустил поздний час")
	world.arcs.append({
		"id": "check_enter",
		"enabled": true,
		"gap_turns": 8,
		"interval": false,
		"weight": 2,
		"priority": 1,
		"trigger": {"on_enter": "hall", "flags_none": ["kid_left"]},
		"place": "hall",
		"steps": [],
	})
	world.turns = 3
	if world.arcs_due("enter", "hall").is_empty():
		errors.append("on_enter не видит зал")
	if not world.arcs_due("interval", "hall").is_empty():
		errors.append("интервал взял арку только на вход")
	world.arcs[-1]["interval"] = true
	world.turns = 8
	if world.arcs_due("interval", "kitchen").is_empty():
		errors.append("интервал не сработал на 8 ходу")
	world.try_move("corridor")
	var back := int(world.turns)
	world.try_move("kitchen")
	var paid: Dictionary = world.open_look()
	if not bool(paid.get("paid", false)) or int(paid.get("minutes", 0)) != 10:
		errors.append("повторный осмотр %s" % str(paid))
	if int(world.turns) != back + 2:
		errors.append("ходы после возврата %s" % str(world.turns))
	var saved_minutes := int(world.minutes)
	world.follow_light()
	world.minutes = 0
	var noon: Dictionary = world.daylight()
	if str(noon.get("phase", "")) != "день" or absf(float(noon.get("day", 0.0)) - 1.0) > 0.001:
		errors.append("полдень света %s" % str(noon))
	world.minutes = 20 * 60 - (8 * 60 + 15)
	var dusk: Dictionary = world.daylight()
	if str(dusk.get("phase", "")) != "закат" or absf(float(dusk.get("day", 0.0)) - 0.5) > 0.02:
		errors.append("закат %s" % str(dusk))
	var dusk_tint: Color = dusk.get("tint", Color(0, 0, 0, 0))
	if dusk_tint.a < 0.1 or dusk_tint.r < dusk_tint.b:
		errors.append("закат без тёплого света")
	world.minutes = 22 * 60 - (8 * 60 + 15)
	var night: Dictionary = world.daylight()
	if str(night.get("phase", "")) != "ночь" or float(night.get("day", 1.0)) > 0.001:
		errors.append("ночь %s" % str(night))
	world.minutes = 7 * 60 - (8 * 60 + 15)
	var dawn: Dictionary = world.daylight()
	if str(dawn.get("phase", "")) != "рассвет" or absf(float(dawn.get("day", 0.0)) - 0.5) > 0.02:
		errors.append("рассвет %s" % str(dawn))
	var dawn_tint: Color = dawn.get("tint", Color(0, 0, 0, 0))
	if dawn_tint.a < 0.1 or dawn_tint.b < dawn_tint.r:
		errors.append("рассвет без холодного света")
	var clock_before := str(world.clock_text())
	world.set_light_minute(22 * 60)
	var forced: Dictionary = world.daylight()
	if str(forced.get("phase", "")) != "ночь" or world.clock_text() != clock_before:
		errors.append("ползунок света сдвинул часы")
	world.follow_light()
	world.minutes = saved_minutes
	for room_id in ["hall", "corridor", "kitchen", "entry", "bath", "balcony", "toilet", "closet"]:
		var art: Dictionary = world.room_art(room_id)
		var night_path := str(art.get("night", ""))
		if night_path == "" or not FileAccess.file_exists(night_path):
			errors.append("нет ночного рисунка %s" % room_id)
	var hall_art: Dictionary = world.room_art("hall")
	var kitchen_art: Dictionary = world.room_art("kitchen")
	if not FileAccess.file_exists(str(hall_art.get("day", ""))) or not FileAccess.file_exists(str(kitchen_art.get("day", ""))):
		errors.append("нет дневного зала или кухни")
	if str(world.room_art("corridor").get("day", "")) != "":
		errors.append("у коридора появился день")
	world.teleport("kitchen")
	var table_done := false
	var fridge_day := false
	for obj in world.inspect_objects():
		if str(obj.get("id", "")) == "table" and bool(obj.get("done", false)):
			table_done = true
		if str(obj.get("id", "")) == "fridge" and bool(obj.get("hot", false)):
			fridge_day = true
	if not table_done:
		errors.append("стол не отмечен после ножа")
	if fridge_day:
		errors.append("днём холодильник с меткой")
	if world.inspect_objects().size() < 6:
		errors.append("на кухне мало плиток")
	world.minutes = 23 * 60 + 40 - (8 * 60 + 15)
	var fridge_night := false
	for obj in world.inspect_objects():
		if str(obj.get("id", "")) == "fridge" and bool(obj.get("hot", false)):
			fridge_night = true
	if not fridge_night:
		errors.append("ночью холодильник без метки")
	for id in ["hall", "corridor", "kitchen", "entry", "bath", "balcony", "toilet", "closet"]:
		world.teleport(id)
		if world.inspect_objects().is_empty():
			errors.append("нет осмотра в %s" % id)
		if not world.playable(id):
			errors.append("закрыта %s" % id)
		for obj in world.inspect_objects():
			if world.object_spot(str(obj.get("id", "")), id).is_empty():
				errors.append("нет точки %s в %s" % [str(obj.get("id", "")), id])
		for item in world.exits():
			if world.exit_spot(str(item.get("to", "")), id).is_empty():
				errors.append("нет выхода %s в %s" % [str(item.get("to", "")), id])
	if errors.is_empty():
		print("WORLD OK")
		quit(0)
	else:
		for err in errors:
			push_error(err)
		print("WORLD FAIL ", errors.size())
		quit(1)
