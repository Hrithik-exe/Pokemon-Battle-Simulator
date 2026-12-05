class_name BattleRoster
extends RefCounted
## Selectable Pokemon. create() returns a fresh Battler every call, so HP/PP never carry over.

const DATA_PATH := "res://data/pokemon.json" # stats and moves for every species

static var _entries: Dictionary = {}


## Every selectable name, in Pokedex order.
static func names() -> Array:
	return _data().keys()


static func entry(mon_name: String) -> Dictionary:
	return _data()[mon_name]


static func _data() -> Dictionary:
	if _entries.is_empty():
		var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if list is Array:
			for e: Dictionary in list:
				_entries[e.name] = e
		else:
			push_error("Could not read " + DATA_PATH)
	return _entries


static func _from_data(mon_name: String) -> Battler:
	if not _data().has(mon_name):
		return null
	var e: Dictionary = _data()[mon_name]
	var types: Array[StringName] = []
	for t: String in e.types:
		types.append(StringName(t))
	var moves: Array[MoveData] = []
	for m: Array in e.moves: # [key, name, type, split, effect, power, priority]
		moves.append(_make_move(StringName(m[0]), m[1], StringName(m[2]), BattleContext.MoveSplit[m[3]],
				BattleContext.MoveEffect[m[4]], int(m[5]), int(m[6])))
	var st: Array = e.stats
	return _make_mon(mon_name, types, int(st[0]), int(st[1]), int(st[2]), int(st[3]), int(st[4]), int(st[5]), moves)


## The 12 original sandbox Pokemon keep their hand-made movesets; all others come from DATA_PATH.
static func create(mon_name: String) -> Battler:
	match mon_name:
		"Garchomp":
			return _make_mon("Garchomp", [&"dragon", &"ground"], 183, 150, 115, 100, 105, 122, [
				_make_move(&"earthquake", "Earthquake", &"ground", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 100),
				_make_move(&"dragon_claw", "Dragon Claw", &"dragon", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"stealth_rock", "Stealth Rock", &"rock", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.SPIKES, 0),
				_make_move(&"dragon_dance", "Dragon Dance", &"dragon", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.DRAGON_DANCE, 0),
			])
		"Rotom-Wash":
			return _make_mon("Rotom-Wash", [&"electric", &"water"], 157, 85, 127, 125, 127, 106, [
				_make_move(&"hydro_pump", "Hydro Pump", &"water", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 110),
				_make_move(&"thunderbolt", "Thunderbolt", &"electric", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"will_o_wisp", "Will-O-Wisp", &"fire", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.WILL_O_WISP, 0),
				_make_move(&"recover", "Recover", &"normal", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.RESTORE_HP, 0),
			])
		"Scizor":
			return _make_mon("Scizor", [&"bug", &"steel"], 177, 150, 120, 75, 100, 85, [
				_make_move(&"bullet_punch", "Bullet Punch", &"steel", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 40, 1),
				_make_move(&"x_scissor", "X-Scissor", &"bug", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"close_combat", "Close Combat", &"fighting", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 120),
				_make_move(&"roost", "Roost", &"flying", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.RESTORE_HP, 0),
			])
		"Gengar":
			return _make_mon("Gengar", [&"ghost", &"poison"], 135, 85, 80, 150, 95, 130, [
				_make_move(&"shadow_ball", "Shadow Ball", &"ghost", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"sludge_bomb", "Sludge Bomb", &"poison", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"thunderbolt", "Thunderbolt", &"electric", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"will_o_wisp", "Will-O-Wisp", &"fire", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.WILL_O_WISP, 0),
			])
		"Tyranitar":
			return _make_mon("Tyranitar", [&"rock", &"dark"], 207, 154, 130, 115, 120, 81, [
				_make_move(&"stone_edge", "Stone Edge", &"rock", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 100),
				_make_move(&"crunch", "Crunch", &"dark", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"earthquake", "Earthquake", &"ground", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 100),
				_make_move(&"dragon_dance", "Dragon Dance", &"dragon", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.DRAGON_DANCE, 0),
			])
		"Clefable":
			return _make_mon("Clefable", [&"fairy", &""], 202, 90, 93, 115, 110, 80, [
				_make_move(&"moonblast", "Moonblast", &"fairy", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 95),
				_make_move(&"flamethrower", "Flamethrower", &"fire", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"calm_mind", "Calm Mind", &"psychic", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.CALM_MIND, 0),
				_make_move(&"soft_boiled", "Soft-Boiled", &"normal", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.RESTORE_HP, 0),
			])
		"Ferrothorn":
			return _make_mon("Ferrothorn", [&"grass", &"steel"], 181, 114, 151, 74, 136, 40, [
				_make_move(&"power_whip", "Power Whip", &"grass", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 120),
				_make_move(&"gyro_ball", "Gyro Ball", &"steel", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"stealth_rock", "Stealth Rock", &"rock", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.SPIKES, 0),
				_make_move(&"thunder_wave", "Thunder Wave", &"electric", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.PARALYZE, 0),
			])
		"Starmie":
			return _make_mon("Starmie", [&"water", &"psychic"], 135, 95, 105, 120, 105, 135, [
				_make_move(&"ice_beam", "Ice Beam", &"ice", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"surf", "Surf", &"water", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"psychic", "Psychic", &"psychic", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"recover", "Recover", &"normal", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.RESTORE_HP, 0),
			])
		"Volcarona":
			return _make_mon("Volcarona", [&"bug", &"fire"], 160, 80, 85, 155, 125, 120, [
				_make_move(&"flamethrower", "Flamethrower", &"fire", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"bug_buzz", "Bug Buzz", &"bug", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"giga_drain", "Giga Drain", &"grass", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 75),
				_make_move(&"calm_mind", "Calm Mind", &"psychic", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.CALM_MIND, 0),
			])
		"Dragonite":
			return _make_mon("Dragonite", [&"dragon", &"flying"], 166, 154, 115, 120, 120, 100, [
				_make_move(&"dragon_claw", "Dragon Claw", &"dragon", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"earthquake", "Earthquake", &"ground", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 100),
				_make_move(&"extreme_speed", "Extreme Speed", &"normal", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 80, 2),
				_make_move(&"dragon_dance", "Dragon Dance", &"dragon", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.DRAGON_DANCE, 0),
			])
		"Lucario":
			return _make_mon("Lucario", [&"fighting", &"steel"], 145, 130, 90, 135, 90, 110, [
				_make_move(&"close_combat", "Close Combat", &"fighting", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 120),
				_make_move(&"bullet_punch", "Bullet Punch", &"steel", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 40, 1),
				_make_move(&"ice_punch", "Ice Punch", &"ice", BattleContext.MoveSplit.PHYSICAL, BattleContext.MoveEffect.HIT, 75),
				_make_move(&"dragon_dance", "Dragon Dance", &"dragon", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.DRAGON_DANCE, 0),
			])
		"Alakazam":
			return _make_mon("Alakazam", [&"psychic", &""], 130, 70, 65, 155, 105, 140, [
				_make_move(&"psychic", "Psychic", &"psychic", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"shadow_ball", "Shadow Ball", &"ghost", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 80),
				_make_move(&"energy_ball", "Energy Ball", &"grass", BattleContext.MoveSplit.SPECIAL, BattleContext.MoveEffect.HIT, 90),
				_make_move(&"recover", "Recover", &"normal", BattleContext.MoveSplit.STATUS, BattleContext.MoveEffect.RESTORE_HP, 0),
			])
	return _from_data(mon_name)


static func _make_mon(mon_name: String, types: Array[StringName], hp: int, atk: int, def: int, spa: int, spd: int, spe: int, moveset: Array[MoveData]) -> Battler:
	var b := Battler.new()
	b.species_name = mon_name
	b.types = types
	b.max_hp = hp
	b.hp = hp
	b.attack = atk
	b.defense = def
	b.sp_attack = spa
	b.sp_defense = spd
	b.speed = spe
	b.moves = moveset
	return b


static func _make_move(key: StringName, m_name: String, type: StringName, split: int, effect: int, power: int, priority: int = 0) -> MoveData:
	var m := MoveData.new()
	m.key = key
	m.move_name = m_name
	m.type = type
	m.category = split
	m.effect = effect
	m.power = power
	m.priority = priority
	return m
