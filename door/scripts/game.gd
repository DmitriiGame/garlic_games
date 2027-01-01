extends Node
## Три главы по 30 дней. Тексты, условия и эффекты читаются из data/events.json.

const RES_PATH := "res://data/events.json"
const USER_PATH := "user://events.json"
const CHECKPOINT_PATH := "user://chapter_checkpoint.json"
const META_PATH := "user://meta.cfg"
const WEAPON_ORDER: Array[String] = ["baguette", "pan", "crowbar", "rifle"]
const STAT_ORDER: Array[String] = ["food", "health", "sanity", "ammo"]
const KNOWN_SCENES: Array[String] = [
	"door", "open", "basement", "window", "stranger", "radio", "dog", "street",
	"mirror", "kid", "horde", "gun", "letter", "food", "cult", "soldier", "quiet",
	"roof_tent", "roof_rain", "rooftops", "drone", "pigeon", "stairs_up",
	"road", "camp", "car", "dacha", "wedding",
]
## Новые локации пока без своих рисунков: одна карта на все фоллбэки.
const SCENE_ART_FALLBACK := {
	"roof_tent": "window",
	"roof_rain": "street",
	"rooftops": "street",
	"drone": "radio",
	"pigeon": "window",
	"stairs_up": "door",
	"road": "street",
	"camp": "soldier",
	"car": "street",
	"dacha": "food",
	"wedding": "cult",
}

var data: Dictionary = {}
var meta: Dictionary = {}
var events: Array = []
var by_id: Dictionary = {}

var day: int = 1
var chapter: int = 1
var chapter_days: int = 30
var days_to_win: int = 90
var chapter_break: bool = false
var chapter_report: Dictionary = {}
var last_highlight: bool = false
var recent_types: Array[String] = []
var stats: Dictionary = {}
var flags: Dictionary = {}
var flag_order: Array[String] = []
var seen: Dictionary = {}
var span_turns: int = 0
var span_food_gain: bool = false
var span_sanity_drop: bool = false
var clamp_notes: Array[String] = []
var battle_hints: int = 0
var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var pending: Dictionary = {}
var run_over: bool = false
var won: bool = false
var ending_title: String = ""
var ending_line: String = ""
var ending_peaceful: bool = false
var last_reveal: Dictionary = {}
var source_label: String = RES_PATH
var using_override: bool = false
var awaiting_battle: bool = false
var battle_gate: bool = false
var battle = null
var _battle_pack: Dictionary = {}
var weapon: String = "baguette"
var best_weapon: String = "baguette"
var artifacts: Array[String] = []
var unlocked: Array[String] = []
var equipped: Array[String] = []
var held_weapon: String = ""
var offer_id: String = ""
var start_offers: Array[String] = []
var start_picked: bool = false
var run_effects: Dictionary = {}
var gear_catalog: Array = []
var en_events: Dictionary = {}
var meta_source: Dictionary = {}
var lang: String = "ru"
var tutorial_story: bool = false
var tutorial_match3: bool = false
var first_rifle_given: bool = false
var reduce_motion: bool = false
var loadout_done: bool = false
var flat_medal: bool = false
var bonus_max_hp: int = 0
var items: Array[String] = []
var deck: Array[String] = []
var offered_cards: Dictionary = {}


func _ready() -> void:
	load_data()


func active_data_path() -> String:
	# В редакторе всегда файл проекта, чтобы плагин и плейтест не расходились.
	# В сборке user://events.json перекрывает файл, если игрок правил тексты.
	if OS.has_feature("editor"):
		return RES_PATH
	if FileAccess.file_exists(USER_PATH):
		return USER_PATH
	return RES_PATH


func load_data() -> bool:
	var path := active_data_path()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty() and path != RES_PATH:
		text = FileAccess.get_file_as_string(RES_PATH)
		path = RES_PATH
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Откроешь дверь: не читается " + path)
		data = {}
		meta = {}
		events = []
		by_id = {}
		source_label = path
		return false
	data = parsed
	meta = data.get("meta", {})
	events = data.get("events", [])
	by_id.clear()
	var seen_ids := {}
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var id := str(ev.get("id", ""))
		if id == "" or seen_ids.has(id):
			push_error("Откроешь дверь: пустой или повторный id события")
			continue
		seen_ids[id] = true
		by_id[id] = ev
	days_to_win = int(meta.get("days_to_win", 90))
	chapter_days = int(meta.get("days_per_chapter", 30))
	_load_gear()
	_load_meta()
	meta_source = meta.duplicate(true)
	_apply_lang_meta()
	source_label = path
	using_override = path == USER_PATH
	return true


func save_data(new_data: Dictionary) -> String:
	var text := JSON.stringify(new_data, "\t")
	if text.is_empty():
		return "не удалось собрать JSON"
	var target := RES_PATH if OS.has_feature("editor") else USER_PATH
	var err := _write_text(target, text)
	if err != OK:
		return "запись не удалась (%s)" % error_string(err)
	load_data()
	if target == RES_PATH:
		return "записано в data/events.json"
	return "записано в user://events.json"


func clear_override() -> void:
	if FileAccess.file_exists(USER_PATH):
		DirAccess.remove_absolute(USER_PATH)
	load_data()


func start_run(fixed_seed: int = -1) -> void:
	load_data()
	if fixed_seed >= 0:
		seed_value = fixed_seed
	else:
		seed_value = randi() % 1000000
	rng.seed = seed_value
	_load_meta()
	weapon = "baguette"
	artifacts.clear()
	equipped.clear()
	held_weapon = ""
	run_effects.clear()
	offer_id = ""
	battle_gate = false
	loadout_done = false
	_roll_start_offers()
	_recompute_bonus()
	awaiting_battle = false
	battle = null
	day = 1
	chapter = 1
	chapter_break = false
	chapter_report = {}
	last_highlight = false
	recent_types.clear()
	days_to_win = int(meta.get("days_to_win", 90))
	chapter_days = int(meta.get("days_per_chapter", 30))
	flags.clear()
	flag_order.clear()
	seen.clear()
	items.clear()
	reset_deck()
	offered_cards.clear()
	span_turns = 0
	span_food_gain = false
	span_sanity_drop = false
	clamp_notes.clear()
	run_over = false
	won = false
	ending_title = ""
	ending_line = ""
	ending_peaceful = false
	last_reveal = {}
	stats.clear()
	var spec: Dictionary = meta.get("stats", {})
	for id in STAT_ORDER:
		stats[id] = int(spec.get(id, {}).get("start", 0))
	if flat_medal:
		stats["health"] = stat_max("health")
	pending = _materialize(_opening_or_pick(1))
	_note_shown_type(pending)
	save_checkpoint()


func stat_label(id: String) -> String:
	return str(meta.get("stats", {}).get(id, {}).get("label", id))


func stat_max(id: String) -> int:
	var base := maxi(1, int(meta.get("stats", {}).get(id, {}).get("max", 1)))
	if id == "health":
		base += bonus_max_hp
	return base


func night_hint() -> String:
	return str(meta.get("night_hint", ""))


func epitaphs(limit: int = 4) -> Array[String]:
	var map: Dictionary = meta.get("epithets", {})
	var out: Array[String] = []
	for i in range(flag_order.size() - 1, -1, -1):
		var flag := flag_order[i]
		if flags.get(flag, false) and map.has(flag):
			out.append(str(map[flag]))
		if out.size() >= limit:
			break
	return out


func choice_view(which: String) -> Dictionary:
	var raw: Dictionary = pending.get(which, {})
	var needs: Dictionary = raw.get("needs", {})
	var missing: Array[String] = []
	for key in needs.keys():
		var stat_id := str(key)
		if int(stats.get(stat_id, 0)) < int(needs[key]):
			missing.append(stat_label(stat_id))
	var enabled := missing.is_empty() or raw.has("blocked")
	var label := str(raw.get("label", "…"))
	var low := int(stats.get("sanity", 8)) <= 2
	var probe := label.to_lower()
	var watch := low and (probe.find("смотр") >= 0 or probe.find("слуш") >= 0 or probe.find("look") >= 0 or probe.find("listen") >= 0 or probe.find("watch") >= 0)
	return {
		"label": label,
		"enabled": enabled,
		"missing": missing,
		"flash": watch,
	}


func choose(which: String) -> Dictionary:
	var event: Dictionary = pending
	var raw: Dictionary = event.get(which, {})
	var branch := _resolve_branch(raw)
	var event_id := str(event.get("id", ""))
	if event_id != "":
		seen[event_id] = int(seen.get(event_id, 0)) + 1
	last_highlight = bool(event.get("highlight", false))
	var fight: Variant = branch.get("battle", {})
	if typeof(fight) == TYPE_DICTIONARY and not (fight as Dictionary).is_empty():
		_battle_pack = {"branch": branch, "event": event, "event_id": event_id, "spec": fight, "choice": which}
		awaiting_battle = false
		battle_gate = true
		battle = null
		last_reveal = {
			"text": _fill(str(branch.get("text", ""))),
			"lead": _fill(str(branch.get("lead", ""))),
			"deltas": {},
			"notes": [],
			"bad": false,
			"dead": false,
			"won": false,
			"battle_gate": true,
			"event_id": event_id,
			"choice": which,
			"scene": str(event.get("scene", "quiet")),
			"image": illustration_path(event),
			"highlight": last_highlight,
			"chapter_break": false,
		}
		return last_reveal
	return _conclude(branch, event, event_id, which)


func finish_battle(victory: bool) -> Dictionary:
	var pack: Dictionary = _battle_pack
	awaiting_battle = false
	if not victory:
		stats["health"] = 0
		run_over = true
		won = false
		ending_title = L("beaten")
		ending_line = str(battle.log_line) if battle else L("fight_bad")
		last_reveal = {
			"text": ending_line,
			"deltas": {"health": -int(stat_max("health"))},
			"notes": [],
			"bad": true,
			"dead": true,
			"won": false,
			"battle": false,
			"event_id": str(pack.get("event_id", "")),
			"choice": "",
			"scene": str(pack.get("event", {}).get("scene", "quiet")),
			"image": illustration_path(pack.get("event", {})),
			"highlight": false,
			"chapter_break": false,
		}
		battle = null
		return last_reveal
	var branch: Dictionary = (pack["branch"] as Dictionary).duplicate(true)
	var spec: Dictionary = pack["spec"]
	var effects: Dictionary = branch.get("effects", {}).duplicate(true)
	var reward: Dictionary = spec.get("reward", {})
	for key in reward.keys():
		effects[str(key)] = int(effects.get(key, 0)) + int(reward[key])
	effects["sanity"] = int(effects.get("sanity", 0)) + 1
	add_effect("guard", 1)
	if str(spec.get("enemy", "")) == "small_zombie":
		add_effect("fury", 2)
	var breath := str(branch.get("text", ""))
	if breath != "":
		breath += " "
	branch["text"] = breath + L("breath")
	if effects.is_empty():
		branch.erase("effects")
	else:
		branch["effects"] = effects
	battle = null
	return _conclude(branch, pack["event"], str(pack["event_id"]), str(pack.get("choice", "")))


func _conclude(branch: Dictionary, event: Dictionary, event_id: String, which: String) -> Dictionary:
	clamp_notes.clear()
	var effects: Dictionary = {}
	if typeof(branch.get("effects", {})) == TYPE_DICTIONARY:
		effects = (branch.get("effects", {}) as Dictionary).duplicate(true)
	for key in _conditional_effects(branch).keys():
		effects[key] = int(effects.get(key, 0)) + int(_conditional_effects(branch)[key])
	var deltas := _apply_effects(effects)
	var gained: Dictionary = deltas.duplicate()
	if event_id == "courier_cod" and which == "b" and flags.get("rule_three_knocks", false) and int(seen.get("courier_cod", 0)) >= 3 and int(deltas.get("sanity", 0)) > 0:
		var before_c := int(stats.get("sanity", 0))
		var extra_c := mini(stat_max("sanity"), before_c + 1)
		deltas["sanity"] = int(deltas.get("sanity", 0)) + (extra_c - before_c)
		stats["sanity"] = extra_c
	if event_id == "day27" and flags.get("warned_27", false) and int(deltas.get("sanity", 0)) > 0:
		var before_s := int(stats.get("sanity", 0))
		var bump_n := 1 + (1 if has_gear("magnet") else 0)
		var bumped := mini(stat_max("sanity"), before_s + bump_n)
		deltas["sanity"] = int(deltas.get("sanity", 0)) + (bumped - before_s)
		stats["sanity"] = bumped
	_apply_flags(branch)
	var notes: Array[String] = []
	notes.append_array(clamp_notes)
	var dead := bool(branch.get("kill", false))
	var cause := "kill" if dead else ""
	ending_peaceful = false
	var title := str(branch.get("death_title", ""))
	var line := str(branch.get("death_line", ""))
	if not dead and int(stats.get("health", 0)) <= 0:
		dead = true
		cause = "health"
	elif not dead and int(stats.get("sanity", 0)) <= 0:
		if flags.get("sanity_brink", false):
			dead = true
			cause = "sanity"
		else:
			stats["sanity"] = 1
			_set_flag("sanity_brink")
			notes.append(L("sit"))
	if event_id == "cat_food" and which == "a":
		add_effect("poison", 2)
	var status: Variant = branch.get("status", {})
	if typeof(status) == TYPE_DICTIONARY:
		for key in (status as Dictionary).keys():
			add_effect(str(key), int((status as Dictionary)[key]))
	if not dead:
		var upkeep_notes := _apply_upkeep(deltas, gained)
		notes.append_array(upkeep_notes)
		if int(stats.get("health", 0)) <= 0:
			dead = true
			cause = "hunger"
		elif int(stats.get("sanity", 0)) <= 0:
			if flags.get("sanity_brink", false):
				dead = true
				cause = "sanity"
			else:
				stats["sanity"] = 1
				_set_flag("sanity_brink")
				notes.append(L("sit"))
	if dead:
		run_over = true
		won = false
		equipped.clear()
		artifacts.clear()
		held_weapon = ""
		run_effects.clear()
		weapon = "baguette"
		offer_id = ""
		if title == "":
			match cause:
				"health":
					title = L("body_gave")
					line = L("body_line")
				"sanity":
					title = L("walked_out")
					line = L("walked_line")
				"hunger":
					title = L("hunger_title")
					line = L("hunger_line")
				_:
					title = L("series_end")
					line = _fill(str(branch.get("text", "")))
		ending_title = title
		ending_line = _fill(line) if line != "" else _fill(str(branch.get("text", "")))
		ending_peaceful = bool(branch.get("ending", false)) and cause == "kill"
	elif day >= chapter_days:
		if chapter >= _chapter_count():
			run_over = true
			won = true
			ending_title = str(meta.get("win_title", "Три адреса"))
			ending_line = str(meta.get("win_line", "Девяносто дней. Вы ещё дышите."))
		else:
			_mark_chapter_break()
	else:
		day += 1
		_tick_run_effects()
		if chapter == 1 and day == 13 and not unlocked.has("coffee"):
			unlock_gear("coffee")
			offer_id = "coffee"
		pending = _pick(event_id)
	if not dead:
		var found := str(branch.get("gear", ""))
		if found != "" and grant_gear(found):
			notes.append(gear_text(found, "name"))
	var bad := dead
	for key in deltas.keys():
		if int(deltas[key]) < 0:
			bad = true
	last_reveal = {
		"text": _fill(str(branch.get("text", ""))),
		"deltas": deltas,
		"notes": notes,
		"bad": bad,
		"dead": dead,
		"won": won,
		"event_id": event_id,
		"choice": which,
		"scene": str(event.get("scene", "quiet")),
		"image": illustration_path(event),
		"highlight": last_highlight,
		"chapter_break": chapter_break,
	}
	return last_reveal


func setup_text() -> String:
	return _fill(str(pending.get("setup", "…")))


func shown_setup() -> String:
	if lang != "en":
		return setup_text()
	var pack: Dictionary = en_events.get(str(pending.get("id", "")), {})
	var line := str(pack.get("setup", ""))
	return line if line != "" else setup_text()


func shown_outcome(reveal: Dictionary) -> String:
	var ru := str(reveal.get("text", ""))
	if lang != "en":
		return ru
	var pack: Dictionary = en_events.get(str(reveal.get("event_id", "")), {})
	var line := str(pack.get(str(reveal.get("choice", "a")) + "_text", ""))
	return line if line != "" else ru


func shown_choice(which: String, field: String) -> String:
	var raw: Dictionary = pending.get(which, {})
	var ru := str(raw.get(field, ""))
	if lang != "en":
		return ru
	var pack: Dictionary = en_events.get(str(pending.get("id", "")), {})
	var line := str(pack.get(which + "_" + field, ""))
	return line if line != "" else ru


func scene_id() -> String:
	return str(pending.get("scene", "quiet"))


func is_highlight() -> bool:
	return bool(pending.get("highlight", false))


func chapter_mode(number: int = -1) -> String:
	var info := _chapter_info(chapter if number < 0 else number)
	var mode := str(info.get("mode", "cards")).strip_edges()
	return mode if mode != "" else "cards"


func has_item(id: String) -> bool:
	return id != "" and items.has(id)


func give_item(id: String) -> void:
	if id == "" or items.has(id):
		return
	items.append(id)


func take_item(id: String) -> void:
	items.erase(id)


func item_strike_bonus() -> int:
	var bonus := 0
	for id in items:
		bonus += int(World.item_spec(id).get("battle_damage", 0))
	return bonus


func chapter_title(number: int = -1) -> String:
	var info := _chapter_info(chapter if number < 0 else number)
	var name := str(info.get("name", ""))
	return name if name != "" else ("Chapter" if lang == "en" else "Глава")


func total_day() -> int:
	return (chapter - 1) * chapter_days + day


func header_text() -> String:
	if lang == "en":
		return "Chapter %d · %s · Turn %02d" % [chapter, chapter_title(), day]
	return "Глава %d · %s · Ход %02d" % [chapter, chapter_title(), day]


func sound_key(event: Dictionary = {}) -> String:
	var source: Dictionary = event if not event.is_empty() else pending
	var named := str(source.get("sound", "")).strip_edges().replace("\\", "/")
	named = named.trim_prefix("res://audio/").trim_prefix("res://")
	for ext in [".ogg", ".wav"]:
		if named.ends_with(ext):
			named = named.trim_suffix(ext)
	var scene_name := str(source.get("scene", "quiet"))
	if named == "":
		named = "scenes/%s" % scene_name
	var path := "res://audio/%s.ogg" % named
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		return named
	var mapped := str(SCENE_ART_FALLBACK.get(scene_name, ""))
	if mapped != "":
		var fallback := "res://audio/scenes/%s.ogg" % mapped
		if ResourceLoader.exists(fallback) or FileAccess.file_exists(fallback):
			return "scenes/%s" % mapped
	return "scenes/%s" % scene_name


func illustration_path(event: Dictionary = {}) -> String:
	var source: Dictionary = event if not event.is_empty() else pending
	var named := str(source.get("image", "")).strip_edges().replace("\\", "/")
	named = named.trim_prefix("res://art/").trim_prefix("res://")
	if named == "":
		named = "scenes/%s" % str(source.get("scene", "quiet"))
	for ext in [".webp", ".jpg", ".jpeg", ".png"]:
		if named.ends_with(ext):
			named = named.trim_suffix(ext)
	var scene_name := str(source.get("scene", "quiet"))
	var path := "res://art/%s.webp" % named
	if _resource_exists(path):
		return path
	var by_scene := "res://art/scenes/%s.webp" % scene_name
	if _resource_exists(by_scene):
		return by_scene
	var mapped := str(SCENE_ART_FALLBACK.get(scene_name, ""))
	if mapped != "":
		var fallback := "res://art/scenes/%s.webp" % mapped
		if _resource_exists(fallback):
			return fallback
	return "res://art/hero.webp"


func _resource_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


func eligible_ids() -> Array[String]:
	var ids: Array[String] = []
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		if _eligible(ev):
			ids.append(str(ev.get("id", "")))
	return ids


func _pick(avoid_id: String) -> Dictionary:
	if day >= chapter_days:
		var finale := _finale_event()
		if not finale.is_empty():
			var shown := _materialize(finale)
			_note_shown_type(shown)
			return shown
	var owed := _owed_events()
	var pool: Array[Dictionary] = []
	var priority: Array[Dictionary] = []
	if not owed.is_empty():
		pool = owed
	else:
		for ev in events:
			if typeof(ev) != TYPE_DICTIONARY:
				continue
			if not _eligible(ev):
				continue
			if _weight_of(ev) <= 0:
				continue
			pool.append(ev)
			if bool(ev.get("priority", false)):
				priority.append(ev)
	if pool.is_empty():
		var quiet := _fallback()
		_note_shown_type(quiet)
		return quiet
	if owed.is_empty():
		if not priority.is_empty():
			pool = priority
		if avoid_id != "" and pool.size() > 1:
			var trimmed: Array[Dictionary] = []
			for ev in pool:
				if str(ev.get("id", "")) == avoid_id:
					continue
				trimmed.append(ev)
			if not trimmed.is_empty():
				pool = trimmed
		var last := ""
		if not recent_types.is_empty():
			last = str(recent_types[recent_types.size() - 1])
		if last != "":
			var varied: Array[Dictionary] = []
			for ev in pool:
				if _event_type(ev) != last or _type_is_due(ev):
					varied.append(ev)
			if not varied.is_empty():
				pool = varied
	var total := 0
	var weights: Array[int] = []
	for ev in pool:
		var weight := _type_weight(ev)
		weights.append(weight)
		total += weight
	if total <= 0:
		var quiet := _fallback()
		_note_shown_type(quiet)
		return quiet
	var roll := rng.randi_range(1, total)
	var acc := 0
	var chosen: Dictionary = pool[0]
	for i in pool.size():
		acc += weights[i]
		if roll <= acc:
			chosen = pool[i]
			break
	_note_shown_type(chosen)
	return _materialize(chosen)


func _event_type(ev: Dictionary) -> String:
	var named := str(ev.get("type", "")).strip_edges()
	return named if named != "" else "noise"


func _type_is_due(ev: Dictionary) -> bool:
	if bool(ev.get("priority", false)) or _event_type(ev) == "key":
		return true
	var cond: Dictionary = ev.get("when", {})
	if cond.has("min_day") and int(cond.get("min_day", -1)) == int(cond.get("max_day", -2)):
		return true
	var flags_all: Array = cond.get("flags_all", [])
	if not flags_all.is_empty():
		return true
	var seen_all: Array = cond.get("seen_all", [])
	return not seen_all.is_empty()


func _type_weight(ev: Dictionary) -> int:
	var weight := maxi(1, _weight_of(ev))
	if _type_is_due(ev):
		return weight
	var kind := _event_type(ev)
	var ago := 0
	for i in range(recent_types.size() - 1, -1, -1):
		ago += 1
		if str(recent_types[i]) != kind:
			continue
		if ago <= 3:
			return maxi(1, int(weight / (ago + 1)))
		return weight
	return weight


func _note_shown_type(ev: Dictionary) -> void:
	var kind := _event_type(ev)
	if kind == "":
		return
	recent_types.append(kind)
	if recent_types.size() > 6:
		recent_types.remove_at(0)


func _owed_events() -> Array[Dictionary]:
	var owed: Array[Dictionary] = []
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		if not bool(ev.get("guarantee", false)):
			continue
		var flag := str(ev.get("guarantees", ""))
		if flag != "" and flags.get(flag, false):
			continue
		var cond: Dictionary = ev.get("when", {})
		var deadline := int(cond.get("max_day", -1))
		if deadline < 0 or day < deadline:
			continue
		# Счётчик once не отменяет веху: карточка должна выйти, пока флаг сюжета не стоит.
		if _eligible(ev, true) and _weight_of(ev) > 0:
			owed.append(ev)
	return owed


func _eligible(ev: Dictionary, ignore_once: bool = false) -> bool:
	var event_id := str(ev.get("id", ""))
	var times := int(seen.get(event_id, 0))
	var cap := 1 if bool(ev.get("once", true)) else int(ev.get("max_times", 3))
	if not ignore_once and times >= cap:
		return false
	if _chapter_of(ev) != chapter:
		return false
	var cond: Dictionary = ev.get("when", {})
	if cond.has("chapter") and int(cond.get("chapter", chapter)) != chapter:
		return false
	if day < int(cond.get("min_day", 1)):
		return false
	if day > int(cond.get("max_day", 999)):
		return false
	for flag in cond.get("flags_all", []):
		if not flags.get(str(flag), false):
			return false
	for flag in cond.get("flags_none", []):
		if flags.get(str(flag), false):
			return false
	var any: Array = cond.get("flags_any", [])
	if not any.is_empty():
		var ok := false
		for flag in any:
			if flags.get(str(flag), false):
				ok = true
				break
		if not ok:
			return false
	var clauses: Array = cond.get("flags_or", [])
	if not clauses.is_empty() and not _flags_or(clauses):
		return false
	for prior_id in cond.get("seen_all", []):
		if int(seen.get(str(prior_id), 0)) <= 0:
			return false
	var stat_rules: Dictionary = cond.get("stats", {})
	for key in stat_rules.keys():
		var rule: Dictionary = stat_rules[key]
		var value := int(stats.get(str(key), 0))
		if rule.has("min") and value < int(rule["min"]):
			return false
		if rule.has("max") and value > int(rule["max"]):
			return false
	return true


func _materialize(ev: Dictionary) -> Dictionary:
	var copy := ev.duplicate(true)
	var variants: Array = copy.get("variants", [])
	if variants.is_empty():
		return copy
	var times := int(seen.get(str(copy.get("id", "")), 0)) + 1
	var chosen: Dictionary = {}
	var previous: Dictionary = {}
	for item in variants:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if int(item.get("repeat", 1)) > times:
			continue
		var req: Array = item.get("requires_flags", [])
		var ok := true
		for flag in req:
			if not flags.get(str(flag), false):
				ok = false
				break
		for flag in item.get("requires_none", []):
			if flags.get(str(flag), false):
				ok = false
				break
		if ok:
			previous = item
			chosen = item
		elif str(item.get("fallback_setup", "")) != "":
			var faded: Dictionary = item.duplicate(true)
			faded["setup"] = item.get("fallback_setup", "")
			chosen = faded
		elif not previous.is_empty():
			chosen = previous
	if chosen.is_empty():
		return copy
	if chosen.has("setup"):
		copy["setup"] = chosen["setup"]
	for side in ["a", "b"]:
		var over: Variant = chosen.get(side, {})
		if typeof(over) != TYPE_DICTIONARY or (over as Dictionary).is_empty():
			continue
		var base: Dictionary = {}
		if typeof(copy.get(side, {})) == TYPE_DICTIONARY:
			base = (copy[side] as Dictionary).duplicate(true)
		for key in (over as Dictionary).keys():
			base[key] = over[key]
		copy[side] = base
	return copy


func _resolve_branch(raw: Dictionary) -> Dictionary:
	var needs: Dictionary = raw.get("needs", {})
	for key in needs.keys():
		if int(stats.get(str(key), 0)) < int(needs[key]):
			if raw.has("blocked") and typeof(raw["blocked"]) == TYPE_DICTIONARY:
				return raw["blocked"]
			return raw
	var roll_list: Variant = raw.get("roll", [])
	if typeof(roll_list) == TYPE_ARRAY and not (roll_list as Array).is_empty():
		var entries: Array = roll_list
		var total := 0
		for entry in entries:
			if typeof(entry) == TYPE_DICTIONARY:
				total += maxi(1, int(entry.get("w", 1)))
		if total > 0:
			var roll := rng.randi_range(1, total)
			var acc := 0
			for entry in entries:
				if typeof(entry) != TYPE_DICTIONARY:
					continue
				acc += maxi(1, int(entry.get("w", 1)))
				if roll <= acc:
					return _roll_with_parent(entry, raw)
	return raw


func _roll_with_parent(entry: Dictionary, raw: Dictionary) -> Dictionary:
	var picked := entry.duplicate(true)
	if not picked.has("battle") and typeof(raw.get("battle", null)) == TYPE_DICTIONARY:
		picked["battle"] = raw["battle"]
		if raw.has("lead") and not picked.has("lead"):
			picked["lead"] = raw["lead"]
	if not picked.has("effects_if") and raw.has("effects_if"):
		picked["effects_if"] = raw["effects_if"]
	return picked


func _flags_or(clauses: Array) -> bool:
	for clause in clauses:
		if typeof(clause) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = clause
		var ok := true
		for flag in row.get("flags_all", []):
			if not flags.get(str(flag), false):
				ok = false
				break
		if not ok:
			continue
		for flag in row.get("flags_none", []):
			if flags.get(str(flag), false):
				ok = false
				break
		if ok:
			return true
	return false


func _conditional_effects(branch: Dictionary) -> Dictionary:
	var extra := {}
	var rules: Variant = branch.get("effects_if", [])
	if typeof(rules) != TYPE_ARRAY:
		return extra
	for rule in rules:
		if typeof(rule) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = rule
		if not _flags_or([row]):
			continue
		var fx: Variant = row.get("effects", {})
		if typeof(fx) != TYPE_DICTIONARY:
			continue
		for key in (fx as Dictionary).keys():
			extra[str(key)] = int(extra.get(str(key), 0)) + int((fx as Dictionary)[key])
	return extra


func _apply_effects(effects: Variant) -> Dictionary:
	var deltas := {}
	if typeof(effects) != TYPE_DICTIONARY:
		return deltas
	for key in effects.keys():
		var stat_id := str(key)
		if STATUS_KEYS.has(stat_id):
			add_effect(stat_id, maxi(1, int(effects[key])))
			continue
		if not stats.has(stat_id):
			continue
		var before := int(stats[stat_id])
		var amount := int(effects[key])
		if stat_id == "health" and absi(amount) <= 5:
			amount *= 8
		var cap := stat_max(stat_id)
		var after := clampi(before + amount, 0, cap)
		if stat_id == "sanity" and amount > 0 and before >= cap:
			clamp_notes.append(L("sanity_full"))
		if stat_id == "sanity" and after < before:
			span_sanity_drop = true
		if stat_id == "food" and after > before:
			span_food_gain = true
		stats[stat_id] = after
		deltas[stat_id] = after - before
	return deltas


func _apply_upkeep(deltas: Dictionary, gained: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	span_turns += 1
	if span_turns < 3:
		return notes
	span_turns = 0
	notes.append(L("evening"))
	if not span_sanity_drop:
		var before_s := int(stats.get("sanity", 0))
		var cap := stat_max("sanity")
		if before_s >= cap:
			notes.append(L("sanity_full"))
		else:
			stats["sanity"] = mini(cap, before_s + 1)
			deltas["sanity"] = int(deltas.get("sanity", 0)) + (int(stats["sanity"]) - before_s)
	span_sanity_drop = false
	var upkeep: Dictionary = meta.get("upkeep", {})
	var skip: Array = meta.get("upkeep_skip_if_gained", [])
	var skip_food := span_food_gain
	span_food_gain = false
	for key in upkeep.keys():
		var stat_id := str(key)
		if not stats.has(stat_id):
			continue
		if skip.has(stat_id) and (skip_food or int(gained.get(stat_id, 0)) > 0):
			continue
		var before := int(stats[stat_id])
		var want := before + int(upkeep[key])
		if want < 0:
			stats[stat_id] = 0
			var starve: Dictionary = meta.get("starve", {})
			if str(starve.get("when", "")) == stat_id:
				var damage: Dictionary = starve.get("damage", {})
				for dkey in damage.keys():
					var did := str(dkey)
					if not stats.has(did):
						continue
					var dbefore := int(stats[did])
					var damount := int(damage[dkey])
					if did == "health" and absi(damount) <= 5:
						damount *= 8
					var dafter := clampi(dbefore + damount, 0, stat_max(did))
					stats[did] = dafter
					deltas[did] = int(deltas.get(did, 0)) + (dafter - dbefore)
				notes.append(str(starve.get("line", L("hunger"))))
		else:
			stats[stat_id] = mini(want, stat_max(stat_id))
		deltas[stat_id] = int(deltas.get(stat_id, 0)) + (int(stats[stat_id]) - before)
	return notes


func _apply_flags(branch: Dictionary) -> void:
	for flag in branch.get("set_flags", []):
		_set_flag(str(flag))
	for flag in branch.get("clear_flags", []):
		var name := str(flag)
		flags.erase(name)
		flag_order.erase(name)


func _set_flag(flag: String) -> void:
	if flag == "":
		return
	flags[flag] = true
	flag_order.erase(flag)
	flag_order.append(flag)


func _fill(text: String) -> String:
	var filled := text.replace("{day}", str(day))
	filled = filled.replace("{chapter}", str(chapter))
	for id in STAT_ORDER:
		filled = filled.replace("{%s}" % id, str(int(stats.get(id, 0))))
	return _cut_ifs(filled).strip_edges()


func _cut_ifs(text: String) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var neg := text.substr(i, 7) == "{ifnot:"
		var opener := text.substr(i, 4) == "{if:" or neg
		if not opener:
			out += text.substr(i, 1)
			i += 1
			continue
		var head := 7 if neg else 4
		var brace := text.find("}", i + head)
		var end := text.find("{/if}", i + head)
		if brace < 0 or end < 0 or brace > end:
			out += text.substr(i, 1)
			i += 1
			continue
		var spec := text.substr(i + head, brace - (i + head))
		var depth := 1
		var j := brace + 1
		while j < text.length() and depth > 0:
			if text.substr(j, 4) == "{if:" or text.substr(j, 7) == "{ifnot:":
				depth += 1
				j += 1
				continue
			if text.substr(j, 5) == "{/if}":
				depth -= 1
				if depth == 0:
					break
				j += 5
				continue
			j += 1
		if depth != 0:
			out += text.substr(i, 1)
			i += 1
			continue
		var body := text.substr(brace + 1, j - (brace + 1))
		if _if_holds(spec, neg):
			out += _cut_ifs(body)
		i = j + 5
	while out.find("\n\n\n") >= 0:
		out = out.replace("\n\n\n", "\n\n")
	return out


func _if_holds(spec: String, neg: bool) -> bool:
	var ok := true
	var any := false
	for part in spec.split(","):
		var flag := part.strip_edges()
		if flag == "":
			continue
		any = true
		if not flags.get(flag, false):
			ok = false
	if not any:
		return false
	return not ok if neg else ok


func path_step() -> int:
	var step := 0
	if flags.get("p1_rules", false):
		step = 1
	if flags.get("p2_lock", false):
		step = 2
	if flags.get("p3_route", false):
		step = 3
	if flags.get("p4_ready", false):
		step = 4
	return step


func water_rank() -> int:
	if chapter != 1:
		return -1
	var rank := 0
	if day >= 8:
		rank = 1
	if day >= 18:
		rank = 2
	if day >= 26 or day >= chapter_days:
		rank = 3
	if flags.get("water_1", false):
		rank = maxi(rank, 1)
	if flags.get("water_2", false):
		rank = maxi(rank, 2)
	if flags.get("water_3", false):
		rank = maxi(rank, 3)
	return rank


func progress_line() -> String:
	if chapter != 1:
		return ""
	var water := ""
	match water_rank():
		0:
			water = "Water: basement" if lang == "en" else "Вода: подвал"
		1:
			water = "Water: floor 1" if lang == "en" else "Вода: 1-й этаж"
		2:
			water = "Water: floor 2" if lang == "en" else "Вода: 2-й этаж"
		_:
			water = "Water: your floor" if lang == "en" else "Вода: ваш этаж"
	var path := "Way up: %d/4" if lang == "en" else "Путь наверх: %d/4"
	return "%s · %s" % [path % path_step(), water]


func _chapter_count() -> int:
	var list: Array = meta.get("chapters", [])
	return maxi(1, list.size())


func _chapter_info(number: int) -> Dictionary:
	var list: Array = meta.get("chapters", [])
	for item in list:
		if typeof(item) == TYPE_DICTIONARY and int(item.get("id", 0)) == number:
			return item
	var index := number - 1
	if index >= 0 and index < list.size() and typeof(list[index]) == TYPE_DICTIONARY:
		return list[index]
	return {}


func _chapter_of(ev: Dictionary) -> int:
	if ev.has("chapter"):
		return int(ev.get("chapter", 1))
	var cond: Dictionary = ev.get("when", {})
	if cond.has("chapter"):
		return int(cond.get("chapter", 1))
	return 1


func _highlights_seen() -> int:
	var count := 0
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY or not bool(ev.get("highlight", false)):
			continue
		if _chapter_of(ev) != chapter:
			continue
		if int(seen.get(str(ev.get("id", "")), 0)) > 0:
			count += 1
	return count


func _weight_of(ev: Dictionary) -> int:
	var weight := maxi(0, int(ev.get("weight", 1)))
	if weight <= 0 or not bool(ev.get("highlight", false)):
		return weight
	var count := _highlights_seen()
	if count >= 3:
		return 0
	# Подряд две изюминки не ставим: буст включается только после паузы.
	if last_highlight:
		return weight
	if count == 0 and day >= 5:
		return weight * 6
	if count == 1 and day >= 12:
		return weight * 6
	if count == 2 and day >= 18:
		return weight * 3
	return weight


func _finale_event() -> Dictionary:
	var info := _chapter_info(chapter)
	var ids: Array = []
	var listed: Variant = info.get("finales", [])
	if typeof(listed) == TYPE_ARRAY and not (listed as Array).is_empty():
		ids = listed
	else:
		var one := str(info.get("finale", ""))
		if one != "":
			ids.append(one)
	for finale_id in ids:
		var key := str(finale_id)
		if by_id.has(key) and _eligible(by_id[key]):
			return by_id[key]
	if chapter == 1 and by_id.has("new_lower_floors"):
		return by_id["new_lower_floors"]
	return {}


func _opening_or_pick(number: int) -> Dictionary:
	var opening := str(_chapter_info(number).get("opening", ""))
	if opening == "" and number == 1:
		opening = str(meta.get("opening_event", ""))
	if opening != "" and by_id.has(opening) and _eligible(by_id[opening]):
		return by_id[opening]
	return _pick("")


func _mark_chapter_break() -> void:
	chapter_break = true
	var reward := roll_chapter_reward(chapter)
	if reward != "":
		unlock_gear(reward)
		offer_id = reward
		if reward == "rifle":
			first_rifle_given = true
			_save_meta()
	var info := _chapter_info(chapter)
	chapter_report = {
		"number": chapter,
		"name": str(info.get("name", chapter_title(chapter))),
		"line": str(info.get("clear_line", L("chapter_done"))),
		"next": str(info.get("next_label", L("next"))),
	}


func advance_chapter() -> void:
	if not chapter_break or chapter >= _chapter_count():
		chapter_break = false
		return
	chapter += 1
	day = 1
	chapter_break = false
	flags.erase("sanity_brink")
	flag_order.erase("sanity_brink")
	span_turns = 0
	span_food_gain = false
	span_sanity_drop = false
	last_highlight = false
	pending = _materialize(_opening_or_pick(chapter))
	_note_shown_type(pending)
	save_checkpoint()


func peek_checkpoint() -> Dictionary:
	if not FileAccess.file_exists(CHECKPOINT_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHECKPOINT_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func save_checkpoint() -> void:
	var text := JSON.stringify(checkpoint_payload())
	if text.is_empty():
		return
	_write_text(CHECKPOINT_PATH, text)


func checkpoint_payload() -> Dictionary:
	return {
		"chapter": chapter,
		"day": day,
		"seed": seed_value,
		"rng_state": rng.state,
		"stats": stats.duplicate(),
		"flags": flags.duplicate(),
		"flag_order": flag_order.duplicate(),
		"seen": seen.duplicate(),
		"pending": str(pending.get("id", "")),
		"span_turns": span_turns,
		"span_food_gain": span_food_gain,
		"span_sanity_drop": span_sanity_drop,
		"last_highlight": last_highlight,
		"recent_types": recent_types.duplicate(),
		"weapon": weapon,
		"artifacts": artifacts.duplicate(),
		"equipped": equipped.duplicate(),
		"held_weapon": held_weapon,
		"bonus_max_hp": bonus_max_hp,
		"deck": deck.duplicate(),
		"offered_cards": offered_cards.duplicate(),
		"items": items.duplicate(),
	}


func load_checkpoint() -> bool:
	var parsed := peek_checkpoint()
	if parsed.is_empty():
		return false
	load_data()
	seed_value = int(parsed.get("seed", 0))
	rng.seed = seed_value
	rng.state = int(parsed.get("rng_state", rng.state))
	chapter = maxi(1, int(parsed.get("chapter", 1)))
	day = maxi(1, int(parsed.get("day", 1)))
	days_to_win = int(meta.get("days_to_win", 90))
	chapter_days = int(meta.get("days_per_chapter", 30))
	chapter_break = false
	chapter_report = {}
	last_highlight = bool(parsed.get("last_highlight", false))
	recent_types.clear()
	for kind in parsed.get("recent_types", []):
		recent_types.append(str(kind))
	run_over = false
	won = false
	ending_title = ""
	ending_line = ""
	ending_peaceful = false
	last_reveal = {}
	stats.clear()
	var saved_stats: Dictionary = parsed.get("stats", {})
	var spec: Dictionary = meta.get("stats", {})
	for id in STAT_ORDER:
		stats[id] = int(saved_stats.get(id, spec.get(id, {}).get("start", 0)))
	flags.clear()
	flag_order.clear()
	var saved_flags: Dictionary = parsed.get("flags", {})
	for flag in parsed.get("flag_order", []):
		if bool(saved_flags.get(str(flag), false)):
			_set_flag(str(flag))
	for flag in saved_flags.keys():
		if bool(saved_flags[flag]):
			_set_flag(str(flag))
	seen.clear()
	var saved_seen: Dictionary = parsed.get("seen", {})
	for key in saved_seen.keys():
		seen[str(key)] = int(saved_seen[key])
	_load_meta()
	weapon = str(parsed.get("weapon", best_weapon))
	artifacts.clear()
	for item in parsed.get("artifacts", []):
		artifacts.append(str(item))
	equipped.clear()
	for item in parsed.get("equipped", []):
		equipped.append(str(item))
	held_weapon = str(parsed.get("held_weapon", ""))
	deck.clear()
	for id in parsed.get("deck", []):
		deck.append(str(id))
	if deck.is_empty():
		reset_deck()
	offered_cards.clear()
	var saved_offers: Dictionary = parsed.get("offered_cards", {})
	for key in saved_offers.keys():
		offered_cards[str(key)] = bool(saved_offers[key])
	items.clear()
	for id in parsed.get("items", []):
		items.append(str(id))
	start_picked = true
	start_offers.clear()
	_recompute_bonus()
	var pending_id := str(parsed.get("pending", ""))
	span_turns = int(parsed.get("span_turns", 0))
	span_food_gain = bool(parsed.get("span_food_gain", false))
	span_sanity_drop = bool(parsed.get("span_sanity_drop", false))
	if pending_id != "" and by_id.has(pending_id):
		pending = _materialize(by_id[pending_id])
	else:
		pending = _pick("")
	return true


func _fallback() -> Dictionary:
	return {
		"id": "_quiet_fallback",
		"once": false,
		"type": "quiet",
		"scene": "quiet",
		"setup": "Тишина давит на дверь изнутри. Даже крысы сегодня заняты чужой сменой.",
		"a": {
			"label": "Перевести дух",
			"text": "Пауза короткая и злая. Вы всё ещё здесь.",
			"effects": {"sanity": 2},
		},
		"b": {
			"label": "Скрести шкаф",
			"text": "Крошки, пыль и гордость. Две из трёх съедобны условно.",
			"effects": {"food": 1, "sanity": -1},
		},
	}


func battle_blurb() -> String:
	var spec: Dictionary = _battle_pack.get("spec", {})
	var ru := str(spec.get("blurb", ""))
	if lang != "en" or ru == "":
		return ru
	var pack: Dictionary = en_events.get(str(_battle_pack.get("event_id", "")), {})
	var line := str(pack.get(str(_battle_pack.get("choice", "a")) + "_blurb", ""))
	return line if line != "" else ru


func shown_lead(reveal: Dictionary) -> String:
	var ru := str(reveal.get("lead", ""))
	if lang != "en":
		return ru
	var pack: Dictionary = en_events.get(str(reveal.get("event_id", "")), {})
	var line := str(pack.get(str(reveal.get("choice", "a")) + "_lead", ""))
	return line if line != "" else ru


func begin_battle() -> void:
	battle_gate = false
	var spec: Dictionary = _battle_pack.get("spec", {})
	awaiting_battle = true
	if deck.is_empty():
		reset_deck()
	battle = preload("res://scripts/card_battle.gd").new()
	battle.start(self, spec)


func reset_deck() -> void:
	deck.clear()
	for id in preload("res://scripts/card_battle.gd").STARTER:
		deck.append(str(id))


func card_info(id: String) -> Dictionary:
	var catalog: Dictionary = preload("res://scripts/card_battle.gd").CATALOG
	var found: Variant = catalog.get(id, {})
	return found if typeof(found) == TYPE_DICTIONARY else {}


func add_card(id: String) -> void:
	if id == "" or card_info(id).is_empty():
		return
	if deck.size() >= 15:
		return
	deck.append(id)
	save_checkpoint()


func replace_card(old_id: String, new_id: String) -> void:
	var at := deck.find(old_id)
	if at < 0:
		add_card(new_id)
		return
	deck[at] = new_id
	save_checkpoint()


func can_offer_card(id: String) -> bool:
	if bool(offered_cards.get(id, false)):
		return false
	if id == "knife" and not has_item("knife"):
		return false
	if id == "trap" and not has_item("trap"):
		return false
	return true


func mark_card_offered(id: String) -> void:
	offered_cards[id] = true
	save_checkpoint()


func roll_reward_pair() -> Array[String]:
	var pool: Array[String] = []
	for id in preload("res://scripts/card_battle.gd").REWARD_POOL:
		if (id == "knife" or id == "trap") and deck.has(id):
			continue
		pool.append(id)
	pool.shuffle()
	var out: Array[String] = []
	for id in pool:
		if out.has(id):
			continue
		out.append(id)
		if out.size() >= 2:
			break
	if out.size() < 2:
		out.append("mop")
	if out.size() < 2:
		out.append("barricade")
	return out


func finish_battle_flee() -> Dictionary:
	awaiting_battle = false
	battle_gate = false
	var line := str(battle.log_line) if battle else "Вы сбежали."
	battle = null
	last_reveal = {
		"text": line,
		"deltas": {},
		"notes": [],
		"bad": true,
		"dead": false,
		"won": false,
		"battle": false,
		"event_id": str(_battle_pack.get("event_id", "")),
		"choice": "",
		"scene": str(_battle_pack.get("event", {}).get("scene", "quiet")),
		"image": illustration_path(_battle_pack.get("event", {})),
		"highlight": false,
		"chapter_break": false,
	}
	return last_reveal


func battle_reward_chips() -> PackedStringArray:
	var spec: Dictionary = _battle_pack.get("spec", {})
	var reward: Dictionary = spec.get("reward", {})
	var bits: PackedStringArray = []
	for key in reward.keys():
		bits.append("+%d %s" % [int(reward[key]), stat_label(str(key))])
	bits.append("+1 %s" % stat_label("sanity"))
	bits.append("%s 1" % L("guard"))
	if str(spec.get("enemy", "")) == "small_zombie":
		bits.append("%s 2" % L("fury"))
	return bits


func battle_reward_text() -> String:
	var spec: Dictionary = _battle_pack.get("spec", {})
	var reward: Dictionary = spec.get("reward", {})
	var bits: Array[String] = []
	for key in reward.keys():
		bits.append("+%d %s" % [int(reward[key]), stat_label(str(key))])
	if bits.is_empty():
		return L("victory_plain")
	return L("victory") + " " + ", ".join(bits)


func attack_tile() -> String:
	return weapon if weapon != "" else "baguette"


func grant_weapon(found: String) -> void:
	if WEAPON_ORDER.find(found) > WEAPON_ORDER.find(weapon):
		weapon = found
	if WEAPON_ORDER.find(found) > WEAPON_ORDER.find(best_weapon):
		best_weapon = found
		_save_meta()


func _maybe_artifact() -> void:
	return


func _recompute_bonus() -> void:
	bonus_max_hp = 5 if flat_medal else 0
	if equipped.has("patch") or artifacts.has("backpack_patch") or artifacts.has("patch"):
		bonus_max_hp += 8


func _load_meta() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(META_PATH) != OK:
		best_weapon = "baguette"
		flat_medal = false
		_pick_default_lang()
		return
	battle_hints = int(cfg.get_value("meta", "battle_hints", 0))
	best_weapon = str(cfg.get_value("meta", "best_weapon", "baguette"))
	if WEAPON_ORDER.find(best_weapon) < 0:
		best_weapon = "baguette"
	flat_medal = bool(cfg.get_value("meta", "flat_medal", false))
	unlocked.clear()
	for part in str(cfg.get_value("meta", "unlocked", "")).split(",", false):
		if part != "":
			unlocked.append(part)
	var saved_lang := str(cfg.get_value("meta", "lang", ""))
	if saved_lang == "ru" or saved_lang == "en":
		lang = saved_lang
	else:
		_pick_default_lang()
	tutorial_story = bool(cfg.get_value("meta", "tutorial_story", false))
	tutorial_match3 = bool(cfg.get_value("meta", "tutorial_match3", false))
	first_rifle_given = bool(cfg.get_value("meta", "first_rifle", false))
	reduce_motion = bool(cfg.get_value("meta", "reduce_motion", false))


func _save_meta() -> void:
	var cfg := ConfigFile.new()
	cfg.load(META_PATH)
	cfg.set_value("meta", "battle_hints", battle_hints)
	cfg.set_value("meta", "best_weapon", best_weapon)
	cfg.set_value("meta", "flat_medal", flat_medal)
	cfg.set_value("meta", "unlocked", ",".join(unlocked))
	cfg.set_value("meta", "lang", lang)
	cfg.set_value("meta", "tutorial_story", tutorial_story)
	cfg.set_value("meta", "tutorial_match3", tutorial_match3)
	cfg.set_value("meta", "first_rifle", first_rifle_given)
	cfg.set_value("meta", "reduce_motion", reduce_motion)
	cfg.save(META_PATH)


func _pick_default_lang() -> void:
	lang = "ru" if OS.get_locale().to_lower().begins_with("ru") else "en"


func _load_gear() -> void:
	gear_catalog.clear()
	var file := FileAccess.open("res://data/gear.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		gear_catalog = parsed.get("items", [])
	var en_file := FileAccess.open("res://data/events_en.json", FileAccess.READ)
	if en_file != null:
		var en_parsed: Variant = JSON.parse_string(en_file.get_as_text())
		if typeof(en_parsed) == TYPE_DICTIONARY:
			en_events = en_parsed


func _apply_lang_meta() -> void:
	if meta_source.is_empty():
		meta_source = meta.duplicate(true)
	meta = meta_source.duplicate(true)
	if lang != "en":
		return
	var pack: Dictionary = en_events.get("_meta", {})
	if pack.is_empty():
		return
	for key in ["title", "tagline", "night_hint", "win_title", "win_line"]:
		if str(pack.get(key, "")) != "":
			meta[key] = pack[key]
	if meta.has("starve") and typeof(meta["starve"]) == TYPE_DICTIONARY and str(pack.get("starve_line", "")) != "":
		(meta["starve"] as Dictionary)["line"] = pack["starve_line"]
	var labels: Dictionary = pack.get("stats", {})
	var stats_meta: Dictionary = meta.get("stats", {})
	for id in labels.keys():
		if stats_meta.has(id) and typeof(stats_meta[id]) == TYPE_DICTIONARY:
			(stats_meta[id] as Dictionary)["label"] = str(labels[id])
	var chapters_pack: Array = pack.get("chapters", [])
	var chapters_meta: Array = meta.get("chapters", [])
	for i in mini(chapters_pack.size(), chapters_meta.size()):
		if typeof(chapters_pack[i]) != TYPE_DICTIONARY or typeof(chapters_meta[i]) != TYPE_DICTIONARY:
			continue
		var src: Dictionary = chapters_pack[i]
		var row: Dictionary = chapters_meta[i]
		for key in ["name", "clear_line", "next_label"]:
			if str(src.get(key, "")) != "":
				row[key] = src[key]
	var epi: Dictionary = pack.get("epithets", {})
	var dest_epi: Dictionary = meta.get("epithets", {})
	for key in epi.keys():
		dest_epi[str(key)] = str(epi[key])


func gear_by_id(id: String) -> Dictionary:
	for item in gear_catalog:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == id:
			return item
	return {}


func gear_slot_line(id: String) -> String:
	var item := gear_by_id(id)
	var pack: Variant = item.get("slot", {})
	if typeof(pack) == TYPE_DICTIONARY:
		var value := str(pack.get(lang, pack.get("ru", "")))
		if value != "":
			return value
	return gear_text(id, "blurb")


func gear_text(id: String, field: String) -> String:
	var item := gear_by_id(id)
	var pack: Variant = item.get(field, {})
	if typeof(pack) == TYPE_DICTIONARY:
		var value := str(pack.get(lang, pack.get("ru", "")))
		return value
	return str(pack)


func unlock_gear(id: String) -> void:
	if id == "" or unlocked.has(id):
		return
	unlocked.append(id)
	_save_meta()


func has_gear(id: String) -> bool:
	return id != "" and (held_weapon == id or equipped.has(id) or artifacts.has(id))


func _is_weapon_gear(id: String) -> bool:
	return str(gear_by_id(id).get("kind", "")) == "weapon"


func strike_weapon() -> String:
	var kind := str(gear_by_id(held_weapon).get("weapon", ""))
	if kind != "" and WEAPON_ORDER.find(kind) >= 0:
		return kind
	return "baguette"


func roll_chapter_reward(which: int) -> String:
	if which == 1 and not first_rifle_given and not unlocked.has("rifle"):
		return "rifle"
	var pool: Array[String] = []
	for item in gear_catalog:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if int(item.get("chapter", 0)) != which:
			continue
		var id := str(item.get("id", ""))
		if id != "" and not unlocked.has(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[rng.randi_range(0, pool.size() - 1)]


## Кладёт находку в слот забега. Оружие — на кнопку удара, остальное — в три слота.
## Возвращает true, если вещь уже на герое, а не ждёт замены.
func grant_gear(id: String) -> bool:
	if id == "" or gear_by_id(id).is_empty():
		return false
	unlock_gear(id)
	if _is_weapon_gear(id):
		held_weapon = id
		_pack_artifacts()
		_sync_strike()
		return true
	if equipped.has(id):
		_pack_artifacts()
		return true
	if equipped.size() >= 3:
		if offer_id == "":
			offer_id = id
		return false
	equipped.append(id)
	_pack_artifacts()
	_sync_strike()
	if id == "patch":
		stats["health"] = mini(stat_max("health"), int(stats.get("health", 0)) + 8)
	return true


func _roll_start_offers() -> void:
	start_offers.clear()
	start_picked = false
	var early: Array[String] = []
	var rest: Array[String] = []
	for item in gear_catalog:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if str(item.get("kind", "")) == "weapon":
			continue
		var id := str(item.get("id", ""))
		if id == "":
			continue
		if int(item.get("chapter", 99)) <= 1:
			early.append(id)
		else:
			rest.append(id)
	var pool: Array[String] = []
	pool.append_array(early)
	if pool.size() < 3:
		pool.append_array(rest)
	var roll := RandomNumberGenerator.new()
	roll.seed = int(seed_value) ^ 0x5A17C0
	for i in range(pool.size() - 1, 0, -1):
		var j := roll.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	for i in mini(3, pool.size()):
		start_offers.append(pool[i])


func pick_start(index: int) -> void:
	if start_picked or index < 0 or index >= start_offers.size():
		return
	start_picked = true
	grant_gear(start_offers[index])
	start_offers.clear()
	save_checkpoint()


func slot_ids() -> Array[String]:
	var out: Array[String] = []
	for raw in equipped:
		var id := str(raw)
		if id == "" or _is_weapon_gear(id) or out.has(id):
			continue
		if gear_by_id(id).is_empty():
			continue
		out.append(id)
	for raw in artifacts:
		var id := str(raw)
		if id == "" or _is_weapon_gear(id) or out.has(id):
			continue
		if gear_by_id(id).is_empty():
			continue
		out.append(id)
		if out.size() >= 3:
			break
	if out.size() > 3:
		out.resize(3)
	return out


func take_offer(replace_index: int) -> void:
	var id := offer_id
	if id == "":
		return
	unlock_gear(id)
	if _is_weapon_gear(id):
		held_weapon = id
		offer_id = ""
		_pack_artifacts()
		_sync_strike()
		return
	if equipped.has(id):
		offer_id = ""
		return
	if equipped.size() < 3:
		equipped.append(id)
	elif replace_index >= 0 and replace_index < equipped.size():
		equipped[replace_index] = id
	else:
		return
	offer_id = ""
	_pack_artifacts()
	if id == "patch":
		stats["health"] = mini(stat_max("health"), int(stats.get("health", 0)) + 8)
	_sync_strike()


func _pack_artifacts() -> void:
	artifacts = equipped.duplicate()
	if held_weapon != "" and not artifacts.has(held_weapon):
		artifacts.append(held_weapon)


func leave_offer() -> void:
	if offer_id != "":
		unlock_gear(offer_id)
	offer_id = ""


func toggle_loadout(id: String) -> void:
	if not unlocked.has(id):
		return
	if _is_weapon_gear(id):
		held_weapon = "" if held_weapon == id else id
	elif equipped.has(id):
		equipped.erase(id)
	elif equipped.size() < 3:
		equipped.append(id)
	_pack_artifacts()
	_sync_strike()


func confirm_loadout() -> void:
	loadout_done = true
	_pack_artifacts()
	_sync_strike()
	if has_gear("patch"):
		stats["health"] = mini(stat_max("health"), int(stats.get("health", 0)))


func _sync_strike() -> void:
	weapon = strike_weapon()
	_recompute_bonus()


func add_effect(id: String, turns: int) -> void:
	run_effects[id] = maxi(int(run_effects.get(id, 0)), turns)


func _tick_run_effects() -> void:
	var gone: Array[String] = []
	for id in run_effects.keys():
		var left := int(run_effects[id]) - 1
		if id == "poison" and left >= 0:
			stats["health"] = maxi(0, int(stats.get("health", 0)) - 4)
		if left <= 0:
			gone.append(str(id))
		else:
			run_effects[id] = left
	for id in gone:
		run_effects.erase(id)


func L(key: String) -> String:
	var pack: Dictionary = UI_RU if lang != "en" else UI_EN
	return str(pack.get(key, UI_RU.get(key, key)))


const STATUS_KEYS: Array[String] = ["poison", "weak", "guard", "fury"]
const UI_RU := {
	"start": "Начать", "skip": "Пропустить", "next": "Дальше", "help": "?",
	"continue": "Продолжить", "edit": "Править события",
	"title_a": "ОТКРОЕШЬ", "title_b": "ДВЕРЬ?",
	"lang": "EN", "take": "Взять", "leave": "Оставить", "slots": "Слоты",
	"loadout": "Что берём с собой", "loadout_hint": "Оружие — отдельно, на кнопку удара. Три слота — всё остальное.",
	"weapon_row": "Оружие", "once_badge": "1 раз", "round_badge": "1 патрон", "low_energy": "мало",
	"go": "В путь", "empty": "пусто", "passive": "пассив", "ready": "готов",
	"start_pick": "Один артефакт на дорогу",
	"start_pick_hint": "Выберите один из трёх. Остальные останутся на крыльце.",
	"spent": "нет", "cd": "ход", "effects": "Эффекты", "swap": "Заменить",
	"offer_full": "Все три слота заняты. Замените один.",
	"poison": "яд", "weak": "слабость", "guard": "защита", "fury": "злость",
	"sound": "Звук", "quiet": "Тихо", "sounds": "Звуки", "music": "Музыка",
	"and_then": "И ВОТ", "highlight": "изюминка",
	"the_end": "Это конец", "result": "Итог", "chapter_done": "Глава пройдена",
	"again": "Ещё раз", "retry": "Главу заново", "fresh": "С начала", "same_seed": "То же зерно",
	"home": "На титр", "series_closed": "СЕРИЯ ЗАКРЫТА", "series_cut": "СЕРИЯ ОБОРВАЛАСЬ",
	"ending_kicker": "КОНЦОВКА",
	"seed_line": "зерно %d  ·  глава %d  ·  день %d  ·  всего %d",
	"missing": "нет", "not_now": "не сейчас",
	"victory": "Победа:", "victory_plain": "Победа: вы ещё дышите.",
	"baguette_strike": "Удар батоном", "strike_cost": "%d урона",
	"to_fight": "К бою", "end_run": "Конец забега",
	"brief_win": "ПОБЕДА", "brief_loss": "ПОРАЖЕНИЕ",
	"brief_dealt": "Нанесено", "brief_taken": "Получено", "brief_healed": "Вылечено",
	"brief_blocked": "Щит поглотил", "brief_turns": "Ходов", "brief_combo": "Лучшее комбо",
	"brief_reward": "НАГРАДА", "brief_down": "повержен", "brief_lost": "вас пережил",
	"next_hit": "%s · следующий удар +%d", "you": "вы", "shield": "щит %d",
	"baguette": "Засохший батон",
	"hint0": "Смахни три батона — это удар.",
	"hint1": "Бинт лечит. Крышка держит удар. Энергетик копится для удара батоном.",
	"hint2": "Мозги — приманка: следующий батон бьёт сильнее.",
	"tip_baguette": "Удар оружием. Чем длиннее ряд, тем больнее.",
	"tip_pan": "Удар сковородой. Иногда оглушает.",
	"tip_crowbar": "Удар ломом. Пробивает щит врага.",
	"tip_rifle": "Удар винтовкой. Тратит патрон.",
	"tip_bandage": "Лечит вас. Четыре и пять ещё снимают гадость с поля.",
	"tip_pot_lid": "Щит: следующий удар по вам гасится.",
	"tip_energy_drink": "Энергия для удара батоном. С винтовкой тот же запас уходит в выстрел.",
	"tip_brains": "Приманка: следующий удар батоном сильнее, плюс немного энергии.",
	"sanity_full": "Рассудок полон.", "evening": "Вечер. Шкаф напоминает о себе.",
	"hunger": "Голод.", "sit": "Вы садитесь на коврик и считаете вдохи. Дверь на месте.",
	"body_gave": "Тело сдалось", "body_line": "Здоровье кончилось раньше консервов.",
	"walked_out": "Ты вышел сам", "walked_line": "Рассудок открыл дверь изнутри.",
	"hunger_title": "Голод не стучит", "hunger_line": "Еда кончилась. Следом — ты.",
	"series_end": "Конец серии", "beaten": "Вас добили", "fight_bad": "Бой кончился плохо.",
	"breath": "Выдох. Руки ещё ваши.",
	"only_neighbors": "Только соседние клетки.", "stuck_cell": "Эту клетку не сдвинуть.",
	"blocked": "блок",
}
const UI_EN := {
	"start": "Start", "skip": "Skip", "next": "Next", "help": "?",
	"continue": "Continue", "edit": "Edit events",
	"title_a": "WILL YOU", "title_b": "OPEN IT?",
	"lang": "RU", "take": "Take", "leave": "Leave it", "slots": "Slots",
	"loadout": "What you carry", "loadout_hint": "The weapon sits on the strike button. Three slots are everything else.",
	"weapon_row": "Weapon", "once_badge": "once", "round_badge": "1 round", "low_energy": "low",
	"go": "Go", "empty": "empty", "passive": "passive", "ready": "ready",
	"start_pick": "One artifact for the road",
	"start_pick_hint": "Pick one of three. The other two stay on the step.",
	"spent": "spent", "cd": "turn", "effects": "Effects", "swap": "Replace",
	"offer_full": "All three slots are full. Replace one.",
	"poison": "poison", "weak": "weak", "guard": "guard", "fury": "fury",
	"sound": "Sound", "quiet": "Quiet", "sounds": "Sounds", "music": "Music",
	"and_then": "AND THEN", "highlight": "the good bit",
	"the_end": "This is the end", "result": "The tally", "chapter_done": "Chapter clear",
	"again": "Once more", "retry": "Retry chapter", "fresh": "From the start", "same_seed": "Same seed",
	"home": "Title", "series_closed": "SERIES CLOSED", "series_cut": "SERIES CUT SHORT",
	"ending_kicker": "ENDING",
	"seed_line": "seed %d  ·  chapter %d  ·  day %d  ·  total %d",
	"missing": "need", "not_now": "not now",
	"victory": "Victory:", "victory_plain": "Victory: you are still breathing.",
	"baguette_strike": "Baguette strike", "strike_cost": "%d damage",
	"to_fight": "To the fight", "end_run": "End the run",
	"brief_win": "VICTORY", "brief_loss": "DEFEAT",
	"brief_dealt": "Dealt", "brief_taken": "Taken", "brief_healed": "Healed",
	"brief_blocked": "Shield absorbed", "brief_turns": "Turns", "brief_combo": "Best combo",
	"brief_reward": "REWARD", "brief_down": "is down", "brief_lost": "outlasted you",
	"next_hit": "%s · next hit +%d", "you": "you", "shield": "shield %d",
	"baguette": "Dried baguette",
	"hint0": "Swipe three baguettes. That is a hit.",
	"hint1": "A bandage heals. A lid holds a hit. An energy drink is saved for the baguette strike.",
	"hint2": "Brains are bait: the next baguette hits harder.",
	"tip_baguette": "A weapon strike. A longer row hurts more.",
	"tip_pan": "A pan strike. Sometimes it stuns.",
	"tip_crowbar": "A crowbar strike. It punches through a shield.",
	"tip_rifle": "A rifle strike. It spends a round.",
	"tip_bandage": "Heals you. Fours and fives also clear the nasty cells.",
	"tip_pot_lid": "Shield: the next hit on you is soaked.",
	"tip_energy_drink": "Energy for the baguette strike. With the rifle, the same store becomes a shot.",
	"tip_brains": "Bait: the next baguette hits harder, plus a little energy.",
	"sanity_full": "Sanity is full.", "evening": "Evening. The cupboard reminds you.",
	"hunger": "Hunger.", "sit": "You sit on the mat and count breaths. The door is still there.",
	"body_gave": "The body gave up", "body_line": "Health ran out before the tins did.",
	"walked_out": "You walked out yourself", "walked_line": "Sanity opened the door from the inside.",
	"hunger_title": "Hunger does not knock", "hunger_line": "The food ended. Then you did.",
	"series_end": "End of the series", "beaten": "They finished you", "fight_bad": "The fight ended badly.",
	"breath": "A breath out. Your hands are still yours.",
	"only_neighbors": "Only neighbouring cells.", "stuck_cell": "That cell will not move.",
	"blocked": "block",
}


func _write_text(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK
