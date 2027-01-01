extends Node
## Комнаты квартиры 15. Глава на карточках не трогается, пока не включён режим мира.
## Осмотр — плитки объектов. Митя приходит сам, после ходов или к ночи.

const ROOMS_PATH := "res://data/world/rooms.json"
const ITEMS_PATH := "res://data/world/items.json"
const ARCS_PATH := "res://data/world/arcs_ch1.json"
const INSPECT_PATH := "res://data/world/inspect.json"
const HOTSPOTS_PATH := "res://data/world/hotspots.json"
const MITYA_TURNS := 8
const MITYA_STAIRS := "res://assets/events/mitya_stairs.webp"
const MITYA_PEEP := "res://assets/events/mitya_peephole.webp"
const RAT_ART := "res://art/mobs/rat_dima.png"
const DAY_NAMES: PackedStringArray = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
const START_CLOCK := 8 * 60 + 15
## Свет комнаты. Ночь 21:00–06:00, день 08:00–19:00, плавно на рассвете и закате.
const DAWN_START := 6 * 60
const DAY_START := 8 * 60
const DUSK_START := 19 * 60
const NIGHT_START := 21 * 60
const DAY_LIFT := 0.12

var armed := false
var running := false
var loaded := false
var rooms: Dictionary = {}
var room_list: Array = []
var items_catalog: Dictionary = {}
var arcs: Array = []
var inspect_rows: Array = []
var hotspots: Dictionary = {}
var gap_turns := 8
## Старая сетка плиток. По умолчанию выключена: значки стоят на объектах.
var inspect_grid := false
var seen_look: Dictionary = {}
var start_room := "hall"
var room_id := ""
var minutes := 0
var turns := 0
var looking := false
var looked: Dictionary = {}
var look_visit: Dictionary = {}
var done: Dictionary = {}
var revealed: Dictionary = {}
var hidden: Dictionary = {}
var locks: Dictionary = {}
var done_arcs: Dictionary = {}
var arc_seen_turn: Dictionary = {}
var last_result := ""
var show_result := false
var queued_battle: Dictionary = {}
var object_notes: Dictionary = {}
var mitya_open := false
var mitya_peephole := false
var battle_from_world := false
var pending_reward: Dictionary = {}
var light_follow := true
var light_minute := START_CLOCK
var costs := {
	"move": 15,
	"look_first": 30,
	"look_again": 10,
	"take": 15,
	"search": 30,
	"fix": 60,
	"battle": 30,
	"sleep": 240,
}


func _ready() -> void:
	load_world()


func load_world() -> bool:
	rooms.clear()
	room_list.clear()
	items_catalog.clear()
	arcs.clear()
	var pack := _read_dict(ROOMS_PATH)
	if pack.is_empty():
		loaded = false
		push_error("Откроешь дверь: не читается " + ROOMS_PATH)
		return false
	start_room = str(pack.get("start", "hall"))
	var list: Array = pack.get("rooms", [])
	for item in list:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", ""))
		if id == "":
			continue
		rooms[id] = item
		room_list.append(id)
	var items_pack := _read_dict(ITEMS_PATH)
	for item in items_pack.get("items", []):
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) != "":
			items_catalog[str(item.get("id", ""))] = item
	var arc_pack := _read_dict(ARCS_PATH)
	gap_turns = maxi(1, int(arc_pack.get("gap_turns", 8)))
	var listed: Variant = arc_pack.get("arcs", [])
	if typeof(listed) == TYPE_ARRAY:
		arcs = listed
	inspect_rows.clear()
	var inspect_pack := _read_dict(INSPECT_PATH)
	var rows: Variant = inspect_pack.get("objects", [])
	if typeof(rows) == TYPE_ARRAY:
		inspect_rows = rows
	hotspots.clear()
	var spot_pack := _read_dict(HOTSPOTS_PATH)
	var rooms_spots: Variant = spot_pack.get("rooms", {})
	if typeof(rooms_spots) == TYPE_DICTIONARY:
		hotspots = rooms_spots
	loaded = not rooms.is_empty()
	return loaded


func start(at: String = "") -> void:
	load_world()
	minutes = 0
	turns = 0
	looking = false
	looked.clear()
	look_visit.clear()
	done.clear()
	revealed.clear()
	hidden.clear()
	locks.clear()
	done_arcs.clear()
	arc_seen_turn.clear()
	last_result = ""
	show_result = false
	queued_battle = {}
	object_notes.clear()
	seen_look.clear()
	mitya_open = false
	mitya_peephole = false
	battle_from_world = false
	pending_reward = {}
	Game.items.clear()
	var dest := at if at != "" else start_room
	if not rooms.has(dest):
		dest = "hall" if rooms.has("hall") else (room_list[0] if not room_list.is_empty() else "")
	room_id = dest
	running = room_id != ""
	if running:
		_note_enter()


func room() -> Dictionary:
	return rooms.get(room_id, {})


func item_spec(id: String) -> Dictionary:
	var found: Variant = items_catalog.get(id, {})
	return found if typeof(found) == TYPE_DICTIONARY else {}


func clock_text() -> String:
	var total := START_CLOCK + minutes
	var day := int(total / (24 * 60)) % DAY_NAMES.size()
	if day < 0:
		day += DAY_NAMES.size()
	var clock := total % (24 * 60)
	if clock < 0:
		clock += 24 * 60
	return "%s %02d:%02d" % [DAY_NAMES[day], int(clock / 60), clock % 60]


func hours_from_start() -> int:
	return int(minutes / 60)


func hour_of_day() -> int:
	return int(clock_minute() / 60)


func clock_minute() -> int:
	var total := START_CLOCK + minutes
	var clock := total % (24 * 60)
	if clock < 0:
		clock += 24 * 60
	return clock


func minute_of_day() -> int:
	if not light_follow:
		return clampi(light_minute, 0, 24 * 60 - 1)
	return clock_minute()


func set_light_minute(minute: int) -> void:
	light_follow = false
	light_minute = clampi(minute, 0, 24 * 60 - 1)


func follow_light() -> void:
	light_follow = true


## day — непрозрачность дневного слоя поверх ночи, 0…1.
## Комната без дневного рисунка остаётся ночной, lift чуть поднимает яркость днём.
func daylight() -> Dictionary:
	var m := minute_of_day()
	var day := 0.0
	var phase := "ночь"
	if m >= DAY_START and m < DUSK_START:
		day = 1.0
		phase = "день"
	elif m >= DAWN_START and m < DAY_START:
		day = float(m - DAWN_START) / float(DAY_START - DAWN_START)
		phase = "рассвет"
	elif m >= DUSK_START and m < NIGHT_START:
		day = 1.0 - float(m - DUSK_START) / float(NIGHT_START - DUSK_START)
		phase = "закат"
	var edge := sin(clampf(day, 0.0, 1.0) * PI)
	var tint := Color(0, 0, 0, 0)
	if phase == "рассвет":
		tint = Color(0.62, 0.74, 0.98, edge * 0.18)
	elif phase == "закат":
		tint = Color(1.0, 0.46, 0.22, edge * 0.16)
	return {
		"day": day,
		"phase": phase,
		"tint": tint,
		"lift": lerpf(1.0, 1.0 + DAY_LIFT, day),
	}


func room_art(id: String = "") -> Dictionary:
	var here: Dictionary = rooms.get(id if id != "" else room_id, {})
	var art: Variant = here.get("art", {})
	return art if typeof(art) == TYPE_DICTIONARY else {}


func cost_of(kind: String) -> int:
	return maxi(0, int(costs.get(kind, 15)))


func set_cost(kind: String, value: int) -> void:
	if not costs.has(kind):
		return
	costs[kind] = maxi(0, value)


func action_minutes(action: Dictionary) -> int:
	var kind := str(action.get("cost", ""))
	if kind != "" and costs.has(kind):
		return cost_of(kind)
	if action.has("min"):
		return maxi(0, int(action.get("min", 0)))
	return cost_of("take")


func spend(amount: int) -> void:
	if amount <= 0:
		return
	minutes += amount
	turns += 1


func shift_minutes(amount: int) -> void:
	minutes = maxi(0, minutes + amount)


func playable(id: String) -> bool:
	if not rooms.has(id):
		return false
	return bool(rooms[id].get("playable", true))


func exit_lock(from_id: String, to_id: String, raw: Dictionary) -> String:
	var key := "%s|%s" % [from_id, to_id]
	if locks.has(key):
		return str(locks[key])
	return str(raw.get("lock", ""))


func exits() -> Array:
	var out: Array = []
	for item in room().get("exits", []):
		if out.size() >= 4 or typeof(item) != TYPE_DICTIONARY:
			continue
		var to_id := str(item.get("to", ""))
		var lock := exit_lock(room_id, to_id, item)
		var open := playable(to_id) and lock == ""
		out.append({
			"to": to_id,
			"label": str(item.get("label", rooms.get(to_id, {}).get("name", to_id))),
			"enabled": open,
			"lock": lock,
			"sub": _lock_label(lock) if not open and lock != "" else ("" if open else "закрыто"),
		})
	return out


func try_move(to_id: String) -> bool:
	var picked: Dictionary = {}
	for item in exits():
		if str(item.get("to", "")) == to_id:
			picked = item
			break
	if picked.is_empty() or not bool(picked.get("enabled", false)):
		return false
	looking = false
	show_result = false
	last_result = ""
	look_visit[room_id] = false
	spend(cost_of("move"))
	room_id = to_id
	look_visit[room_id] = false
	_note_enter()
	return true


func teleport(to_id: String) -> bool:
	if not rooms.has(to_id):
		return false
	looking = false
	show_result = false
	last_result = ""
	room_id = to_id
	look_visit[room_id] = false
	running = true
	_note_enter()
	return true


## Первый «Осмотреться» после входа тратит время. «К выходам» и повторное
## открытие списка в этом же визите время не тратят.
func open_look() -> Dictionary:
	looking = true
	if bool(look_visit.get(room_id, false)):
		return {"paid": false, "minutes": 0}
	var first := not bool(looked.get(room_id, false))
	var amount := cost_of("look_first" if first else "look_again")
	spend(amount)
	looked[room_id] = true
	look_visit[room_id] = true
	return {"paid": true, "minutes": amount}


func close_look() -> void:
	looking = false
	show_result = false


func visible_actions() -> Array:
	var out: Array = []
	for action in room().get("actions", []):
		if typeof(action) == TYPE_DICTIONARY and _action_visible(action):
			out.append(action)
	return out


func perform(action_id: String) -> Dictionary:
	var action := _find_action(room_id, action_id)
	if action.is_empty() or not _action_visible(action):
		return {}
	var before := room_id
	queued_battle = {}
	var amount := action_minutes(action)
	spend(amount)
	return _commit_action(action, amount, before)


func _commit_action(action: Dictionary, amount: int, before: String) -> Dictionary:
	var applied := apply_effects(action.get("effects", {}))
	_apply_flag_list(action.get("set_flags", []), true)
	_apply_flag_list(action.get("clear_flags", []), false)
	if bool(action.get("once", false)):
		done[_key(before, str(action.get("id", "")))] = true
	var text := str(applied.get("text", ""))
	if text == "":
		text = str(action.get("result", ""))
	last_result = text
	show_result = text != ""
	if room_id != before:
		looking = false
		look_visit[room_id] = false
		_note_enter()
	return {
		"ok": true,
		"text": text,
		"minutes": amount,
		"moved": room_id != before,
		"battle": queued_battle.duplicate(true),
	}


func apply_effects(effects: Variant) -> Dictionary:
	var override := ""
	if typeof(effects) != TYPE_DICTIONARY:
		return {"text": override}
	var stats := {}
	for key in (effects as Dictionary).keys():
		var name := str(key)
		var value: Variant = (effects as Dictionary)[key]
		match name:
			"food", "health", "sanity", "ammo":
				stats[name] = value
			"give_item":
				_give_any(value)
			"take_item":
				_take_any(value)
			"set_flags":
				_apply_flag_list(value, true)
			"clear_flags":
				_apply_flag_list(value, false)
			"reveal_action":
				_reveal(str(value))
			"hide_action":
				_hide(str(value))
			"lock_exit":
				_set_lock(value, true)
			"unlock_exit":
				_set_lock(value, false)
			"advance_min":
				minutes = maxi(0, minutes + int(value))
			"go_room":
				var dest := str(value)
				if playable(dest):
					room_id = dest
			"chance_battle":
				if typeof(value) == TYPE_DICTIONARY and roll_chance(value):
					queued_battle = (value as Dictionary).duplicate(true)
					var blurb := str(queued_battle.get("blurb", ""))
					if blurb != "":
						override = blurb
			_:
				pass
	if not stats.is_empty():
		Game._apply_effects(stats)
	return {"text": override}


func roll_chance(spec: Dictionary) -> bool:
	var p := float(spec.get("p", 0.0))
	if p <= 0.0:
		return false
	if p >= 1.0:
		return true
	return Game.rng.randf() < p


func arcs_due(reason: String, place: String = "") -> Array:
	var found: Array = []
	var where := place if place != "" else room_id
	for arc in arcs:
		if typeof(arc) != TYPE_DICTIONARY:
			continue
		if arc_matches(arc, reason, where):
			found.append(arc)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := int(a.get("priority", 99))
		var pb := int(b.get("priority", 99))
		if pa == pb:
			return int(a.get("weight", 0)) > int(b.get("weight", 0))
		return pa < pb
	)
	return found


func arc_matches(arc: Dictionary, reason: String, place: String) -> bool:
	if not bool(arc.get("enabled", true)):
		return false
	var id := str(arc.get("id", ""))
	if id == "" or bool(done_arcs.get(id, false)):
		return false
	var trigger: Dictionary = arc.get("trigger", {}) if typeof(arc.get("trigger", {})) == TYPE_DICTIONARY else {}
	var on_enter := str(trigger.get("on_enter", ""))
	if reason == "enter":
		if on_enter == "" or on_enter != place:
			return false
	elif reason == "interval":
		if on_enter != "" and not bool(arc.get("interval", true)):
			return false
		if not _interval_ready(arc):
			return false
	else:
		return false
	if not _hours_ok(trigger):
		return false
	return _when_ok(trigger)


func _interval_ready(arc: Dictionary) -> bool:
	var gap := int(arc.get("gap_turns", gap_turns))
	if gap <= 0:
		gap = gap_turns
	var id := str(arc.get("id", ""))
	if not arc_seen_turn.has(id):
		return turns >= gap
	return turns - int(arc_seen_turn[id]) >= gap


func _note_enter() -> void:
	# Очередь карточек подключится позже. Сейчас только считаем, кто бы вышел.
	arcs_due("enter", room_id)


func _action_visible(action: Dictionary) -> bool:
	var id := str(action.get("id", ""))
	var key := _key(room_id, id)
	if bool(action.get("once", false)) and bool(done.get(key, false)):
		return false
	if bool(hidden.get(key, false)):
		return false
	var when: Dictionary = action.get("when", {}) if typeof(action.get("when", {})) == TYPE_DICTIONARY else {}
	var when_ok := _when_ok(when)
	if bool(action.get("start_hidden", false)) and not bool(revealed.get(key, false)):
		if when.is_empty():
			return false
		return when_ok
	return when_ok


func _when_ok(cond: Dictionary) -> bool:
	if cond.is_empty():
		return true
	for flag in cond.get("flags_all", []):
		if not Game.flags.get(str(flag), false):
			return false
	for flag in cond.get("flags_none", []):
		if Game.flags.get(str(flag), false):
			return false
	var any: Array = cond.get("flags_any", [])
	if not any.is_empty():
		var hit := false
		for flag in any:
			if Game.flags.get(str(flag), false):
				hit = true
				break
		if not hit:
			return false
	if not _has_items(cond.get("has_item", null)):
		return false
	if not _hours_ok(cond):
		return false
	if cond.has("hour_of_day") and not _hour_of_day_ok(cond.get("hour_of_day")):
		return false
	if cond.has("room") and str(cond.get("room", "")) != room_id:
		return false
	if cond.has("arc_done") and not _arcs_done(cond.get("arc_done")):
		return false
	var stat_rules: Dictionary = cond.get("stats", {}) if typeof(cond.get("stats", {})) == TYPE_DICTIONARY else {}
	for key in stat_rules.keys():
		var rule: Dictionary = stat_rules[key] if typeof(stat_rules[key]) == TYPE_DICTIONARY else {}
		var value := int(Game.stats.get(str(key), 0))
		if rule.has("min") and value < int(rule["min"]):
			return false
		if rule.has("max") and value > int(rule["max"]):
			return false
	return true


func _hours_ok(cond: Dictionary) -> bool:
	var hours := hours_from_start()
	if cond.has("min_hour") and hours < int(cond.get("min_hour", 0)):
		return false
	if cond.has("max_hour") and hours > int(cond.get("max_hour", 9999)):
		return false
	return true


func _hour_of_day_ok(spec: Variant) -> bool:
	var hour := hour_of_day()
	if typeof(spec) == TYPE_FLOAT or typeof(spec) == TYPE_INT:
		return hour == int(spec)
	if typeof(spec) != TYPE_DICTIONARY:
		return true
	var row: Dictionary = spec
	var lo := int(row.get("min", 0))
	var hi := int(row.get("max", 23))
	if lo <= hi:
		return hour >= lo and hour <= hi
	return hour >= lo or hour <= hi


func _has_items(spec: Variant) -> bool:
	if spec == null:
		return true
	if typeof(spec) == TYPE_STRING:
		return str(spec) == "" or Game.has_item(str(spec))
	if typeof(spec) != TYPE_ARRAY:
		return true
	for id in spec:
		if not Game.has_item(str(id)):
			return false
	return true


func _arcs_done(spec: Variant) -> bool:
	if typeof(spec) == TYPE_STRING:
		return str(spec) == "" or bool(done_arcs.get(str(spec), false))
	if typeof(spec) != TYPE_ARRAY:
		return true
	for id in spec:
		if not bool(done_arcs.get(str(id), false)):
			return false
	return true


func _find_action(in_room: String, action_id: String) -> Dictionary:
	var host: Dictionary = rooms.get(in_room, {})
	for action in host.get("actions", []):
		if typeof(action) == TYPE_DICTIONARY and str(action.get("id", "")) == action_id:
			return action
	return {}


func _give_any(value: Variant) -> void:
	if typeof(value) == TYPE_ARRAY:
		for id in value:
			Game.give_item(str(id))
		return
	Game.give_item(str(value))


func _take_any(value: Variant) -> void:
	if typeof(value) == TYPE_ARRAY:
		for id in value:
			Game.take_item(str(id))
		return
	Game.take_item(str(value))


func _apply_flag_list(value: Variant, on: bool) -> void:
	if typeof(value) == TYPE_STRING:
		_set_flag_state(str(value), on)
		return
	if typeof(value) != TYPE_ARRAY:
		return
	for flag in value:
		_set_flag_state(str(flag), on)


func _set_flag_state(flag: String, on: bool) -> void:
	if flag == "":
		return
	if on:
		Game._set_flag(flag)
		return
	Game.flags.erase(flag)
	Game.flag_order.erase(flag)


func _reveal(spec: String) -> void:
	var parsed := _split_action(spec)
	revealed[parsed] = true
	hidden.erase(parsed)


func _hide(spec: String) -> void:
	hidden[_split_action(spec)] = true


func _split_action(spec: String) -> String:
	if spec.find(".") >= 0:
		return spec
	return _key(room_id, spec)


func _set_lock(spec: Variant, on: bool) -> void:
	var from_id := room_id
	var to_id := ""
	var how := "boarded"
	if typeof(spec) == TYPE_STRING:
		var parts := str(spec).split("|")
		if parts.size() >= 2:
			from_id = parts[0]
			to_id = parts[1]
		else:
			to_id = str(spec)
	elif typeof(spec) == TYPE_DICTIONARY:
		from_id = str(spec.get("from", room_id))
		to_id = str(spec.get("to", ""))
		how = str(spec.get("lock", "boarded"))
	if to_id == "":
		return
	locks["%s|%s" % [from_id, to_id]] = how if on else ""


func _lock_label(lock: String) -> String:
	match lock:
		"boarded":
			return "заколочен"
		"flooded":
			return "залит"
		"":
			return ""
		_:
			return "закрыто"


func _key(in_room: String, action_id: String) -> String:
	return "%s.%s" % [in_room, action_id]


func is_night() -> bool:
	var hour := hour_of_day()
	return hour >= 21 or hour < 6


func inspect_objects() -> Array:
	var out: Array = []
	for obj in _rows_for(room_id):
		if typeof(obj) == TYPE_DICTIONARY:
			out.append(_object_view(obj))
	return out


func room_hotspots(id: String = "") -> Dictionary:
	var found: Variant = hotspots.get(id if id != "" else room_id, {})
	return found if typeof(found) == TYPE_DICTIONARY else {}


func object_spot(object_id: String, id: String = "") -> Dictionary:
	var pack := room_hotspots(id)
	var objects: Variant = pack.get("objects", {})
	if typeof(objects) != TYPE_DICTIONARY:
		return {}
	var spot: Variant = (objects as Dictionary).get(object_id, {})
	return spot if typeof(spot) == TYPE_DICTIONARY else {}


func exit_spot(to_id: String, id: String = "") -> Dictionary:
	var pack := room_hotspots(id)
	var exits: Variant = pack.get("exits", {})
	if typeof(exits) != TYPE_DICTIONARY:
		return {}
	var spot: Variant = (exits as Dictionary).get(to_id, {})
	return spot if typeof(spot) == TYPE_DICTIONARY else {}


func mark_seen(object_id: String) -> void:
	seen_look[_ikey({"room": room_id, "id": object_id})] = true


func object_seen(object_id: String) -> bool:
	return bool(seen_look.get(_ikey({"room": room_id, "id": object_id}), false))


func choose_inspect(object_id: String, choice_id: String) -> Dictionary:
	var obj := _find_row(room_id, object_id)
	if obj.is_empty() or _object_done(obj):
		return {}
	var choice := _find_choice(obj, choice_id)
	if choice.is_empty():
		return {}
	var needs := str(choice.get("needs", ""))
	if needs != "" and not Game.has_item(needs):
		var deny := str(choice.get("deny", "Этого нет под рукой."))
		object_notes[_ikey(obj)] = deny
		last_result = deny
		show_result = true
		return {"ok": true, "text": deny, "battle": {}, "moved": false}
	var action_id := str(choice.get("action", ""))
	if action_id != "":
		return _choose_action(obj, action_id)
	var before := room_id
	queued_battle = {}
	var amount := _choice_minutes(choice)
	if amount > 0:
		spend(amount)
	var outcome := _resolve_choice(choice)
	var text := str(outcome.get("text", ""))
	if bool(choice.get("resolve", true)):
		_mark_object(obj)
	object_notes[_ikey(obj)] = text
	last_result = text
	show_result = text != ""
	var fight: Dictionary = outcome.get("battle", {})
	if not fight.is_empty():
		queued_battle = fight.duplicate(true)
		var reward: Variant = fight.get("reward", {})
		pending_reward = (reward as Dictionary).duplicate(true) if typeof(reward) == TYPE_DICTIONARY else {}
		battle_from_world = true
	var moved := room_id != before
	if moved:
		looking = false
		look_visit[room_id] = false
		_note_enter()
	return {"ok": true, "text": text, "minutes": amount, "moved": moved, "battle": fight}


func mitya_ready() -> bool:
	if mitya_open:
		return false
	if bool(done_arcs.get("mitya_door", false)):
		return false
	if Game.flags.get("has_kid", false) or Game.flags.get("kid_left", false):
		return false
	if turns >= MITYA_TURNS:
		return true
	return is_night() and minutes >= 30


func raise_mitya() -> void:
	mitya_open = true
	mitya_peephole = false


func force_mitya() -> void:
	done_arcs.erase("mitya_door")
	mitya_open = true
	mitya_peephole = false


func mitya_image() -> String:
	return MITYA_PEEP if mitya_peephole else MITYA_STAIRS


func mitya_line() -> String:
	if mitya_peephole:
		return "В глазке лестница. Митя колотит в дверь, а по ступеням за ним поднимается крыса."
	return "Кто-то бегом поднимается по лестнице и колотит в дверь. Детский голос: «Откройте, она за мной!»"


func mitya_pick(which: String) -> Dictionary:
	if which == "peek":
		mitya_peephole = true
		return {"peek": true}
	if which == "back":
		mitya_peephole = false
		return {"peek": false}
	mitya_open = false
	mitya_peephole = false
	done_arcs["mitya_door"] = true
	arc_seen_turn["mitya_door"] = turns
	if which == "open":
		apply_effects({"food": -1, "sanity": 1, "set_flags": ["has_kid"]})
		spend(cost_of("battle"))
		var spec := {
			"enemy": "rat",
			"subtype": "a",
			"portrait": RAT_ART,
			"name": "Крыса за Митей",
			"blurb": "Митя влетает в прихожую, а крыса прыгает следом.",
			"reward": {"food": 1},
		}
		queued_battle = spec
		pending_reward = {"food": 1}
		battle_from_world = true
		last_result = "Митя сидит у стены и дрожит. Кроссовки мокрые по колено, хотя на лестнице сухо."
		show_result = true
		return {"battle": spec, "text": last_result}
	apply_effects({"sanity": -2, "set_flags": ["kid_left"]})
	spend(cost_of("take"))
	last_result = "Вы стоите у двери. Крыса пищит под ней, потом пищит Митя, потом оба смолкают. Утром на коврике остаются кроссовки тридцать пятого размера."
	show_result = true
	return {"text": last_result, "battle": {}}


func grant_pending_reward() -> void:
	if pending_reward.is_empty():
		battle_from_world = false
		return
	var reward := pending_reward.duplicate(true)
	pending_reward = {}
	battle_from_world = false
	apply_effects(reward)


func _choose_action(obj: Dictionary, action_id: String) -> Dictionary:
	var action := _find_action(room_id, action_id)
	if action.is_empty() or not _action_visible(action):
		_mark_object(obj)
		var already := "Уже осмотрено."
		object_notes[_ikey(obj)] = already
		last_result = already
		show_result = true
		return {"ok": true, "text": already, "battle": {}, "moved": false}
	var before := room_id
	queued_battle = {}
	var amount := action_minutes(action)
	spend(amount)
	var finished := _commit_action(action, amount, before)
	_mark_object(obj)
	object_notes[_ikey(obj)] = str(finished.get("text", ""))
	return finished


func _choice_minutes(choice: Dictionary) -> int:
	var kind := str(choice.get("cost", "take"))
	if kind == "" or kind == "none":
		return 0
	if choice.has("min"):
		return maxi(0, int(choice.get("min", 0)))
	return cost_of(kind)


func _resolve_choice(choice: Dictionary) -> Dictionary:
	var text := str(choice.get("result", ""))
	var roll: Variant = choice.get("roll", null)
	if typeof(roll) == TYPE_DICTIONARY:
		apply_effects(choice.get("effects", {}))
		var hit := roll_chance(roll)
		var branch: Variant = (roll as Dictionary).get("hit" if hit else "miss", {})
		if typeof(branch) == TYPE_DICTIONARY:
			apply_effects((branch as Dictionary).get("effects", {}))
			var line := str((branch as Dictionary).get("result", ""))
			if line != "":
				text = line
		return {"text": _with_flags(text, choice), "battle": {}}
	var battle: Dictionary = {}
	if typeof(choice.get("battle", null)) == TYPE_DICTIONARY:
		battle = (choice.get("battle") as Dictionary).duplicate(true)
	var unless := str(choice.get("battle_unless", ""))
	if unless != "" and Game.flags.get(unless, false):
		battle = {}
		var instead := str(choice.get("unless_result", ""))
		if instead != "":
			text = instead
	var rolled_in := true
	if not battle.is_empty():
		var p := float(battle.get("p", 1.0))
		rolled_in = p >= 1.0 or Game.rng.randf() < p
	var fight: Dictionary = {}
	if not battle.is_empty() and not rolled_in and choice.has("miss_effects"):
		apply_effects(choice.get("miss_effects", {}))
		var miss := str(choice.get("miss", ""))
		if miss != "":
			text = miss
	elif not battle.is_empty() and not rolled_in:
		apply_effects(choice.get("effects", {}))
		var miss_line := str(choice.get("miss", ""))
		if miss_line != "":
			text = miss_line
	else:
		apply_effects(choice.get("effects", {}))
		if not battle.is_empty():
			fight = battle
			var blurb := str(battle.get("blurb", ""))
			if blurb != "":
				text = blurb
	return {"text": _with_flags(text, choice), "battle": fight}


func _with_flags(text: String, choice: Dictionary) -> String:
	var extra: Variant = choice.get("result_if", {})
	if typeof(extra) != TYPE_DICTIONARY:
		return text
	for flag in (extra as Dictionary).keys():
		if not Game.flags.get(str(flag), false):
			continue
		var line := str((extra as Dictionary)[flag])
		if line == "":
			continue
		text = (text + " " + line) if text != "" else line
	return text


func _object_view(obj: Dictionary) -> Dictionary:
	var pack := _phase_pack(obj)
	var resolved := _object_done(obj)
	var note := str(object_notes.get(_ikey(obj), ""))
	var text := _pack_text(pack)
	if resolved:
		text = note if note != "" else "Уже осмотрено."
	elif note != "":
		text = text + "\n" + note
	var choices: Array = []
	if not resolved:
		var raw: Variant = pack.get("choices", [])
		if typeof(raw) == TYPE_ARRAY:
			for item in raw:
				if typeof(item) != TYPE_DICTIONARY:
					continue
				choices.append({
					"id": str(item.get("id", "")),
					"label": str(item.get("label", "")),
				})
				if choices.size() >= 2:
					break
	return {
		"id": str(obj.get("id", "")),
		"label": str(obj.get("label", "")),
		"crop": obj.get("crop", [0, 0, 1, 1]),
		"title": str(pack.get("title", obj.get("label", ""))),
		"text": text,
		"hot": _pack_hot(obj, pack),
		"done": resolved,
		"seen": object_seen(str(obj.get("id", ""))),
		"choices": choices,
	}


func _phase_pack(obj: Dictionary) -> Dictionary:
	var flagged: Variant = obj.get("when_flag", null)
	if typeof(flagged) == TYPE_DICTIONARY and not _object_done(obj):
		var flag := str((flagged as Dictionary).get("flag", ""))
		if flag != "" and Game.flags.get(flag, false):
			return flagged
	if is_night():
		var night: Variant = obj.get("night", null)
		if typeof(night) == TYPE_DICTIONARY:
			var pack := (night as Dictionary).duplicate(true)
			if str(pack.get("title", "")) == "":
				pack["title"] = obj.get("title", obj.get("label", ""))
			if not pack.has("text_water"):
				pack["text_water"] = obj.get("text_water", "")
			return pack
	return {
		"title": obj.get("title", obj.get("label", "")),
		"text": obj.get("text", ""),
		"hot": obj.get("hot", false),
		"hot_flag": obj.get("hot_flag", ""),
		"choices": obj.get("choices", []),
		"text_water": obj.get("text_water", ""),
	}


func _pack_text(pack: Dictionary) -> String:
	if str(pack.get("text_water", "")) != "" and Game.water_rank() >= 1:
		return str(pack.get("text_water", ""))
	return str(pack.get("text", ""))


func _pack_hot(obj: Dictionary, pack: Dictionary) -> bool:
	if _object_done(obj):
		return false
	var hot := bool(pack.get("hot", false))
	var flag := str(pack.get("hot_flag", obj.get("hot_flag", "")))
	if flag != "" and Game.flags.get(flag, false):
		hot = true
	return hot


func _object_done(obj: Dictionary) -> bool:
	if bool(done.get(_ikey(obj), false)):
		return true
	var sync := str(obj.get("sync", ""))
	if sync == "":
		return false
	return bool(done.get(_key(str(obj.get("room", room_id)), sync), false))


func _mark_object(obj: Dictionary) -> void:
	done[_ikey(obj)] = true


func _ikey(obj: Dictionary) -> String:
	return "look.%s.%s" % [str(obj.get("room", room_id)), str(obj.get("id", ""))]


func _rows_for(id: String) -> Array:
	var out: Array = []
	for row in inspect_rows:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("room", "")) == id:
			out.append(row)
	return out


func _find_row(id: String, object_id: String) -> Dictionary:
	for row in _rows_for(id):
		if str(row.get("id", "")) == object_id:
			return row
	return {}


func _find_choice(obj: Dictionary, choice_id: String) -> Dictionary:
	var pack := _phase_pack(obj)
	var raw: Variant = pack.get("choices", [])
	if typeof(raw) != TYPE_ARRAY:
		return {}
	for item in raw:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == choice_id:
			return item
	return {}


func _read_dict(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
