class_name MegaData
extends RefCounted
## Loads data/megas.json + data/moves.json (generated from Skeli789/Complete-Fire-Red-Upgrade:
## mega stone list, Battle Tower spreads, battle_moves.c) and builds Battlers that hold their Mega Stone.

const MEGAS_PATH: String = "res://data/megas.json"
const MOVES_PATH: String = "res://data/moves.json"
const STONE_ITEM_BASE: int = 500
const ITEM_EFFECT_MEGA_STONE: int = 0xFE # EVO_MEGA / HOLD_EFFECT mega stone marker

static var _megas: Array = []
static var _moves: Dictionary = {}
static var _loaded: bool = false


static func _read_json(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("MegaData: cannot open %s" % path)
		return null
	return JSON.parse_string(f.get_as_text())


static func ensure_loaded() -> void:
	if _loaded:
		return
	var m: Variant = _read_json(MEGAS_PATH)
	var mv: Variant = _read_json(MOVES_PATH)
	_megas = m if m is Array else []
	_moves = mv if mv is Dictionary else {}
	_loaded = true


static func all_ids() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for e: Dictionary in _megas:
		out.append(String(e["id"]))
	return out


static func entry(id: String) -> Dictionary:
	ensure_loaded()
	for e: Dictionary in _megas:
		if String(e["id"]) == id:
			return e
	return {}


static func stone_item_id(id: String) -> int:
	ensure_loaded()
	for i: int in range(_megas.size()):
		if String((_megas[i] as Dictionary)["id"]) == id:
			return STONE_ITEM_BASE + i
	return BattleContext.ITEM_NONE


static func stone_name(item_id: int) -> String:
	ensure_loaded()
	var i: int = item_id - STONE_ITEM_BASE
	if i >= 0 and i < _megas.size():
		return String((_megas[i] as Dictionary)["stone"])
	return ""


static func ability_id(ability_name: String) -> int:
	return int(BattleContext.Ability.get(ability_name, BattleContext.Ability.NONE))


static func _types(arr: Array) -> Array[StringName]:
	var t: Array[StringName] = []
	for x: Variant in arr:
		t.append(StringName(str(x)))
	while t.size() < 3:
		t.append(&"")
	return t


static func make_move(key: String) -> MoveData:
	ensure_loaded()
	var d: Dictionary = _moves.get(key, {})
	var m := MoveData.new()
	m.key = StringName(key)
	if d.is_empty():
		push_warning("MegaData: unknown move %s" % key)
		m.move_name = key
		return m
	m.move_name = String(d["name"])
	m.type = StringName(String(d["type"]))
	m.category = int(d["category"])
	m.effect = int(BattleContext.MoveEffect.get(String(d["effect"]), BattleContext.MoveEffect.HIT))
	m.power = int(d["power"])
	m.accuracy = int(d["accuracy"])
	m.priority = int(d["priority"])
	m.max_pp = int(d["pp"])
	return m


## Pre-Mega Battler holding its Mega Stone, with the Mega form's data stored for mega_evolve().
static func build(id: String) -> Battler:
	var e: Dictionary = entry(id)
	if e.is_empty():
		push_error("MegaData: unknown mega id %s" % id)
		return null
	var s: Array = e["stats"]
	var b := Battler.new()
	b.species_name = String(e["species"])
	b.level = int(e["level"])
	b.types = _types(e["types"])
	b.ability = ability_id(String(e["ability"]))
	b.held_item = stone_item_id(id)
	b.item_effect = ITEM_EFFECT_MEGA_STONE
	b.max_hp = int(s[0])
	b.hp = b.max_hp
	b.attack = int(s[1])
	b.defense = int(s[2])
	b.sp_attack = int(s[3])
	b.sp_defense = int(s[4])
	b.speed = int(s[5])
	var mv: Array[MoveData] = []
	var pps: Array[int] = []
	for k: Variant in e["moves"]:
		var md: MoveData = make_move(String(k))
		mv.append(md)
		pps.append(md.max_pp)
	b.moves = mv
	b.pp = pps
	b.mega_form_name = String(e["mega_name"])
	b.mega_types = _types(e["mega_types"])
	b.mega_ability = ability_id(String(e["mega_ability"]))
	b.mega_stats = []
	for v: Variant in e["mega_stats"]:
		b.mega_stats.append(int(v))
	b.mega_stone_item = b.held_item
	return b
