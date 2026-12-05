class_name BattleEngine
extends RefCounted

signal log_message(text: String)

var ctx: BattleContext
var ai: CFRUAI
var parties: Array[Array] = [[], []] # Index 0 = Player 6 mons, Index 1 = AI 6 mons
var active_party_idx: Array[int] = [0, 0]
var mega_used: Array[bool] = [false, false] # one Mega Evolution per side per battle
var turn: int = 0


func setup_6v6(player_team: Array[Battler], enemy_team: Array[Battler], ai_flags: int) -> void:
	parties[0] = player_team
	parties[1] = enemy_team
	active_party_idx = [0, 0]
	mega_used = [false, false]
	turn = 0

	ctx = BattleContext.new()
	ctx.battle_type = BattleContext.BATTLE_TRAINER
	ctx.difficulty = AIFlags.Difficulty.EXPERT
	ctx.trainer_ai_flags = ai_flags
	ctx.parties = parties
	ctx.battlers = [parties[0][0], parties[1][0], null, null]

	ai = CFRUAI.new(ctx)
	_emit("6v6 Battle Started: %s vs %s!" % [parties[0][0].species_name, parties[1][0].species_name])


func run_next_turn(player_action: AIMaster.Decision = null) -> bool:
	if is_battle_over():
		return false

	turn += 1
	ctx.begin_turn()
	_try_mega_evolutions()
	ctx.random_turn_number = turn
	_emit("\n--- TURN %d ---" % turn)

	# If player_action is null, let CFRU AI play both sides (great for sandbox testing!)
	var p_decision: AIMaster.Decision = player_action if player_action != null else ai.choose_action(0)
	var e_decision: AIMaster.Decision = ai.choose_action(1)

	# 1. Handle voluntary switches first (switches always happen before attacks)
	if p_decision.kind == AIMaster.Decision.Kind.SWITCH:
		_switch_mon(0, p_decision.switch_party_index)
	if e_decision.kind == AIMaster.Decision.Kind.SWITCH:
		_switch_mon(1, e_decision.switch_party_index)

	# 2. Execute attacks in speed/priority order
	var p_attacking: bool = p_decision.kind == AIMaster.Decision.Kind.MOVE and ctx.is_alive(0)
	var e_attacking: bool = e_decision.kind == AIMaster.Decision.Kind.MOVE and ctx.is_alive(1)

	if p_attacking and e_attacking:
		var p_move: MoveData = ctx.move_at(0, p_decision.move_slot)
		var e_move: MoveData = ctx.move_at(1, e_decision.move_slot)
		if _goes_first(0, p_move, 1, e_move):
			_use_move(0, 1, p_move)
			if ctx.is_alive(1):
				_use_move(1, 0, e_move)
		else:
			_use_move(1, 0, e_move)
			if ctx.is_alive(0):
				_use_move(0, 1, p_move)
	elif p_attacking:
		_use_move(0, 1, ctx.move_at(0, p_decision.move_slot))
	elif e_attacking:
		_use_move(1, 0, ctx.move_at(1, e_decision.move_slot))

	# 3. End-of-turn residual damage (Burn, Poison)
	_apply_end_of_turn_effects()

	# 4. Handle fainted Pokémon replacements
	_handle_faint_replacements()

	return not is_battle_over()


func _goes_first(bank_a: int, move_a: MoveData, bank_b: int, move_b: MoveData) -> bool:
	if move_a.priority != move_b.priority:
		return move_a.priority > move_b.priority
	var spd_a: int = ctx.b_speed(bank_a)
	var spd_b: int = ctx.b_speed(bank_b)
	if ctx.trick_room:
		return spd_a < spd_b
	return spd_a > spd_b if spd_a != spd_b else (randf() < 0.5)


func _use_move(atk_bank: int, def_bank: int, move: MoveData) -> void:
	if move == null or not ctx.is_alive(atk_bank) or not ctx.is_alive(def_bank):
		return

	var atk: Battler = ctx.battlers[atk_bank]
	var def: Battler = ctx.battlers[def_bank]
	var slot: int = ctx.find_move_slot(move, atk_bank)
	if slot < BattleContext.MAX_MOVES and atk.pp[slot] > 0:
		atk.pp[slot] -= 1
	ctx.global_last_used_move = move

	if move.category == BattleContext.MoveSplit.STATUS:
		_emit("%s used %s!" % [atk.species_name, move.move_name])
		_apply_status_move(atk_bank, def_bank, move)
		return

	var dmg: int = ctx.get_final_damage(move, atk_bank, def_bank, 1)
	def.hp = maxi(0, def.hp - dmg)
	_emit("%s used %s -> %d dmg! (%s: %d/%d HP)" % [
		atk.species_name, move.move_name, dmg, def.species_name, def.hp, def.max_hp
	])
	if def.hp == 0:
		_emit("  %s fainted!" % def.species_name)


func _try_mega_evolutions() -> void:
	for bank: int in range(2):
		if mega_used[bank] or not ctx.is_alive(bank):
			continue
		var mon: Battler = ctx.battlers[bank]
		if mon.can_mega_evolve():
			var stone: String = MegaData.stone_name(mon.held_item)
			var old_name: String = mon.species_name
			mon.mega_evolve()
			mega_used[bank] = true
			ctx.clear_cached_ai_data()
			_emit("%s's %s is reacting to the Mega Ring!" % [old_name, stone])
			_emit("  %s Mega Evolved into %s! (Ability: %s)" % [old_name, mon.species_name, String(BattleContext.Ability.keys()[mon.ability]).capitalize()])


func _boost(b: Battler, stat_idx: int, amount: int) -> void:
	b.stat_stages[stat_idx] = clampi(b.stat_stages[stat_idx] + amount, 0, 12)


func _apply_status_move(atk_bank: int, def_bank: int, move: MoveData) -> void:
	var atk: Battler = ctx.battlers[atk_bank]
	var def: Battler = ctx.battlers[def_bank]
	match move.effect:
		BattleContext.MoveEffect.PARALYZE:
			def.status1 |= BattleContext.STATUS1_PARALYSIS
			_emit("  %s is paralyzed!" % def.species_name)
		BattleContext.MoveEffect.WILL_O_WISP:
			def.status1 |= BattleContext.STATUS1_BURN
			_emit("  %s was burned!" % def.species_name)
		BattleContext.MoveEffect.TOXIC:
			def.status1 |= BattleContext.STATUS1_TOXIC_POISON
			_emit("  %s was badly poisoned!" % def.species_name)
		BattleContext.MoveEffect.RESTORE_HP:
			var heal: int = maxi(1, int(atk.max_hp * 0.5))
			atk.hp = mini(atk.max_hp, atk.hp + heal)
			_emit("  %s restored HP! (%d/%d)" % [atk.species_name, atk.hp, atk.max_hp])
		BattleContext.MoveEffect.SPIKES:
			if move.key == &"stealth_rock":
				ctx.stealth_rock[ctx.side(def_bank)] = 1
				_emit("  Pointed stones float around the opposing team!")
		BattleContext.MoveEffect.DRAGON_DANCE:
			atk.stat_stages[0] = mini(12, atk.stat_stages[0] + 1)
			atk.stat_stages[2] = mini(12, atk.stat_stages[2] + 1)
			_emit("  %s's Attack and Speed rose!" % atk.species_name)
		BattleContext.MoveEffect.ATTACK_UP_2:
			_boost(atk, 0, 2)
			_emit("  %s's Attack sharply rose!" % atk.species_name)
		BattleContext.MoveEffect.SPECIAL_ATTACK_UP_2:
			_boost(atk, 3, 2)
			_emit("  %s's Sp. Atk sharply rose!" % atk.species_name)
		BattleContext.MoveEffect.DEFENSE_UP_2:
			_boost(atk, 1, 2)
			_emit("  %s's Defense sharply rose!" % atk.species_name)
		BattleContext.MoveEffect.BULK_UP:
			_boost(atk, 0, 1)
			_boost(atk, 1, 1)
			_emit("  %s's Attack and Defense rose!" % atk.species_name)
		BattleContext.MoveEffect.MORNING_SUN, BattleContext.MoveEffect.SYNTHESIS, BattleContext.MoveEffect.MOONLIGHT, BattleContext.MoveEffect.SOFTBOILED:
			var h: int = maxi(1, int(atk.max_hp * 0.5))
			atk.hp = mini(atk.max_hp, atk.hp + h)
			_emit("  %s restored HP! (%d/%d)" % [atk.species_name, atk.hp, atk.max_hp])
		BattleContext.MoveEffect.CALM_MIND:
			atk.stat_stages[3] = mini(12, atk.stat_stages[3] + 1)
			atk.stat_stages[4] = mini(12, atk.stat_stages[4] + 1)
			_emit("  %s's Sp. Atk and Sp. Def rose!" % atk.species_name)


func _switch_mon(bank: int, new_party_idx: int) -> void:
	if new_party_idx < 0 or new_party_idx >= parties[bank].size():
		return
	var next_mon: Battler = parties[bank][new_party_idx]
	if next_mon == null or next_mon.hp <= 0:
		return

	# Reset stat stages on switch
	next_mon.stat_stages = [6, 6, 6, 6, 6, 6, 6]
	active_party_idx[bank] = new_party_idx
	ctx.battlers[bank] = next_mon
	ctx.clear_cached_ai_data()
	_emit("Side %d sent out %s!" % [bank, next_mon.species_name])

	# Apply Stealth Rock entry hazard damage
	if ctx.stealth_rock[ctx.side(bank)] > 0:
		var sr_dmg: int = maxi(1, int(next_mon.max_hp * 0.125))
		next_mon.hp = maxi(0, next_mon.hp - sr_dmg)
		_emit("  Pointed stones dug into %s! (%d/%d HP)" % [next_mon.species_name, next_mon.hp, next_mon.max_hp])


func _apply_end_of_turn_effects() -> void:
	for bank: int in [0, 1]:
		if not ctx.is_alive(bank):
			continue
		var mon: Battler = ctx.battlers[bank]
		if (mon.status1 & (BattleContext.STATUS1_BURN | BattleContext.STATUS1_POISON | BattleContext.STATUS1_TOXIC_POISON)) != 0:
			var chip: int = maxi(1, int(mon.max_hp / 8.0))
			mon.hp = maxi(0, mon.hp - chip)
			_emit("  %s took status damage! (%d/%d HP)" % [mon.species_name, mon.hp, mon.max_hp])
			if mon.hp == 0:
				_emit("  %s fainted!" % mon.species_name)


func _handle_faint_replacements() -> void:
	for bank: int in [0, 1]:
		if not ctx.is_alive(bank) and _has_alive_reserve(bank):
			var pick: int = ai.pick_replacement_after_faint(bank)
			if pick < 0 or parties[bank][pick].hp <= 0:
				pick = _first_alive_reserve(bank)
			if pick >= 0:
				_switch_mon(bank, pick)


func _has_alive_reserve(bank: int) -> bool:
	return _first_alive_reserve(bank) >= 0


func _first_alive_reserve(bank: int) -> int:
	for i: int in parties[bank].size():
		if parties[bank][i] != null and parties[bank][i].hp > 0:
			return i
	return -1


func is_battle_over() -> bool:
	var p_alive: bool = _has_alive_reserve(0)
	var e_alive: bool = _has_alive_reserve(1)
	if not p_alive or not e_alive:
		_emit("\n=== BATTLE OVER! WINNER: %s ===" % ("PLAYER" if p_alive else "CFRU BOSS AI"))
		return true
	return false


func _emit(msg: String) -> void:
	print(msg)
	log_message.emit(msg)
