class_name MegaData
extends RefCounted
## Data layer generated from Skeli789/Complete-Fire-Red-Upgrade (see data/*.json):
##   species.json   1,267 species incl. every CFRU variant (Mega/Alolan/Galarian/Hisuian/Gmax/cosmetic forms)
##   abilities.json 254 CFRU abilities     items.json 656 CFRU items     moves.json 882 CFRU moves
##   megas.json     47 Mega Evolutions (stone, Mega ability/types/stats, CFRU Battle Tower sets)
## Species base stats/types/ability slots are not in the CFRU repo (they live in the ROM), so they come
## from Pokemon Showdown's public data, mapped onto CFRU species names.

const MEGAS_PATH: String = "res://data/megas.json"
const MOVES_PATH: String = "res://data/moves.json"
const SPECIES_PATH: String = "res://data/species.json"
const ITEMS_PATH: String = "res://data/items.json"
const ABILITIES_PATH: String = "res://data/abilities.json"
const ITEM_EFFECT_MEGA_STONE: int = 0xFE # marker: this held item triggers Mega Evolution

const DEFAULT_LEVEL: int = 50
const DEFAULT_IV: int = 31
const DEFAULT_EV: int = 85

static var _megas: Array = []
static var _moves: Dictionary = {}
static var _species: Array = []
static var _species_by_id: Dictionary = {}
static var _items: Array = []
static var _items_by_key: Dictionary = {}
static var _items_by_id: Dictionary = {}
static var _abilities: Array = []
static var _abilities_by_key: Dictionary = {}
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
	var sp: Variant = _read_json(SPECIES_PATH)
	var it: Variant = _read_json(ITEMS_PATH)
	var ab: Variant = _read_json(ABILITIES_PATH)
	_megas = m if m is Array else []
	_moves = mv if mv is Dictionary else {}
	_species = sp if sp is Array else []
	_items = it if it is Array else []
	_abilities = ab if ab is Array else []
	for e: Dictionary in _species:
		_species_by_id[String(e["id"])] = e
	for e: Dictionary in _items:
		_items_by_key[String(e["key"])] = e
		_items_by_id[int(e["id"])] = e
	for e: Dictionary in _abilities:
		if not _abilities_by_key.has(String(e["key"])):
			_abilities_by_key[String(e["key"])] = e
	_loaded = true


# ---------------------------------------------------------------- lookups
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


static func species_entries() -> Array:
	ensure_loaded()
	return _species


static func species(id: String) -> Dictionary:
	ensure_loaded()
	return _species_by_id.get(id, {})


static func item_entries() -> Array:
	ensure_loaded()
	return _items


static func item_by_key(key: String) -> Dictionary:
	ensure_loaded()
	return _items_by_key.get(key, {})


static func item_name(item_id: int) -> String:
	ensure_loaded()
	var d: Dictionary = _items_by_id.get(item_id, {})
	return String(d.get("name", ""))


static func stone_name(item_id: int) -> String:
	return item_name(item_id)


static func ability_entries() -> Array:
	ensure_loaded()
	return _abilities


static func ability_name(key: String) -> String:
	ensure_loaded()
	var d: Dictionary = _abilities_by_key.get(key, {})
	return String(d.get("name", key.capitalize()))


static func ability_desc(key: String) -> String:
	ensure_loaded()
	var d: Dictionary = _abilities_by_key.get(key, {})
	return String(d.get("desc", ""))


static func ability_id(ability_name_key: String) -> int:
	return int(BattleContext.Ability.get(ability_name_key, BattleContext.Ability.NONE))


static func stone_item_id(id: String) -> int:
	var e: Dictionary = entry(id)
	return int(e.get("item_num", BattleContext.ITEM_NONE))


static func move_keys() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for k: Variant in _moves.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool: return String((_moves[a] as Dictionary)["name"]) < String((_moves[b] as Dictionary)["name"]))
	return out


static func move_label(key: String) -> String:
	var d: Dictionary = _moves.get(key, {})
	if d.is_empty():
		return key
	var cat: String = ["Phys", "Spec", "Status"][int(d["category"])]
	var pw: String = "" if int(d["power"]) <= 1 else ", %d" % int(d["power"])
	return "%s (%s %s%s)" % [d["name"], String(d["type"]).capitalize(), cat, pw]


## Mega entries for a species (e.g. "charizard" -> [charizard_mega_x, charizard_mega_y]).
static func ids_for_species(species_id: String) -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for e: Dictionary in _megas:
		if String(e["species"]).to_lower() == species_id:
			out.append(String(e["id"]))
	return out


## The Mega entry triggered by holding `item_key` on `species_id`, or {} when the pair is not a Mega pair.
static func mega_entry_for(species_id: String, item_key: String) -> Dictionary:
	ensure_loaded()
	if item_key == "":
		return {}
	for e: Dictionary in _megas:
		if String(e["species"]).to_lower() == species_id and String(e["stone_key"]) == item_key:
			return e
	return {}


# ---------------------------------------------------------------- building
static func calc_stats(base: Array, level: int = DEFAULT_LEVEL, iv: int = DEFAULT_IV, ev: int = DEFAULT_EV) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(6):
		var core: int = ((2 * int(base[i]) + iv + ev / 4) * level) / 100
		out.append(core + level + 10 if i == 0 else core + 5)
	return out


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


static func _fill_moves(b: Battler, keys: Array) -> void:
	var mv: Array[MoveData] = []
	var pps: Array[int] = []
	for k: Variant in keys:
		if String(k) == "":
			continue
		var md: MoveData = make_move(String(k))
		mv.append(md)
		pps.append(md.max_pp)
	b.moves = mv
	b.pp = pps


static func _set_stats(b: Battler, s: Array[int]) -> void:
	b.max_hp = s[0]
	b.hp = s[0]
	b.attack = s[1]
	b.defense = s[2]
	b.sp_attack = s[3]
	b.sp_defense = s[4]
	b.speed = s[5]


## Any CFRU species with any ability / moves / held item. If `item_key` is the Mega Stone of this species the
## Battler is given its Mega form and will Mega Evolve on its first turn (BattleEngine forces it).
static func build_custom(species_id: String, ability_key: String, move_keys_in: Array, item_key: String) -> Battler:
	var sp: Dictionary = species(species_id)
	if sp.is_empty():
		push_error("MegaData: unknown species %s" % species_id)
		return null
	var b := Battler.new()
	b.species_name = String(sp["name"])
	b.species = int(sp["num"])
	b.level = DEFAULT_LEVEL
	b.types = _types(sp["types"])
	b.ability = ability_id(ability_key)
	_set_stats(b, calc_stats(sp["stats"]))
	_fill_moves(b, move_keys_in)
	var it: Dictionary = item_by_key(item_key)
	b.held_item = int(it["id"]) if not it.is_empty() else BattleContext.ITEM_NONE
	var me: Dictionary = mega_entry_for(species_id, item_key)
	if not me.is_empty():
		b.item_effect = ITEM_EFFECT_MEGA_STONE
		b.mega_form_name = String(me["mega_name"])
		b.mega_types = _types(me["mega_types"])
		b.mega_ability = ability_id(String(me["mega_ability"]))
		b.mega_stats = calc_stats(me["mega_base_stats"])
		b.mega_stone_item = b.held_item
	return b


## Pre-Mega Battler for one of the 47 Mega entries, using its CFRU Battle Tower spread (nature/EVs/IVs).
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
	_set_stats(b, [int(s[0]), int(s[1]), int(s[2]), int(s[3]), int(s[4]), int(s[5])])
	_fill_moves(b, e["moves"])
	b.mega_form_name = String(e["mega_name"])
	b.mega_types = _types(e["mega_types"])
	b.mega_ability = ability_id(String(e["mega_ability"]))
	b.mega_stats = []
	for v: Variant in e["mega_stats"]:
		b.mega_stats.append(int(v))
	b.mega_stone_item = b.held_item
	return b
