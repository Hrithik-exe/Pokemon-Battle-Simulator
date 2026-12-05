class_name AIMaster
extends RefCounted
## Port of src/Battle_AI/ai_master.c. Entry point: decide(bank) -> Decision.
## AI scripts (Phases 2-4) plug in via register_script(bit_index, callable) where
## callable = func(ctx: BattleContext, atk: int, def: int, move: MoveData, viability: int,
##                 data: BattleContext.AIScriptData) -> int

enum AIState { SETTING_UP, PROCESSING, FINISHED, DO_NOT_PROCESS }
enum Tie { SKIP, ADD, REPLACE }


class Decision:
	extends RefCounted
	enum Kind { MOVE, SWITCH, ITEM, FLEE, WATCH }
	var kind: Kind = Kind.MOVE
	var move_slot: int = 0
	var target: int = 0
	var switch_party_index: int = -1
	var item: Variant = null
	var use_gimmick: bool = false


var ctx: BattleContext
var _scripts: Dictionary = {}


func _init(battle_context: BattleContext) -> void:
	ctx = battle_context


func register_script(bit_index: int, script: Callable) -> void:
	_scripts[bit_index] = script


func _call_script(bit_index: int, atk: int, def: int, move: MoveData, viability: int, data: BattleContext.AIScriptData) -> int:
	if not _scripts.has(bit_index):
		return viability
	var script: Callable = _scripts[bit_index]
	return clampi(int(script.call(ctx, atk, def, move, viability, data)), 0, AIFlags.MAX_VIABILITY)


# ================================================================ top-level decision
## AI_TrySwitchOrUseItem + BattleAI_ChooseMoveOrAction.
func decide(bank: int) -> Decision:
	var d: Decision = Decision.new()
	ctx.active_battler = bank

	if ctx.hook_update_gimmick_potential.is_valid():
		ctx.hook_update_gimmick_potential.call()
	var tokens: Array = _begin_temp_gimmicks()
	calculate_predictions()

	var handled: bool = false
	if ctx.is_trainer_battle():
		var wants_switch: bool = ctx.hook_should_switch.is_valid() \
				and bool(ctx.hook_should_switch.call(bank)) and not ctx.good_to_pivot[bank]
		if wants_switch:
			var idx: int = -1
			if ctx.hook_pick_switch_target.is_valid():
				idx = int(ctx.hook_pick_switch_target.call(bank))
			if idx >= 0:
				d.kind = Decision.Kind.SWITCH
				d.switch_party_index = idx
				handled = true
		elif _is_ingame_partner(bank):
			pass # partner isn't allowed to use items
		elif ctx.hook_should_use_item.is_valid():
			var item: Variant = ctx.hook_should_use_item.call(bank)
			if item != null:
				d.kind = Decision.Kind.ITEM
				d.item = item
				handled = true
	_end_temp_gimmicks(tokens)
	if handled:
		return d

	setup_ai_data(bank, 0xF)
	var choice: int = choose_move_or_action(bank)
	match choice:
		AIFlags.CHOICE_FLEE:
			d.kind = Decision.Kind.FLEE
		AIFlags.CHOICE_WATCH:
			d.kind = Decision.Kind.WATCH
		_:
			d.kind = Decision.Kind.MOVE
			d.move_slot = choice
			d.target = ctx.bank_target
			var move: MoveData = ctx.move_at(bank, choice)
			ctx.chosen_moves[bank] = move
			ctx.move_targets[bank] = ctx.bank_target
			if ctx.hook_should_use_gimmick.is_valid():
				d.use_gimmick = bool(ctx.hook_should_use_gimmick.call(bank, ctx.bank_target, move))
	return d


func _is_ingame_partner(bank: int) -> bool:
	return ctx.has_battle_type(BattleContext.BATTLE_INGAME_PARTNER) and bank == 2


# ================================================================ flags
func get_ai_flags(bank: int) -> int:
	var flags: int
	var is_trainer: bool = ctx.is_trainer_battle()

	if ctx.has_battle_type(BattleContext.BATTLE_SAFARI):
		flags = AIFlags.SAFARI
	elif ctx.has_battle_type(BattleContext.BATTLE_ROAMER):
		flags = AIFlags.ROAMING | wild_mon_is_smart(bank)
	elif ctx.has_battle_type(BattleContext.BATTLE_TUTORIAL):
		flags = AIFlags.FIRST_BATTLE
	elif ctx.has_battle_type(BattleContext.BATTLE_FRONTIER):
		flags = ctx.frontier_ai_flags
	elif ctx.has_battle_type(BattleContext.BATTLE_TOWER):
		flags = AIFlags.CHECK_BAD_MOVE | AIFlags.CHECK_GOOD_MOVE
	elif ctx.has_battle_type(BattleContext.BATTLE_RAID):
		flags = AIFlags.CHECK_BAD_MOVE | AIFlags.CHECK_GOOD_MOVE
	elif ctx.has_battle_type(BattleContext.BATTLE_SHADOW_WARRIOR):
		flags = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART
	elif ctx.has_battle_type(BattleContext.BATTLE_SCRIPTED_WILD):
		flags = AIFlags.CHECK_BAD_MOVE | wild_mon_is_smart(bank)
	elif ctx.has_battle_type(BattleContext.BATTLE_LEGENDARY):
		flags = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART
	else:
		if ctx.has_battle_type(BattleContext.BATTLE_TWO_OPPONENTS):
			flags = ctx.trainer_ai_flags | ctx.second_trainer_ai_flags
		else:
			flags = ctx.trainer_ai_flags

		match ctx.difficulty:
			AIFlags.Difficulty.EASY:
				if is_trainer:
					if AIFlags.has_flag(flags, AIFlags.CHECK_GOOD_MOVE):
						flags &= ~AIFlags.CHECK_GOOD_MOVE
						flags |= AIFlags.SEMI_SMART
					else:
						flags = AIFlags.CHECK_BAD_MOVE
			AIFlags.Difficulty.HARD:
				if is_trainer and not AIFlags.has_flag(flags, AIFlags.CHECK_GOOD_MOVE):
					flags |= AIFlags.SEMI_SMART
			AIFlags.Difficulty.EXPERT:
				if is_trainer:
					if not AIFlags.has_flag(flags, AIFlags.CHECK_GOOD_MOVE):
						flags |= AIFlags.SEMI_SMART
				else:
					flags = AIFlags.CHECK_BAD_MOVE | wild_mon_is_smart(bank)
			AIFlags.Difficulty.NORMAL:
				pass
			_:
				pass

		if not is_trainer:
			flags |= wild_mon_is_smart(bank)

	if not is_trainer and ctx.has_battle_type(BattleContext.BATTLE_INGAME_PARTNER):
		flags |= AIFlags.CHECK_BAD_MOVE
	return flags


func wild_mon_is_smart(bank: int) -> int:
	var smart: int = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART
	if ctx.smart_wild_flag:
		return smart
	if ctx.b_always_smart_species(bank):
		return smart
	if ctx.difficulty >= AIFlags.Difficulty.HARD and ctx.b_smart_wild_species(bank):
		return smart
	if ctx.b_smart_wild_species(bank):
		return smart if ctx.has_battle_type(BattleContext.BATTLE_RAID) else AIFlags.CHECK_BAD_MOVE
	if ctx.wild_always_smart:
		return AIFlags.CHECK_BAD_MOVE
	return 0


# ================================================================ setup
## BattleAI_SetupAIData: fresh thinking struct, baseline scores (100 or 0), random target, move limits.
func setup_ai_data(bank: int, default_score_moves: int = 0xF) -> void:
	var t: BattleContext.AIThinking = BattleContext.AIThinking.new()
	ctx.thinking = t
	ctx.active_battler = bank

	for i: int in BattleContext.MAX_MOVES:
		t.score[i] = AIFlags.BASE_VIABILITY if (default_score_moves & 1) != 0 else 0
		default_score_moves >>= 1

	if ctx.is_double_battle():
		ctx.bank_target = (ctx.ai_random() & BattleContext.BIT_FLANK) + (ctx.side(bank) ^ BattleContext.BIT_SIDE)
		if not ctx.is_alive(ctx.bank_target):
			ctx.bank_target ^= BattleContext.BIT_FLANK
	else:
		ctx.bank_target = bank ^ BattleContext.BIT_SIDE

	var limits: int = ctx.check_move_limitations(bank, ctx.adjust_limitation_flags_for_ai(bank))
	for i: int in BattleContext.MAX_MOVES:
		if (limits & (1 << i)) != 0:
			t.score[i] = 0
		t.sim_rng[i] = ctx.ai_random() % 100

	t.ai_flags = get_ai_flags(bank)


func populate_attacker(data: BattleContext.AIScriptData, atk: int) -> void:
	data.atk_species = ctx.b_species(atk)
	data.atk_item = ctx.b_item(atk)
	data.atk_item_effect = ctx.b_item_effect(atk)
	data.atk_item_quality = ctx.b_item_quality(atk)
	data.atk_status1 = ctx.b_status1(atk)
	data.atk_status2 = ctx.b_status2(atk)
	data.atk_status3 = ctx.b_status3(atk)
	data.atk_gender = ctx.b_gender(atk)
	data.atk_attack = ctx.b_stat(atk, BattleContext.Stat.ATTACK)
	data.atk_defense = ctx.b_stat(atk, BattleContext.Stat.DEFENSE)
	data.atk_speed = ctx.b_stat(atk, BattleContext.Stat.SPEED)
	data.atk_sp_atk = ctx.b_stat(atk, BattleContext.Stat.SP_ATTACK)
	data.atk_sp_def = ctx.b_stat(atk, BattleContext.Stat.SP_DEFENSE)

	var doubles: bool = ctx.is_double_battle()
	data.bank_atk_partner = ctx.partner(atk) if doubles else atk
	data.atk_partner_ability = ctx.b_ability(data.bank_atk_partner) if doubles else 0
	data.foe1 = ctx.foe(atk)
	data.foe2 = ctx.partner(data.foe1) if doubles else data.foe1


func populate_defender(data: BattleContext.AIScriptData, def: int) -> void:
	data.def_species = ctx.b_species(def)
	data.def_item = ctx.b_item(def)
	data.def_item_effect = ctx.b_item_effect(def)
	data.def_item_quality = ctx.b_item_quality(def)
	data.def_status1 = ctx.b_status1(def)
	data.def_status2 = ctx.b_status2(def)
	data.def_status3 = ctx.b_status3(def)
	data.def_gender = ctx.b_gender(def)
	data.def_attack = ctx.b_stat(def, BattleContext.Stat.ATTACK)
	data.def_defense = ctx.b_stat(def, BattleContext.Stat.DEFENSE)
	data.def_speed = ctx.b_stat(def, BattleContext.Stat.SPEED)
	data.def_sp_atk = ctx.b_stat(def, BattleContext.Stat.SP_ATTACK)
	data.def_sp_def = ctx.b_stat(def, BattleContext.Stat.SP_DEFENSE)

	var doubles: bool = ctx.is_double_battle()
	data.bank_def_partner = ctx.partner(def) if doubles else def
	data.def_partner_ability = ctx.b_ability(data.bank_def_partner) if doubles else 0

	data.partner_move = null
	if ctx.b_present(data.bank_atk_partner) and not ctx.is_incapacitated(data.bank_atk_partner):
		data.partner_move = ctx.get_ai_chosen_move(data.bank_atk_partner, def)


# ================================================================ choose move / action
## BattleAI_ChooseMoveOrAction. Call setup_ai_data(bank) first (decide() does).
## Returns move slot 0-3, or AIFlags.CHOICE_FLEE / CHOICE_WATCH.
func choose_move_or_action(bank: int) -> int:
	var tokens: Array = _begin_temp_gimmicks()
	var data: BattleContext.AIScriptData = BattleContext.AIScriptData.new()
	populate_attacker(data, bank)

	var ret: int
	if not ctx.is_double_battle():
		ret = _choose_singles(bank, data)
		_check_desperate_attempt(bank, ctx.foe(bank), ret, data)
	else:
		ret = _choose_doubles(bank, data)
		if (not ctx.is_alive(data.foe1) or not ctx.is_alive(data.foe2)) and not ctx.is_alive(data.bank_atk_partner):
			_check_desperate_attempt(bank, ctx.bank_target, ret, data)

	_end_temp_gimmicks(tokens)
	return ret


func _run_all_scripts(bank: int, data: BattleContext.AIScriptData) -> void:
	var t: BattleContext.AIThinking = ctx.thinking
	var flags: int = t.ai_flags
	while flags != 0:
		if (flags & 1) != 0:
			t.ai_state = AIState.SETTING_UP
			_do_ai_processing(bank, data)
		flags >>= 1
		t.ai_logic_id += 1
		t.moveset_index = 0


## BattleAI_DoAIProcessing: per-move state machine; every script result is clamped to [0, 255].
func _do_ai_processing(bank: int, data: BattleContext.AIScriptData) -> void:
	var t: BattleContext.AIThinking = ctx.thinking
	while t.ai_state != AIState.FINISHED:
		match t.ai_state:
			AIState.DO_NOT_PROCESS:
				t.ai_state = AIState.FINISHED
			AIState.SETTING_UP:
				if ctx.move_at(bank, t.moveset_index) != null and ctx.b_pp(bank, t.moveset_index) == 0:
					t.move_considered = null
				else:
					t.move_considered = ctx.move_at(bank, t.moveset_index)
				t.ai_state = AIState.PROCESSING
			AIState.PROCESSING:
				var i: int = t.moveset_index
				if t.move_considered != null and t.score[i] > 0:
					if _scripts.has(t.ai_logic_id):
						t.score[i] = _call_script(t.ai_logic_id, bank, ctx.bank_target, t.move_considered, t.score[i], data)
				else:
					t.score[i] = 0
				t.moveset_index += 1
				if t.moveset_index < BattleContext.MAX_MOVES and (t.ai_action & AIFlags.ACTION_DO_NOT_ATTACK) == 0:
					t.ai_state = AIState.SETTING_UP
				else:
					t.ai_state = AIState.FINISHED
			AIState.FINISHED:
				pass
			_:
				t.ai_state = AIState.FINISHED


func _pick_best_move_slot(bank: int) -> int:
	var t: BattleContext.AIThinking = ctx.thinking
	var best: Array[int] = [0]
	var top: int = t.score[0]
	for i: int in range(1, BattleContext.MAX_MOVES):
		if ctx.move_at(bank, i) == null:
			continue
		if t.score[i] == top:
			best.append(i)
		elif t.score[i] > top:
			best.clear()
			best.append(i)
			top = t.score[i]
	return best[ctx.ai_random() % best.size()]


func _choose_singles(bank: int, data: BattleContext.AIScriptData) -> int:
	populate_defender(data, ctx.bank_target)
	_run_all_scripts(bank, data)

	var action: int = ctx.thinking.ai_action
	if (action & AIFlags.ACTION_FLEE) != 0:
		return AIFlags.CHOICE_FLEE
	if (action & AIFlags.ACTION_WATCH) != 0:
		return AIFlags.CHOICE_WATCH
	return _pick_best_move_slot(bank)


func _choose_doubles(bank: int, data: BattleContext.AIScriptData) -> int:
	var best_points: Array[int] = [-1, -1, -1, -1]
	var action_idx: Array[int] = [AIFlags.CHOICE_NONE, AIFlags.CHOICE_NONE, AIFlags.CHOICE_NONE, AIFlags.CHOICE_NONE]

	for i: int in BattleContext.MAX_BATTLERS:
		if i == bank or not ctx.is_alive(i):
			action_idx[i] = AIFlags.CHOICE_NONE
			best_points[i] = -1
			continue

		setup_ai_data(bank, 0xF)
		ctx.bank_target = i
		populate_defender(data, i)
		ctx.thinking.ai_logic_id = 0
		ctx.thinking.moveset_index = 0
		_run_all_scripts(bank, data)

		var action: int = ctx.thinking.ai_action
		if (action & AIFlags.ACTION_FLEE) != 0:
			action_idx[i] = AIFlags.CHOICE_FLEE
			best_points[i] = 0
		elif (action & AIFlags.ACTION_WATCH) != 0:
			action_idx[i] = AIFlags.CHOICE_WATCH
			best_points[i] = 0
		else:
			action_idx[i] = _pick_best_move_slot(bank)
			best_points[i] = ctx.thinking.score[0]
			for j: int in range(1, BattleContext.MAX_MOVES):
				if ctx.move_at(bank, j) != null:
					best_points[i] = maxi(best_points[i], ctx.thinking.score[j])
			# Don't use a move against the ally unless it has more than 100 points.
			if i == (bank ^ BattleContext.BIT_FLANK) and best_points[i] < 101:
				best_points[i] = -1

	return _choose_target_doubles(bank, best_points, action_idx)


# ---------------------------------------------------------------- doubles targeting
func _move_at_pos(bank: int, pos: int) -> MoveData:
	return ctx.move_at(bank, pos) if pos < BattleContext.MAX_MOVES else null


func _wont_hit_target_with_move(atk: int, def: int, move: MoveData) -> bool:
	if move == null or not ctx.b_semi_invulnerable(def):
		return false
	var base_target: int = ctx.move_target(move)
	var directed: bool = base_target == BattleContext.TARGET_SELECTED \
			or ((base_target & BattleContext.TARGET_ALL) != 0 \
				and ctx.range_move_can_hurt_partner(move, atk, ctx.partner(atk)))
	return directed and not ctx.move_will_hit(move, atk, def) and ctx.move_would_hit_first(move, atk, def)


func _has_chosen_to_damage_target(atk: int, def: int) -> bool:
	if not ctx.is_alive(atk) or ctx.high_chance_of_being_immobilized(atk) or ctx.chosen_moves[atk] == null:
		return false
	if ctx.move_targets[atk] == def:
		return true
	var chosen: MoveData = ctx.get_ai_chosen_move(atk, def)
	return chosen != null and (ctx.move_target(chosen) & BattleContext.TARGET_SPREAD) != 0


func _partner_will_ko_target_first(atk: int, def: int) -> bool:
	var p: int = ctx.partner(atk)
	if not _has_chosen_to_damage_target(p, def):
		return false
	var p_move: MoveData = ctx.chosen_moves[p]
	return not ctx.can_knock_out_with_faster_move(def, p, p_move) \
			and not ctx.can_knock_out_with_faster_move(ctx.partner(def), p, p_move) \
			and ctx.move_would_hit_first(p_move, p, def)


func _hitting_target_with_useless_status(atk: int, def: int, action_idx: Array[int]) -> bool:
	var move: MoveData = _move_at_pos(atk, action_idx[def])
	return ctx.side(def) != ctx.side(atk) \
			and ctx.is_status_move(move) \
			and ctx.move_target(move) == BattleContext.TARGET_SELECTED \
			and _partner_will_ko_target_first(atk, def)


func _target_ko_count(move: MoveData, atk: int, target: int, atk_partner: int) -> int:
	if ctx.move_knocks_out_x_hits(move, atk, target, 1):
		return 1
	if ctx.move_effect(move) != BattleContext.MoveEffect.SUPER_FANG \
			and _has_chosen_to_damage_target(atk_partner, target) \
			and ctx.move_would_hit_first(ctx.chosen_moves[atk_partner], atk_partner, target):
		var partner_dmg: int = ctx.get_final_damage(ctx.chosen_moves[atk_partner], atk_partner, target, 1)
		if partner_dmg < ctx.b_hp(target):
			var this_dmg: int = ctx.get_final_damage(move, atk, target, 1)
			if this_dmg + partner_dmg >= ctx.b_hp(target):
				return 1
	return 0


func _get_targets_knocked_out(move: MoveData, atk: int, base_def: int) -> int:
	var count: int = 0
	var atk_partner: int = ctx.partner(atk)
	if ctx.is_alive(base_def):
		count += _target_ko_count(move, atk, base_def, atk_partner)
	var def_partner: int = ctx.partner(base_def)
	if ctx.is_alive(def_partner) and (ctx.move_target(move) & BattleContext.TARGET_SPREAD) != 0:
		count += _target_ko_count(move, atk, def_partner, atk_partner)
	return count


func _get_total_damage_for_targets(move: MoveData, atk: int, base_def: int) -> int:
	var percentage: int = 0
	if ctx.is_alive(base_def):
		var dmg: int = ctx.get_final_damage(move, atk, base_def, 1)
		percentage += (dmg * 100) / maxi(ctx.b_max_hp(base_def), 1)
	var def_partner: int = ctx.partner(base_def)
	if ctx.is_alive(def_partner) and (ctx.move_target(move) & BattleContext.TARGET_SPREAD) != 0:
		var dmg2: int = ctx.get_final_damage(move, atk, def_partner, 1)
		percentage += (dmg2 * 100) / maxi(ctx.b_max_hp(base_def), 1) # CFRU divides by base_def's max HP
	return percentage


func _should_prioritize_ko(bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_dumb(ctx.thinking.ai_flags):
		return true
	return ctx.is_doubles_attacker(bank)


func _should_prioritize_most_damage(bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_semi_smart_or_lower(ctx.thinking.ai_flags):
		return true
	if ctx.is_doubles_attacker(bank):
		return (ctx.ai_random() % 4) == 0
	return false


func _should_prioritize_dangerous(bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_semi_smart_or_lower(ctx.thinking.ai_flags):
		return false
	return ctx.is_doubles_attacker(bank)


## TRY_HIT_MOST_DAMAGE
func _tie_most_damage(try_damage: bool, this_dmg: int, most_dmg: int) -> int:
	if try_damage:
		if this_dmg < most_dmg:
			return Tie.SKIP
		if this_dmg == most_dmg:
			return Tie.ADD
		return Tie.REPLACE
	return Tie.ADD


## TRY_HIT_DANGEROUS_TARGET
func _tie_dangerous(atk: int, def: int, best_target: int, try_damage: bool, this_dmg: int, most_dmg: int) -> int:
	var this_can: bool = ctx.can_knock_out(def, atk)
	var best_can: bool = ctx.can_knock_out(best_target, atk)

	if not AIFlags.has_flag(ctx.thinking.ai_flags, AIFlags.CHECK_GOOD_MOVE):
		return Tie.ADD
	if not this_can and best_can:
		return Tie.SKIP
	if this_can and best_can:
		var this_mega: bool = ctx.b_is_mega_or_dynamaxed(def)
		var best_mega: bool = ctx.b_is_mega_or_dynamaxed(best_target)
		if not this_mega and best_mega:
			return Tie.SKIP
		if this_mega and not best_mega:
			return Tie.REPLACE
		return Tie.ADD
	if not this_can and not best_can:
		return _tie_most_damage(try_damage, this_dmg, most_dmg)
	return Tie.REPLACE # this_can and not best_can


## CANT_KNOCK_OUT_EITHER_TARGET
func _tie_no_ko(atk: int, def: int, best_target: int, try_danger: bool, try_damage: bool, this_dmg: int, most_dmg: int) -> int:
	if try_danger and this_dmg >= 50 and most_dmg >= 50:
		return _tie_dangerous(atk, def, best_target, try_damage, this_dmg, most_dmg)
	return _tie_most_damage(try_damage, this_dmg, most_dmg)


func _tie_break(atk: int, def: int, best_target: int, this_kos: int, most_kos: int, this_dmg: int, most_dmg: int,
		try_ko: bool, try_damage: bool, try_danger: bool) -> int:
	if try_ko:
		if this_kos < most_kos:
			return Tie.SKIP
		if this_kos > most_kos:
			return Tie.REPLACE
		if this_kos > 0:
			if try_danger:
				return _tie_dangerous(atk, def, best_target, try_damage, this_dmg, most_dmg)
			return Tie.ADD
	return _tie_no_ko(atk, def, best_target, try_danger, try_damage, this_dmg, most_dmg)


## ChooseTarget_Doubles: ties broken by KO count, then threat, then damage (see ai_master.c).
func _choose_target_doubles(atk: int, best_points: Array[int], action_idx: Array[int]) -> int:
	var try_ko: bool = _should_prioritize_ko(atk)
	var try_damage: bool = _should_prioritize_most_damage(atk)
	var try_danger: bool = _should_prioritize_dangerous(atk)

	var viable: Array[int] = [0]
	var most_points: int = best_points[0]
	var using_default: bool = true

	var first_pos: int = action_idx[viable[0]]
	var first_move: MoveData = _move_at_pos(atk, first_pos)

	if _wont_hit_target_with_move(atk, viable[0], first_move):
		viable[0] = 1
		most_points = best_points[1]
		first_pos = action_idx[1]
		first_move = _move_at_pos(atk, first_pos)

	var most_dmg_target: int = viable[0]
	var most_damage: int = 0
	var most_dmg_kos: int = 0
	var status_option: bool = false

	if first_pos < BattleContext.MAX_MOVES:
		if not ctx.is_status_move(first_move):
			if ctx.side(most_dmg_target) != ctx.side(atk):
				first_move = ctx.try_replace_with_zmove(atk, most_dmg_target, first_move)
				if try_ko:
					most_dmg_kos = _get_targets_knocked_out(first_move, atk, most_dmg_target)
				if try_damage or try_danger:
					most_damage = _get_total_damage_for_targets(first_move, atk, most_dmg_target)
		else:
			status_option = true

	for bank_def: int in range(1, BattleContext.MAX_BATTLERS):
		var pos: int = action_idx[bank_def]
		var move: MoveData = _move_at_pos(atk, pos)

		if _wont_hit_target_with_move(atk, bank_def, move):
			if not using_default:
				continue
			if not _wont_hit_target_with_move(atk, viable[0], first_move):
				continue

		if best_points[bank_def] == most_points:
			status_option = status_option or (pos < BattleContext.MAX_MOVES and ctx.is_status_move(move))

			if ctx.side(bank_def) != ctx.side(atk) and pos < BattleContext.MAX_MOVES and not ctx.is_status_move(move):
				move = ctx.try_replace_with_zmove(atk, bank_def, move)
				var this_kos: int = 0
				var this_damage: int = 0
				if try_ko:
					this_kos = _get_targets_knocked_out(move, atk, bank_def)
				if try_damage or try_danger:
					this_damage = _get_total_damage_for_targets(move, atk, bank_def)

				var tie: int = _tie_break(atk, bank_def, most_dmg_target, this_kos, most_dmg_kos,
						this_damage, most_damage, try_ko, try_damage, try_danger)
				if tie == Tie.SKIP:
					continue
				if tie == Tie.REPLACE:
					most_dmg_target = bank_def
					most_dmg_kos = this_kos
					most_damage = this_damage
					using_default = false
					if not status_option:
						viable.clear()
						viable.append(bank_def)
					else:
						# Replace all non-status entries, keep status/no-move entries.
						var keep: Array[bool] = [false, false, false, false]
						keep[most_dmg_target] = true
						for t: int in viable:
							var t_pos: int = action_idx[t]
							if t_pos >= BattleContext.MAX_MOVES or ctx.is_status_move(_move_at_pos(atk, t_pos)):
								keep[t] = true
						viable.clear()
						for k: int in BattleContext.MAX_BATTLERS:
							if keep[k]:
								viable.append(k)
					continue
				# Tie.ADD falls through to ADD_TARGET_AS_MOST_VIABLE.
			elif ctx.is_status_move(move) \
					and ctx.move_effect(move) != BattleContext.MoveEffect.QUASH \
					and _partner_will_ko_target_first(atk, bank_def):
				if not using_default or not _hitting_target_with_useless_status(atk, viable[0], action_idx):
					continue
				# Fall through: add alongside the first useless move.

			viable.append(bank_def)
			using_default = false

		elif best_points[bank_def] > most_points:
			if most_points >= 0 \
					and ctx.is_status_move(move) \
					and ctx.move_effect(move) != BattleContext.MoveEffect.QUASH \
					and _partner_will_ko_target_first(atk, bank_def):
				if not using_default or not _hitting_target_with_useless_status(atk, viable[0], action_idx):
					continue
				# Replace the initial useless move with this better-scored one.

			viable.clear()
			viable.append(bank_def)
			most_points = best_points[bank_def]
			using_default = false

			if (bank_def & BattleContext.BIT_FLANK) == 0: # skip work after the last enemy slot
				if not ctx.is_status_move(move):
					status_option = false
					most_dmg_target = bank_def
					if try_ko:
						most_dmg_kos = _get_targets_knocked_out(move, atk, most_dmg_target)
					if try_damage or try_danger:
						most_damage = _get_total_damage_for_targets(move, atk, most_dmg_target)
				else:
					status_option = true

	ctx.bank_target = viable[ctx.ai_random() % viable.size()]
	if ctx.bank_target == ctx.partner(atk) and most_points < 0:
		ctx.bank_target = ctx.foe(atk) # never target the partner when it's a bad idea
		if not ctx.is_alive(ctx.bank_target):
			ctx.bank_target = ctx.partner(ctx.bank_target)
	return action_idx[ctx.bank_target]


# ================================================================ desperate attempt
func _check_desperate_attempt(atk: int, def: int, pos: int, data: BattleContext.AIScriptData) -> void:
	if pos >= BattleContext.MAX_MOVES:
		return
	var chosen: MoveData = ctx.move_at(atk, pos)
	var foe_prediction: MoveData = ctx.valid_move_prediction(def, atk)

	if foe_prediction != null \
			and data.def_speed > data.atk_speed \
			and ctx.move_knocks_out_x_hits(foe_prediction, def, atk, 1):
		var hits_foe: bool = (ctx.move_target(chosen) & (BattleContext.TARGET_USER | BattleContext.TARGET_USER_OR_PARTNER \
				| BattleContext.TARGET_OPPONENTS_FIELD | BattleContext.TARGET_DEPENDS)) == 0
		if hits_foe and ctx.move_priority(atk, chosen) > 0 and ctx.strongest_move_goes_first(chosen, atk, def):
			ctx.using_desperate_move[atk] = true
	else:
		ctx.using_desperate_move[atk] = false


# ================================================================ predictions
## CalculateAIPredictions: once per turn.
func calculate_predictions() -> void:
	if ctx.calculated_predictions:
		return
	_update_strongest_moves()
	_predict_moves()
	ctx.calculated_predictions = true


func _update_strongest_moves() -> void:
	for atk: int in BattleContext.MAX_BATTLERS:
		ctx.sucker_punch_okay[atk] = (ctx.ai_random() & 1) == 1
		if ctx.is_double_battle():
			continue
		for def: int in BattleContext.MAX_BATTLERS:
			if atk == def or def == ctx.partner(atk):
				continue
			ctx.precalc_strongest(atk, def)


func _predict_moves() -> void:
	ctx.clear_move_predictions()
	var viabilities: Array[int] = [0, 0, 0, 0]
	var data: BattleContext.AIScriptData = BattleContext.AIScriptData.new()

	for atk: int in BattleContext.MAX_BATTLERS:
		if not ctx.is_alive(atk):
			continue
		var limits: int = ctx.check_move_limitations(atk, BattleContext.LIMIT_ALL) # don't predict Dynamax
		populate_attacker(data, atk)

		for def: int in BattleContext.MAX_BATTLERS:
			if atk == def or not ctx.is_alive(def):
				continue

			if ctx.b_must_recharge(atk):
				ctx.store_move_prediction(atk, def, null)
			elif ctx.b_is_asleep(atk) \
					and not ctx.moveset_has_effect(BattleContext.MoveEffect.SLEEP_TALK, atk) \
					and not ctx.moveset_has_effect(BattleContext.MoveEffect.SNORE, atk):
				ctx.store_move_prediction(atk, def, null)
			elif ctx.b_locked_move(atk) != null and ctx.moveset_has_move(ctx.b_locked_move(atk), atk):
				ctx.store_move_prediction(atk, def, ctx.b_locked_move(atk))
			else:
				var backup_flags: int = ctx.thinking.ai_flags
				ctx.thinking.ai_flags = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART | AIFlags.CHECK_GOOD_MOVE
				populate_defender(data, def)

				for i: int in BattleContext.MAX_MOVES:
					viabilities[i] = 0
				for i: int in BattleContext.MAX_MOVES:
					var base_move: MoveData = ctx.move_at(atk, i)
					if base_move == null:
						break
					if (limits & (1 << i)) != 0:
						continue
					var move: MoveData = ctx.try_replace_with_zmove(atk, def, base_move)
					var v: int = _call_script(AIFlags.SCRIPT_NEGATIVES, atk, def, move, AIFlags.BASE_VIABILITY, data)
					viabilities[i] = _call_script(AIFlags.SCRIPT_POSITIVES, atk, def, move, v, data)

				ctx.thinking.ai_flags = backup_flags

				var max_index: int = 0
				for i: int in BattleContext.MAX_MOVES:
					if viabilities[i] > viabilities[max_index]:
						max_index = i
				var best: Array[int] = [max_index]
				for i: int in BattleContext.MAX_MOVES:
					if i != max_index and viabilities[i] == viabilities[max_index]:
						best.append(i)

				if viabilities[max_index] < AIFlags.BASE_VIABILITY:
					ctx.store_switch_prediction(atk, def)
				else:
					var pick: int = best[ctx.ai_random() % best.size()]
					ctx.store_move_prediction(atk, def, ctx.move_at(atk, pick))


# ================================================================ temporary gimmick (Mega-style) preview
func _begin_temp_gimmicks() -> Array:
	var tokens: Array = []
	for bank: int in BattleContext.MAX_BATTLERS:
		var token: Variant = null
		if ctx.hook_temp_gimmick_begin.is_valid() and ctx.b_present(bank):
			token = ctx.hook_temp_gimmick_begin.call(bank)
		tokens.append(token)
	return tokens


func _end_temp_gimmicks(tokens: Array) -> void:
	if not ctx.hook_temp_gimmick_end.is_valid():
		return
	for bank: int in BattleContext.MAX_BATTLERS:
		if tokens[bank] != null:
			ctx.hook_temp_gimmick_end.call(bank, tokens[bank])
