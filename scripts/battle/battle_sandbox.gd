class_name BattleSandbox
extends Node

var engine: BattleEngine


func _ready() -> void:
	engine = BattleEngine.new()

	# Teams built from data/megas.json (CFRU Mega Stones, Mega abilities/stats, Battle Tower movesets).
	# Each side may Mega Evolve once per battle; the first Mega-capable active mon does so on turn 1.
	var player_team: Array[Battler] = _team([
		&"garchomp_mega", &"gengar_mega", &"scizor_mega", &"tyranitar_mega", &"gardevoir_mega", &"blastoise_mega",
	])
	var boss_team: Array[Battler] = _team([
		&"lucario_mega", &"alakazam_mega", &"salamence_mega", &"metagross_mega", &"charizard_mega_y", &"gyarados_mega",
	])

	var boss_flags: int = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART | AIFlags.CHECK_GOOD_MOVE
	engine.setup_6v6(player_team, boss_team, boss_flags)

	# Run up to 60 turns automatically in the Output log
	var max_turns: int = 60
	while max_turns > 0 and engine.run_next_turn():
		max_turns -= 1


func _team(ids: Array[StringName]) -> Array[Battler]:
	var out: Array[Battler] = []
	for id: StringName in ids:
		out.append(MegaData.build(String(id)))
	return out


func _make_mon(mon_name: String, types: Array[StringName], hp: int, atk: int, def: int, spa: int, spd: int, spe: int, moveset: Array[MoveData]) -> Battler:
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


func _make_move(key: StringName, m_name: String, type: StringName, split: int, effect: int, power: int, priority: int = 0) -> MoveData:
	var m := MoveData.new()
	m.key = key
	m.move_name = m_name
	m.type = type
	m.category = split
	m.effect = effect
	m.power = power
	m.priority = priority
	return m
