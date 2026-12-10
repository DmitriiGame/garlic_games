extends RefCounted
## Короткий бой: три заклинания до обмена, враг ходит сам после каскада.

const WEAPONS := {
	"baguette": {"name": "Засохший батон", "dmg": [6, 8, 11], "stun": 0.0, "pierce": false, "ammo": false},
	"pan": {"name": "Сковорода «тёщина»", "dmg": [8, 11, 14], "stun": 0.2, "pierce": false, "ammo": false},
	"crowbar": {"name": "Лом из подвала", "dmg": [10, 13, 16], "stun": 0.0, "pierce": true, "ammo": false},
	"rifle": {"name": "Винтовка с чердака", "dmg": [16, 22, 28], "stun": 0.0, "pierce": false, "ammo": true},
}
const ORDER: Array[String] = ["baguette", "pan", "crowbar", "rifle"]

var rng: RandomNumberGenerator
var game: Node
var board: RefCounted
var hp := 40
var shield := 0
var energy := 0
var heal_used := 0
var lure := 0
var fx: Array = []
var fx_combo := 0
var fx_on := false
var enemy: Dictionary = {}
var minion_hp := 0
var turn := "player"
var swapped := false
var over := false
var victory := false
var enemy_turns := 0
var hero_stun := 0
var enemy_stun := 0
var jammed: Dictionary = {}
var stole := false
var whistled := false
var first_hit := true
var log_line := ""
var weapon := "baguette"
var art_cd: Dictionary = {}
var art_spent: Dictionary = {}


func start(owner: Node, spec: Dictionary) -> void:
	game = owner
	rng = owner.rng
	board = preload("res://scripts/match3.gd").new()
	board.build(rng)
	weapon = owner.strike_weapon()
	owner.weapon = weapon
	hp = int(owner.stats.get("health", 40))
	shield = 4 if owner.artifacts.has("plastic_bag") else 0
	energy = 3 if owner.has_gear("coffee") or owner.artifacts.has("coffee_3in1") else 0
	if int(owner.run_effects.get("guard", 0)) > 0:
		shield += 6
		owner.run_effects.erase("guard")
	if owner.artifacts.has("sticking_plaster"):
		_heal(2, false)
	enemy = _make_enemy(spec)
	log_line = _t("%s смотрит на вас. %s" % [enemy["name"], enemy["intent"]], "%s is looking at you. %s" % [enemy["name"], enemy["intent"]])
	_ensure_board()
	fx_on = true


func hero_max() -> int:
	return game.stat_max("health")


func cast(spell_id: String) -> bool:
	if over or turn != "player" or swapped:
		return false
	if spell_id != "strike":
		return false
	if int(jammed.get("strike", 0)) > 0:
		log_line = _t("Удар заклинило.", "The strike jams.")
		return false
	var cost := _spell_cost("strike")
	if energy < cost:
		log_line = _t("Мало энергии.", "Not enough energy.")
		return false
	energy -= cost
	fx_combo = 0
	var dmg := _apply_strike(0, 0)
	_hurt_enemy(dmg)
	_push_fx("damage", dmg)
	log_line = _t("Удар: %d." % dmg, "Hit: %d." % dmg)
	if int(enemy["hp"]) <= 0:
		_win()
	return true


func player_swap(r1: int, c1: int, r2: int, c2: int) -> bool:
	if over or turn != "player" or swapped:
		return false
	if hero_stun > 0:
		hero_stun -= 1
		log_line = "Вы оглушены и пропускаете обмен."
		_enemy_phase()
		return true
	if not board.try_swap(r1, c1, r2, c2):
		log_line = "Так камни не встают."
		return false
	fx.clear()
	swapped = true
	stat_turns += 1
	if game.battle_hints < 3:
		game.battle_hints += 1
		game._save_meta()
	var runs: Array = board.resolve(rng)
	for run in runs:
		_award(run)
		if over:
			return true
	if int(enemy["hp"]) <= 0:
		_win()
		return true
	_enemy_phase()
	return true


func autoplay() -> bool:
	quiet_effects = true
	var guard := 0
	while not over and guard < 48:
		guard += 1
		if turn != "player":
			break
		if energy >= _spell_cost("strike"):
			cast("strike")
		if over:
			return victory
		var atk := int(enemy.get("atk", 4))
		var prefer := "baguette"
		if hp <= atk + 4:
			prefer = "bandage"
		elif energy < 2 and int(enemy["hp"]) > 20 and rng.randi() % 4 == 0:
			prefer = "brains"
		var swap: Array = board.best_swap(prefer)
		if swap.is_empty():
			swap = board.best_swap("baguette")
		if swap.is_empty():
			board.build(rng)
			swap = board.best_swap("baguette")
		if swap.is_empty():
			break
		player_swap(swap[0], swap[1], swap[2], swap[3])
	return victory


func _enemy_phase() -> void:
	hero_hit = {"hurt": 0, "absorbed": 0, "blocked": false, "acted": false}
	tick_gear()
	if over:
		return
	if int(enemy.get("hp", 0)) <= 0:
		_win()
		return
	board.clear_curses()
	turn = "enemy"
	enemy_turns += 1
	_tick_jam()
	if enemy_stun > 0:
		enemy_stun -= 1
		log_line = "%s пропускает ход." % enemy["name"]
		_begin_player_turn()
		return
	hero_hit["acted"] = true
	_trick_before()
	if over:
		return
	var hits := 2 if bool(enemy.get("double", false)) else 1
	var dmg := int(enemy["atk"])
	if int(enemy.get("club_every", 0)) > 0 and enemy_turns % int(enemy["club_every"]) == 0:
		dmg = int(enemy["club"])
		log_line = "%s: дубинка." % enemy["name"]
	else:
		log_line = "%s бьёт." % enemy["name"]
	for _i in hits:
		_hurt_hero(dmg)
		if over:
			return
	_begin_player_turn()


func _begin_player_turn() -> void:
	if over:
		return
	turn = "player"
	swapped = false
	if game.artifacts.has("sticking_plaster"):
		fx_combo = 0
		var plaster := _heal(2, true)
		_push_fx("heal", int(plaster.get("hp", 0)))
		_push_fx("shield", int(plaster.get("shield", 0)))
	enemy["intent"] = _intent_text()
	_ensure_board()


func _trick_before() -> void:
	var kind := str(enemy.get("trick", ""))
	if kind == "swarm" and enemy_turns == 3 and minion_hp <= 0 and not bool(enemy.get("spawned", false)):
		minion_hp = 8
		enemy["spawned"] = true
		log_line = "Из щели лезет ещё один таракан."
	elif kind == "steal" and not stole:
		var taken := str(board.steal(rng, ["baguette", "bandage"]))
		stole = true
		log_line = "Крыса утаскивает %s." % taken
	elif kind == "poop":
		board.curse_cells(rng, 2)
		log_line = "Голубь метит две клетки. Их не сдвинуть."
	elif kind == "jam" and enemy_turns % 3 == 0:
		jammed["strike"] = int(enemy.get("jam_turns", 1))
		log_line = _t("Пульт глушит удар.", "The remote jams the strike.")
	elif kind == "lunge" and enemy_turns % 3 == 0:
		enemy["double"] = true
	else:
		enemy["double"] = false
	if kind == "shield" and enemy_turns % 2 == 0:
		var gain := int(enemy.get("shield_gain", 8))
		enemy["shield"] = int(enemy.get("shield", 0)) + gain
		hero_hit["enemy_shield"] = gain
	if kind == "shield" and enemy_turns == 4 and not whistled:
		whistled = true
		if str(enemy.get("whistle", "cockroach")) == "rat":
			minion_hp = 12
			log_line = "Свисток. Из-за угла крыса."
		else:
			minion_hp = 8
			log_line = "Свисток. Таракан по разнарядке."


func _award(run: Dictionary) -> void:
	var type := str(run.get("type", ""))
	var n := int(run.get("n", 0))
	var combo := int(run.get("combo", 1))
	if combo > stat_combo:
		stat_combo = combo
	if type == "_shuffle" or n <= 0:
		log_line = "Поле перемешалось."
		return
	var tier := 0 if n <= 3 else (1 if n == 4 else 2)
	var bonus := combo - 1 if combo > 1 else 0
	fx_combo = combo
	match type:
		"baguette":
			var dmg := _apply_strike(tier, bonus)
			_hurt_enemy(dmg)
			_push_fx("damage", dmg)
			log_line = _t("Удар: %d." % dmg, "Hit: %d." % dmg)
		"brains":
			var mind := 4 if n >= 5 else (3 if n >= 4 else 2)
			var bait := 8 if n >= 5 else (6 if n >= 4 else 4)
			var mind_gain := mind + bonus
			var bait_gain := bait
			energy = mini(10, energy + mind_gain)
			lure += bait_gain
			if game.has_gear("antenna") or game.artifacts.has("radio_antenna"):
				energy = mini(10, energy + 1)
				lure += 2
				mind_gain += 1
				bait_gain += 2
			_push_fx("energy", mind_gain)
			_push_fx("lure", bait_gain)
			log_line = "Мозги: приманка +%d, энергия +%d." % [bait, mind]
		"bandage":
			var heal: int = int([0, 0, 0, 8, 12, 16][mini(5, n)]) + bonus
			if game.has_gear("tape") or game.artifacts.has("electrical_tape"):
				heal += 4
			var healed := _heal(heal, true)
			if n >= 4:
				board.clear_curses()
			_push_fx("heal", int(healed.get("hp", 0)))
			_push_fx("shield", int(healed.get("shield", 0)))
			if int(healed.get("hp", 0)) == 0 and int(healed.get("shield", 0)) == 0:
				_push_fx("heal", heal)
			log_line = "Бинт: +%d." % heal
		"energy_drink":
			var gain := 6 if n >= 5 else n
			var before_energy := energy
			energy = mini(10, energy + gain + bonus)
			var shown := energy - before_energy
			if shown <= 0:
				shown = gain + bonus
			_push_fx("energy", shown)
			log_line = "Энергетик +%d." % gain
		"pot_lid":
			var block := 12 if n >= 5 else (9 if n >= 4 else 6)
			shield += block + bonus
			_push_fx("shield", block + bonus)
			log_line = "Крышка: щит +%d." % block
	if int(enemy["hp"]) <= 0:
		_win()


func _apply_strike(tier: int, bonus: int) -> int:
	var dmg := _weapon_damage(tier) + lure + bonus
	if game.has_gear("pepper") or game.artifacts.has("raisa_pepper"):
		dmg += 3
	dmg += game.item_strike_bonus()
	if int(game.run_effects.get("fury", 0)) > 0:
		dmg += 3
	if int(game.run_effects.get("weak", 0)) > 0:
		dmg = maxi(1, dmg - 2)
	if first_hit and game.artifacts.has("zhek_notebook"):
		dmg = maxi(1, dmg / 2)
	first_hit = false
	lure = 0
	return dmg


func strike_preview() -> int:
	var spec: Dictionary = WEAPONS[weapon]
	var dmg := int(spec["dmg"][0])
	if bool(spec["ammo"]) and int(game.stats.get("ammo", 0)) <= 0:
		dmg = 8
	dmg += lure
	if game.has_gear("pepper") or game.artifacts.has("raisa_pepper"):
		dmg += 3
	dmg += game.item_strike_bonus()
	if int(game.run_effects.get("fury", 0)) > 0:
		dmg += 3
	if int(game.run_effects.get("weak", 0)) > 0:
		dmg = maxi(1, dmg - 2)
	if first_hit and game.artifacts.has("zhek_notebook"):
		dmg = maxi(1, dmg / 2)
	return dmg


func strike_button_name() -> String:
	match weapon:
		"rifle":
			return _t("Выстрел", "Shot")
		"pan":
			return _t("Удар сковородой", "Pan strike")
		"crowbar":
			return _t("Удар ломом", "Crowbar strike")
		_:
			return _t("Удар батоном", "Baguette strike")


func _weapon_damage(tier: int) -> int:
	var spec: Dictionary = WEAPONS[weapon]
	var using := weapon
	if bool(spec["ammo"]):
		if int(game.stats.get("ammo", 0)) <= 0:
			return int([8, 11, 14][tier])
		game.stats["ammo"] = int(game.stats["ammo"]) - 1
		_push_fx("ammo", -1)
	var row: Array = WEAPONS[using]["dmg"]
	var dmg := int(row[tier])
	if float(WEAPONS[using]["stun"]) > 0.0 and rng.randf() < float(WEAPONS[using]["stun"]):
		enemy_stun += 1
	if not bool(WEAPONS[using]["pierce"]):
		pass
	else:
		enemy["pierce_next"] = true
	return dmg


func _hurt_enemy(amount: int) -> void:
	if over:
		return
	stat_dealt += amount
	# Щит съедает урон до здоровья, но нулевое здоровье уже смерть:
	# ни остаток щита, ни миньон не оставляют тело в бою.
	if int(enemy.get("hp", 0)) <= 0:
		enemy["hp"] = 0
		_win()
		return
	var left := amount
	var pierce := bool(enemy.get("pierce_next", false))
	enemy["pierce_next"] = false
	if not pierce and int(enemy.get("shield", 0)) > 0:
		var absorbed := mini(int(enemy["shield"]), left)
		enemy["shield"] = int(enemy["shield"]) - absorbed
		left -= absorbed
	if left > 0:
		enemy["hp"] = int(enemy["hp"]) - left
		if int(enemy["hp"]) < 0:
			left = -int(enemy["hp"])
			enemy["hp"] = 0
		else:
			left = 0
	if int(enemy["hp"]) <= 0:
		enemy["hp"] = 0
		_win()
		return
	if left > 0 and minion_hp > 0:
		minion_hp = maxi(0, minion_hp - left)


func _ensure_board() -> void:
	if board.has_move():
		return
	board.build(rng)
	log_line = "Поле перемешалось."


var hero_hit: Dictionary = {}
var stat_dealt := 0
var stat_taken := 0
var stat_healed := 0
var stat_blocked := 0
var stat_turns := 0
var stat_combo := 0
var block_next := false
var pill_cut := 0
var quiet_effects := false


func use_gear(id: String) -> bool:
	if over or turn != "player":
		return false
	var item: Dictionary = game.gear_by_id(id)
	if item.is_empty() or str(item.get("kind", "")) != "active":
		return false
	if bool(art_spent.get(id, false)):
		return false
	if int(art_cd.get(id, 0)) > 0:
		return false
	var cost := int(item.get("cost", 0))
	if energy < cost:
		log_line = "Мало энергии." if game.lang != "en" else "Not enough energy."
		return false
	energy -= cost
	if bool(item.get("once", false)):
		art_spent[id] = true
	var cool := int(item.get("cooldown", 0))
	if cool > 0:
		art_cd[id] = cool
	match id:
		"chain":
			block_next = true
			log_line = "Цепочка держит следующий удар." if game.lang != "en" else "The chain holds the next hit."
		"flashlight":
			_scramble(6)
			for _i in 2:
				board.grid[rng.randi_range(0, 4)][rng.randi_range(0, 5)] = "baguette"
			log_line = "Фонарик. Поле честнее." if game.lang != "en" else "Flashlight. The board is more honest."
		"whistle":
			enemy_stun += 1
			log_line = "Свисток. Враг пропускает ход." if game.lang != "en" else "Whistle. The enemy skips a turn."
		"pills":
			pill_cut = 2
			game.stats["sanity"] = mini(game.stat_max("sanity"), int(game.stats.get("sanity", 0)) + 1)
			log_line = "Таблетки. На минуту вы человек." if game.lang != "en" else "Pills. For a minute you are a person."
		_:
			log_line = _t("Сработало.", "It works.")
	return true


func tick_gear() -> void:
	for key in art_cd.keys():
		art_cd[key] = maxi(0, int(art_cd[key]) - 1)


func _hurt_hero(amount: int) -> void:
	var left := amount
	if block_next:
		block_next = false
		hero_hit["blocked"] = true
		log_line = "Цепочка съела удар." if game.lang != "en" else "The chain ate the hit."
		return
	if pill_cut > 0:
		left = maxi(0, left - pill_cut)
	var shield_before := shield
	var hp_before := hp
	if shield > 0:
		var absorbed := mini(shield, left)
		shield -= absorbed
		left -= absorbed
	hp = maxi(0, hp - left)
	var soaked := shield_before - shield
	var lost := hp_before - hp
	hero_hit["absorbed"] = int(hero_hit.get("absorbed", 0)) + soaked
	hero_hit["hurt"] = int(hero_hit.get("hurt", 0)) + lost
	stat_blocked += soaked
	stat_taken += lost
	if left > 0 and not quiet_effects:
		var species := str(enemy.get("id", ""))
		if species == "cockroach":
			game.add_effect("poison", 2)
		elif species == "pigeon":
			game.add_effect("weak", 2)
	game.stats["health"] = hp
	if hp <= 0:
		over = true
		victory = false
		log_line = "Вас добили."


func _heal(amount: int, capped: bool) -> Dictionary:
	var grant := amount
	var shield_gain := 0
	if capped:
		var room := maxi(0, 24 - heal_used)
		var healed := mini(room, grant)
		heal_used += healed
		shield_gain = grant - healed
		shield += shield_gain
		grant = healed
	var before_hp := hp
	hp = mini(hero_max(), hp + grant)
	var hp_gain := hp - before_hp
	stat_healed += hp_gain
	game.stats["health"] = hp
	return {"hp": hp_gain, "shield": shield_gain}


func _push_fx(kind: String, amount: int) -> void:
	if not fx_on or quiet_effects or amount == 0:
		return
	fx.append({"kind": kind, "n": amount, "combo": fx_combo})


func _spell_cost(spell_id: String) -> int:
	var costs := {"strike": 2}
	var cost := int(costs.get(spell_id, 99))
	if game.artifacts.has("postman_whistle"):
		cost = maxi(1, cost - 1)
	return cost


func _scramble(count: int) -> void:
	for _i in count:
		var r := rng.randi_range(0, 4)
		var c := rng.randi_range(0, 5)
		board.grid[r][c] = board._random_type(rng)


func _tick_jam() -> void:
	for key in jammed.keys():
		jammed[key] = int(jammed[key]) - 1
		if int(jammed[key]) <= 0:
			jammed.erase(key)


func _win() -> void:
	if over:
		return
	over = true
	victory = true
	hero_hit = {"hurt": 0, "absorbed": 0, "blocked": false, "acted": false}
	game.stats["health"] = hp
	log_line = "Враг падает."
	if str(enemy.get("id", "")) == "uber_cop" and not game.flat_medal:
		game.flat_medal = true
		game.bonus_max_hp += 5
		game._save_meta()


func _t(ru: String, en: String) -> String:
	if game != null and str(game.lang) == "en":
		return en
	return ru


func weapon_title() -> String:
	if weapon == "baguette":
		return _t("Засохший батон", "Dried baguette")
	if game != null:
		var named := str(game.gear_text(weapon, "name"))
		if named != "":
			return named
	return _t(str(WEAPONS.get(weapon, {}).get("name", "Оружие")), "Weapon")


func _intent_text() -> String:
	if enemy_stun > 0:
		return _t("пропустит ход", "skips a turn")
	if str(enemy.get("trick", "")) == "shield" and (enemy_turns + 1) % 2 == 0:
		return _t("поднимет щит", "raises a shield")
	if int(enemy.get("club_every", 0)) > 0 and (enemy_turns + 1) % int(enemy["club_every"]) == 0:
		return _t("дубинка %d" % int(enemy["club"]), "club %d" % int(enemy["club"]))
	return _t("удар %d" % int(enemy["atk"]), "hit %d" % int(enemy["atk"]))


func _make_enemy(spec: Dictionary) -> Dictionary:
	var species := str(spec.get("enemy", "rat"))
	var subtype := str(spec.get("subtype", ""))
	if subtype == "":
		subtype = ["a", "b", "v"][rng.randi_range(0, 2)]
	var table := _catalog()
	var base: Dictionary = table[species][subtype]
	var foe := base.duplicate()
	foe["id"] = species
	foe["subtype"] = subtype
	foe["hp"] = int(foe["max_hp"])
	foe["shield"] = 0
	if str(spec.get("name", "")) != "":
		foe["name"] = str(spec["name"])
	if str(spec.get("name_en", "")) != "":
		foe["en"] = str(spec["name_en"])
	if str(spec.get("portrait", "")) != "":
		foe["portrait"] = str(spec["portrait"])
	if game != null and str(game.lang) == "en" and str(foe.get("en", "")) != "":
		foe["name"] = str(foe["en"])
	enemy = foe
	enemy["intent"] = _intent_text()
	return enemy


func _catalog() -> Dictionary:
	return {
		"cockroach": {
			"a": {"name": "Таракан на дыбах", "en": "Cockroach reared up", "max_hp": 24, "atk": 4, "trick": "swarm"},
			"b": {"name": "Таракан в прыжке", "en": "Cockroach mid-jump", "max_hp": 18, "atk": 5, "trick": "swarm"},
			"v": {"name": "Таракан под тапком", "en": "Cockroach under a slipper", "max_hp": 12, "atk": 3, "trick": "swarm"},
		},
		"rat": {
			"a": {"name": "Тощая крыса", "en": "Thin rat", "max_hp": 20, "atk": 6, "trick": "steal"},
			"b": {"name": "Сытая крыса", "en": "Fed rat", "max_hp": 29, "atk": 4, "trick": "steal"},
			"v": {"name": "Крыса с банкой", "en": "Rat with a tin", "max_hp": 22, "atk": 5, "trick": "steal"},
		},
		"pigeon": {
			"a": {"name": "Голубь", "en": "Pigeon", "max_hp": 16, "atk": 3, "trick": "poop"},
			"b": {"name": "Голубь", "en": "Pigeon", "max_hp": 18, "atk": 3, "trick": "poop"},
			"v": {"name": "Голубь", "en": "Pigeon", "max_hp": 14, "atk": 4, "trick": "poop"},
		},
		"small_zombie": {
			"a": {"name": "Зомби в худи", "en": "Zombie in a hoodie", "max_hp": 40, "atk": 4, "trick": "jam", "jam_turns": 1},
			"b": {"name": "Зомби в халате", "en": "Zombie in a robe", "max_hp": 52, "atk": 4, "trick": "jam", "jam_turns": 1},
			"v": {"name": "Зомби с пультом", "en": "Zombie with a remote", "max_hp": 36, "atk": 5, "trick": "jam", "jam_turns": 2},
		},
		"zombie_dog": {
			"a": {"name": "Жалкий зомби-пёс", "en": "Wretched zombie dog", "max_hp": 36, "atk": 4, "trick": "lunge"},
			"b": {"name": "Злой зомби-пёс", "en": "Angry zombie dog", "max_hp": 44, "atk": 5, "trick": "lunge"},
			"v": {"name": "Пёс с банкой на хвосте", "en": "Dog with a tin on its tail", "max_hp": 48, "atk": 5, "trick": "lunge"},
		},
		"uber_cop": {
			"a": {"name": "Участковый, щиток поднят", "en": "Constable, shield up", "max_hp": 62, "atk": 6, "trick": "shield", "shield_gain": 4, "club": 11, "club_every": 3, "whistle": "cockroach"},
			"b": {"name": "Участковый, щиток опущен", "en": "Constable, shield down", "max_hp": 78, "atk": 7, "trick": "shield", "shield_gain": 4, "club": 13, "club_every": 3, "whistle": "cockroach"},
			"v": {"name": "Толстый участковый", "en": "The fat constable", "max_hp": 70, "atk": 6, "trick": "shield", "shield_gain": 4, "club": 12, "club_every": 3, "whistle": "rat"},
		},
	}
