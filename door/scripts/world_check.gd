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
	var closed := 0
	for item in world.exits():
		if not bool(item.get("enabled", false)):
			closed += 1
	if closed < 2:
		errors.append("в коридоре мало закрытых выходов")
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
	if errors.is_empty():
		print("WORLD OK")
		quit(0)
	else:
		for err in errors:
			push_error(err)
		print("WORLD FAIL ", errors.size())
		quit(1)
