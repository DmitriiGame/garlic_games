extends RefCounted
## Карточный бой: 3 энергии, рука 5, намерение врага заранее.

const STARTER: Array[String] = [
	"mop", "mop", "mop",
	"barricade", "barricade",
	"shot", "sausage", "snack", "pray", "yell",
]
const CATALOG := {
	"mop": {"name": "Удар шваброй", "kind": "Атака", "cost": 1, "text": "5 урона.", "extra": ""},
	"barricade": {"name": "Забаррикадироваться", "kind": "Защита", "cost": 1, "text": "5 блока.", "extra": ""},
	"shot": {"name": "Выстрел", "kind": "Атака", "cost": 1, "text": "14 урона.", "extra": "−1 патрон", "ammo": 1},
	"sausage": {"name": "Кинуть колбасу", "kind": "Отвлечение", "cost": 0, "text": "Враг пропускает\nсвой ход.", "extra": "−1 еда", "food": 1},
	"snack": {"name": "Перекусить", "kind": "Еда", "cost": 1, "text": "+8 здоровья.", "extra": "−1 еда", "food": 1, "exhaust": true},
	"pray": {"name": "Молиться", "kind": "Рассудок", "cost": 1, "text": "+1 рассудок.\nУбрать одно проклятие\nиз руки.", "extra": ""},
	"yell": {"name": "Заорать", "kind": "Атака", "cost": 0, "text": "3 урона.\nВзять 1 карту.", "extra": "−1 рассудок", "sanity": 1},
	"knife": {"name": "Нож", "kind": "Атака", "cost": 1, "text": "8 урона.", "extra": ""},
	"trap": {"name": "Капкан", "kind": "Ловушка", "cost": 1, "text": "Отменить следующую\nатаку врага.\n6 урона.", "extra": ""},
	"curse": {"name": "Наваждение", "kind": "Проклятие", "cost": 0, "text": "Нельзя разыграть.\nЕсли в руке в конце хода —\nвраг получает 3 блока.", "extra": "", "curse": true},
}
const REWARD_POOL: Array[String] = ["mop", "barricade", "shot", "sausage", "snack", "pray", "yell", "knife", "trap"]

var rng: RandomNumberGenerator
var game: Node
var hp := 40
var block := 0
var energy := 3
var enemy: Dictionary = {}
var draw_pile: Array[String] = []
var discard: Array[String] = []
var hand: Array[String] = []
var exhaust: Array[String] = []
var turn := "player"
var over := false
var victory := false
var fled := false
var log_line := ""
var skip_enemy := false
var trap_armed := false
var cycle := 0
var enemy_block := 0


func start(owner: Node, spec: Dictionary) -> void:
	game = owner
	rng = owner.rng
	hp = int(owner.stats.get("health", 40))
	block = 0
	energy = 3
	over = false
	victory = false
	fled = false
	skip_enemy = false
	trap_armed = false
	cycle = 0
	enemy_block = 0
	draw_pile.clear()
	discard.clear()
	hand.clear()
	exhaust.clear()
	if owner.deck.is_empty():
		owner.reset_deck()
	for id in owner.deck:
		draw_pile.append(str(id))
	_shuffle(draw_pile)
	enemy = _make_enemy(spec)
	_add_curses()
	_begin_player_turn()
	log_line = "%s смотрит на вас." % str(enemy.get("name", "Враг"))


func hero_max() -> int:
	return game.stat_max("health")


func card_info(id: String) -> Dictionary:
	var found: Variant = CATALOG.get(id, {})
	return found if typeof(found) == TYPE_DICTIONARY else {}


func can_play(index: int) -> bool:
	if over or turn != "player" or index < 0 or index >= hand.size():
		return false
	var id := hand[index]
	var info := card_info(id)
	if info.is_empty() or bool(info.get("curse", false)):
		return false
	if energy < int(info.get("cost", 0)):
		return false
	if int(info.get("ammo", 0)) > 0 and int(game.stats.get("ammo", 0)) < int(info.get("ammo", 0)):
		return false
	if int(info.get("food", 0)) > 0 and int(game.stats.get("food", 0)) < int(info.get("food", 0)):
		return false
	if int(info.get("sanity", 0)) > 0 and int(game.stats.get("sanity", 0)) < int(info.get("sanity", 0)):
		return false
	return true


func play_card(index: int) -> bool:
	if not can_play(index):
		if index >= 0 and index < hand.size():
			var info := card_info(hand[index])
			if bool(info.get("curse", false)):
				log_line = "Наваждение нельзя разыграть."
			elif energy < int(info.get("cost", 0)):
				log_line = "Мало энергии."
			elif int(info.get("ammo", 0)) > 0 and int(game.stats.get("ammo", 0)) < 1:
				log_line = "Нет патронов."
			elif int(info.get("food", 0)) > 0 and int(game.stats.get("food", 0)) < 1:
				log_line = "Нет еды."
			elif int(info.get("sanity", 0)) > 0:
				log_line = "Мало рассудка."
		return false
	var id := hand[index]
	var info := card_info(id)
	energy -= int(info.get("cost", 0))
	if int(info.get("ammo", 0)) > 0:
		game.stats["ammo"] = int(game.stats.get("ammo", 0)) - int(info.get("ammo", 0))
	if int(info.get("food", 0)) > 0:
		game.stats["food"] = int(game.stats.get("food", 0)) - int(info.get("food", 0))
	if int(info.get("sanity", 0)) > 0:
		_shift_sanity(-int(info.get("sanity", 0)))
	hand.remove_at(index)
	match id:
		"mop":
			_hurt_enemy(5)
			log_line = "Удар шваброй: 5."
		"barricade":
			block += 5
			log_line = "Вы закрылись. Блок %d." % block
		"shot":
			_hurt_enemy(14)
			log_line = "Выстрел: 14."
		"sausage":
			skip_enemy = true
			log_line = "Враг отвлёкся на колбасу."
		"snack":
			_heal(8)
			exhaust.append(id)
			log_line = "Перекус: +8 здоровья."
		"pray":
			_shift_sanity(1)
			_cleanse_one()
			log_line = "Молитва."
		"yell":
			_hurt_enemy(3)
			_draw(1)
			log_line = "Крик: 3 урона."
		"knife":
			_hurt_enemy(8)
			log_line = "Нож: 8."
		"trap":
			trap_armed = true
			_hurt_enemy(6)
			log_line = "Капкан поставлен."
		_:
			log_line = str(info.get("name", id))
	if not bool(info.get("exhaust", false)):
		discard.append(id)
	if int(enemy.get("hp", 0)) <= 0:
		_win()
	_check_dead()
	return true


func end_turn() -> bool:
	if over or turn != "player":
		return false
	var curses_left := 0
	for id in hand:
		if id == "curse":
			curses_left += 1
		discard.append(id)
	hand.clear()
	if curses_left > 0:
		enemy_block += 3 * curses_left
		log_line = "Наваждение даёт врагу блок."
	_enemy_phase()
	return true


func flee() -> bool:
	if over or turn != "player":
		return false
	if int(game.stats.get("food", 0)) < 1 or int(game.stats.get("sanity", 0)) < 1:
		log_line = "Для побега нужны еда и рассудок."
		return false
	game.stats["food"] = int(game.stats.get("food", 0)) - 1
	_shift_sanity(-1)
	game.stats["health"] = hp
	over = true
	fled = true
	victory = false
	log_line = "Вы сбежали."
	return true


func intent_line() -> String:
	return str(enemy.get("intent", ""))


func autoplay() -> bool:
	var guard := 0
	while not over and guard < 40:
		guard += 1
		var played := false
		for i in hand.size():
			if can_play(i) and hand[i] != "snack":
				play_card(i)
				played = true
				break
		if over:
			return victory
		if not played:
			end_turn()
	return victory


func _begin_player_turn() -> void:
	if over:
		return
	turn = "player"
	block = 0
	energy = 3
	_draw(5)
	enemy["intent"] = _intent_text()


func _enemy_phase() -> void:
	if over:
		return
	turn = "enemy"
	var cancelled := skip_enemy or trap_armed
	skip_enemy = false
	trap_armed = false
	if cancelled:
		log_line = "%s пропускает ход." % str(enemy.get("name", "Враг"))
		cycle += 1
		_begin_player_turn()
		return
	_act_enemy()
	cycle += 1
	_check_dead()
	if not over:
		_begin_player_turn()


func _act_enemy() -> void:
	var kind := str(enemy.get("pattern", "plain"))
	if kind == "rat":
		match cycle % 4:
			0:
				_hurt_hero(6, true)
				log_line = "Крыса кусает: 6."
			1:
				_shift_sanity(-1)
				log_line = "Крыса визжит: −1 рассудок."
			2:
				var before := hp
				_hurt_hero(4, true)
				if hp < before:
					game.stats["food"] = maxi(0, int(game.stats.get("food", 0)) - 1)
					log_line = "Крыса кусает и крадёт еду."
				else:
					log_line = "Крыса кусает: 4."
			_:
				_hurt_hero(10, true)
				log_line = "Крыса прыгает: 10."
		return
	var dmg := int(enemy.get("atk", 4))
	if kind == "heavy" and cycle % 3 == 2:
		dmg = int(enemy.get("heavy", dmg + 4))
	_hurt_hero(dmg, true)
	log_line = "%s бьёт: %d." % [str(enemy.get("name", "Враг")), dmg]


func _intent_text() -> String:
	var name := str(enemy.get("name", "Враг"))
	if str(enemy.get("pattern", "")) == "rat":
		match cycle % 4:
			0:
				return "%s готовится укусить: 6" % name
			1:
				return "%s готовится завизжать: −1 рассудок" % name
			2:
				return "%s готовится украсть еду: 4" % name
			_:
				return "%s готовится прыгнуть: 10" % name
	var dmg := int(enemy.get("atk", 4))
	if str(enemy.get("pattern", "")) == "heavy" and cycle % 3 == 2:
		dmg = int(enemy.get("heavy", dmg + 4))
	return "%s готовится ударить: %d" % [name, dmg]


func _make_enemy(spec: Dictionary) -> Dictionary:
	var species := str(spec.get("enemy", "rat"))
	var foe := {
		"id": species,
		"name": str(spec.get("name", "")),
		"hp": 24,
		"max_hp": 24,
		"atk": 4,
		"pattern": "plain",
		"portrait": str(spec.get("portrait", "")),
	}
	match species:
		"rat":
			foe["hp"] = 32
			foe["max_hp"] = 32
			foe["atk"] = 6
			foe["pattern"] = "rat"
			if str(foe["name"]) == "":
				foe["name"] = "Крыса"
			if str(foe["portrait"]) == "":
				foe["portrait"] = "res://art/mobs/rat_dima.png"
		"cockroach":
			foe["hp"] = 18
			foe["max_hp"] = 18
			foe["atk"] = 4
			if str(foe["name"]) == "":
				foe["name"] = "Таракан"
		"pigeon":
			foe["hp"] = 16
			foe["max_hp"] = 16
			foe["atk"] = 3
			if str(foe["name"]) == "":
				foe["name"] = "Голубь"
		"small_zombie":
			foe["hp"] = 40
			foe["max_hp"] = 40
			foe["atk"] = 5
			foe["pattern"] = "heavy"
			foe["heavy"] = 9
			if str(foe["name"]) == "":
				foe["name"] = "Зомби"
		"zombie_dog":
			foe["hp"] = 36
			foe["max_hp"] = 36
			foe["atk"] = 5
			foe["pattern"] = "heavy"
			foe["heavy"] = 10
			if str(foe["name"]) == "":
				foe["name"] = "Зомби-пёс"
		"uber_cop":
			foe["hp"] = 62
			foe["max_hp"] = 62
			foe["atk"] = 6
			foe["pattern"] = "heavy"
			foe["heavy"] = 12
			if str(foe["name"]) == "":
				foe["name"] = "Участковый"
		_:
			if str(foe["name"]) == "":
				foe["name"] = "Враг"
	if str(foe["portrait"]) == "":
		var subtype := str(spec.get("subtype", "a"))
		foe["portrait"] = "res://art/mobs/%s_%s.png" % [species, subtype]
	foe["intent"] = ""
	return foe


func _add_curses() -> void:
	var sanity := int(game.stats.get("sanity", 8))
	var n := 0
	if sanity <= 2:
		n = 2
	elif sanity <= 3:
		n = 1
	for _i in n:
		discard.append("curse")


func _draw(count: int) -> void:
	for _i in count:
		if draw_pile.is_empty():
			if discard.is_empty():
				return
			draw_pile = discard.duplicate()
			discard.clear()
			_shuffle(draw_pile)
		if draw_pile.is_empty():
			return
		hand.append(draw_pile.pop_back())


func _shuffle(pile: Array[String]) -> void:
	for i in range(pile.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pile[i]
		pile[i] = pile[j]
		pile[j] = tmp


func _hurt_enemy(amount: int) -> void:
	var left := amount
	if enemy_block > 0:
		var soaked := mini(enemy_block, left)
		enemy_block -= soaked
		left -= soaked
	enemy["hp"] = maxi(0, int(enemy.get("hp", 0)) - left)


func _hurt_hero(amount: int, use_block: bool) -> void:
	var left := amount
	if use_block and block > 0:
		var soaked := mini(block, left)
		block -= soaked
		left -= soaked
	hp = maxi(0, hp - left)
	game.stats["health"] = hp


func _heal(amount: int) -> void:
	hp = mini(hero_max(), hp + amount)
	game.stats["health"] = hp


func _shift_sanity(delta: int) -> void:
	var now := int(game.stats.get("sanity", 0)) + delta
	game.stats["sanity"] = clampi(now, 0, game.stat_max("sanity"))


func _cleanse_one() -> void:
	var at := hand.find("curse")
	if at >= 0:
		hand.remove_at(at)
		exhaust.append("curse")


func _win() -> void:
	if over:
		return
	over = true
	victory = true
	game.stats["health"] = hp
	log_line = "Враг падает."
	if str(enemy.get("id", "")) == "uber_cop" and not game.flat_medal:
		game.flat_medal = true
		game.bonus_max_hp += 5
		game._save_meta()


func _check_dead() -> void:
	if over:
		return
	if hp <= 0 or int(game.stats.get("sanity", 0)) <= 0:
		over = true
		victory = false
		game.stats["health"] = hp
		log_line = "Вас добили." if hp <= 0 else "Рассудок кончился."
