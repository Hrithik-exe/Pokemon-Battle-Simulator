class_name AINegatives
extends RefCounted
## Port of src/Battle_AI/ai_negatives.c (AIScript_Negatives / Roaming / Safari / FirstBattle).
## Registration:  AINegatives.register_all(ai_master)
##   or just:     ai_master.register_script(AIFlags.SCRIPT_NEGATIVES, AINegatives.evaluate)
##
## ASSEMBLY ORDER of this file (GDScript has no #include, so paste in this order):
##   1. this file as-is
##   2. c.gd           (_effect_switch, first half)    + c_part2.gd (rest of the match, appended inline)
##   3. d.gd           (_protect, _spikes first half)  + d_part2.gd (rest of _spikes, label blocks, _run_label)
## Replace the marker comment "# >>> PASTE c.gd + c_part2.gd + d.gd + d_part2.gd HERE <<<" below.

const ME = BattleContext.MoveEffect
const AB = BattleContext.Ability
const SS = BattleContext.StatStage
const BC = preload("res://scripts/battle/battle_context.gd")

## CFRU `#ifdef FROSTBITE`. false = Freeze behaves as a normal (hard) freeze.
const FROSTBITE: bool = false

## goto labels / control flow. DONE == `break` out of the effect switch.
enum L {
	DONE, STANDARD_DAMAGE, CHECK_SLEEP, RECURSE, SUBSTITUTE_CHECK, DEFENSE_UP, SPDEF_UP, ATK_SPATK_UP,
	ACC_CHECK_2, COSMIC_POWER, LOWER_EVASION, HAZE_CHECK, RECOVERY, DEFAULT_RECOVERY, POISON_CHECK,
	PARALYZE_CHECK, BURN_CHECK, FREEZE_CHECK, CONFUSE, TWO_TURN_CHECK, HEAL_TARGET,
}


## Per-evaluation state (replaces the locals of AIScript_Negatives).
class _S:
	extends RefCounted
	var ctx: BattleContext
	var data: BattleContext.AIScriptData
	var atk: int = 0
	var def: int = 0
	var move: MoveData = null          # after Z-move replacement
	var predicted: MoveData = null     # move the target is expected to use on the attacker (null = none)
	var recurse_move: MoveData = null  # set before returning L.RECURSE
	var key: StringName = &""          # ctx.move_key(move)
	var effect: int = 0
	var split: int = 0
	var target: int = 0
	var move_type: StringName = &""
	var acc: int = 100
	var v: int = 0                     # viability


# ================================================================ entry point
static func evaluate(ctx: BattleContext, atk: int, def: int, move: MoveData, viability: int, data: BattleContext.AIScriptData) -> int:
	var s: _S = _S.new()
	s.ctx = ctx
	s.data = data
	s.atk = atk
	s.def = def
	s.v = viability
	s.predicted = ctx.valid_move_prediction(def, atk)
	s.move = ctx.try_replace_with_zmove(atk, def, move)

	data.atk_ability = ctx.get_ai_ability(atk, def, s.move)
	data.def_ability = ctx.get_ai_ability(def, atk, s.predicted)
	if ctx.is_target_ability_ignored(data.def_ability, data.atk_ability, s.move):
		data.def_ability = AB.NONE

	s.effect = ctx.move_effect(s.move)
	s.key = ctx.move_key(s.move)
	s.split = ctx.calc_move_split(s.move, atk, def)
	s.target = ctx.base_move_target(s.move, atk)
	s.move_type = ctx.move_type_special(atk, s.move)
	s.acc = ctx.calc_ai_accuracy(s.move, atk, def)

	if (s.target & BC.TARGET_USER) == 0: # "Affects User Check" -> SKIP_CHECK_TARGET
		if _target_checks(s):
			return s.v

	# ---- SKIP_CHECK_TARGET
	if ctx.move_has_tag(s.move, &"sound") and ctx.cant_use_sound_moves(atk):
		return 0 # Throat Chop: can't select this move period
	if ctx.move_has_tag(s.move, &"healing") and ctx.is_heal_blocked(atk):
		return 0 # Heal Block: can't select this move period

	if ctx.has_battle_type(BC.BATTLE_RAID):
		if ctx.move_has_tag(s.move, &"raid_banned"):
			return 0
		if atk == BC.BANK_RAID_BOSS and ctx.move_has_tag(s.move, &"raid_mon_banned"):
			return 0
	if ctx.has_raid_shields(def) and atk != def and s.split == BC.MoveSplit.STATUS:
		_dec(s, 10) # Status moves can't be used while Raid Shields are up
		return s.v

	# Primal weather
	if s.split != BC.MoveSplit.STATUS and ctx.weather_has_effect():
		if (ctx.weather & BC.WEATHER_SUN_PRIMAL) != 0 and s.move_type == &"water":
			_dec(s, 20)
			return s.v
		if (ctx.weather & BC.WEATHER_RAIN_PRIMAL) != 0 and s.move_type == &"fire":
			_dec(s, 20)
			return s.v

	# Shiny wild check
	if ctx.is_tag_battle() and not ctx.is_trainer_battle() and not ctx.has_battle_type(BC.BATTLE_RAID) \
			and ctx.is_mon_shiny(def) and not ctx.is_player_in_control(atk) and not ctx.is_bag_disabled() \
			and not ctx.cant_catch_because_flag() and s.split != BC.MoveSplit.STATUS:
		_dec(s, 20) # Try to avoid attacking a shiny wild mon
		return s.v

	# ---- Move effects switch (+ goto labels)
	var label: int = _effect_switch(s)
	while label != L.DONE:
		if label == L.RECURSE:
			if s.recurse_move == null:
				break
			return evaluate(ctx, atk, def, s.recurse_move, viability, data)
		label = _run_label(s, label)

	if _dbl(s) and data.partner_move != null and ctx.move_effect(data.partner_move) == ME.HELPING_HAND \
			and s.split == BC.MoveSplit.STATUS:
		_dec(s, 10) # Don't use a status move if the partner wants to help
	return s.v # _dec() already floors at 0


# ================================================================ target checks (skipped for user-targeting moves)
## Returns true when the C code `return`ed early (s.v already holds the value to return).
static func _target_checks(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var def: int = s.def
	var m: MoveData = s.move

	_try_to_kill_bonus(s)

	if c.move_has_tag(m, &"gravity_banned") and c.gravity_active:
		s.v = 0
		return true # Can't select this move period
	if c.move_has_tag(m, &"powder") and not c.is_affected_by_powder(def):
		_dec(s, 10) # No return: could be reduced further by absorb abilities
	if c.move_has_tag(m, &"dynamax_banned") and c.is_dynamaxed(def):
		_dec(s, 10)
		return true

	if c.no_mold_breakers(d.atk_ability, m):
		if _def_ability_checks(s):
			return true
		if _dbl(s) and not _tp(s):
			if _def_partner_ability_checks(s):
				return true
			if _atk_partner_ability_checks(s):
				return true

	# Prankster (not OLD_PRANKSTER)
	if d.atk_ability == AB.PRANKSTER and s.split == BC.MoveSplit.STATUS \
			and (s.target & (BC.TARGET_OPPONENTS_FIELD | BC.TARGET_USER)) == 0 \
			and c.is_of_type(def, &"dark") and c.side(atk) != c.side(def):
		_dec(s, 10)
		return true

	if _terrain_check(s):
		return true

	# Powder & Ion Deluge check
	if _good(s) and not _tp(s):
		if s.move_type == &"fire":
			if c.has_used_move(def, &"powder") and c.thinking.sim_rng[0] < 75:
				_dec(s, 19) # Don't use Fire-type move 75% of the time
				return true
		elif s.move_type == &"normal":
			if c.has_used_move(def, &"ion_deluge") and c.thinking.sim_rng[0] < 75 and c.is_electric_absorption_ability(d.def_ability):
				_dec(s, 19)
				return true
			var lr: MoveData = c.last_resulting_move(def)
			if lr != null and c.move_key(lr) == &"plasma_fists" and c.is_electric_absorption_ability(d.def_ability):
				_dec(s, 19)
				return true

	# Status Wide Guard check
	if _dbl(s) and (s.target & BC.TARGET_SPREAD) != 0:
		if s.split == BC.MoveSplit.STATUS and _good(s) and c.thinking.sim_rng[0] < 75 \
				and (c.has_used_move(def, &"wide_guard") \
				or (c.is_alive(d.bank_def_partner) and c.has_used_move(d.bank_def_partner, &"wide_guard"))):
			_dec(s, 10)
			return true
		elif (c.side_status(c.side(def)) & BC.SIDE_WIDE_GUARD) != 0: # Mainly so Raid Bosses don't spam
			_dec(s, 10)
			return true
	return false


## `#ifdef AI_TRY_TO_KILL_RATE`: ctx.ai_try_to_kill_rate == 0 disables it.
static func _try_to_kill_bonus(s: _S) -> void:
	var c: BattleContext = s.ctx
	if c.ai_try_to_kill_rate <= 0 or c.thinking.ai_flags != AIFlags.CHECK_BAD_MOVE:
		return # Only basic AI
	var rate: int = c.ai_try_to_kill_rate
	if c.difficulty == AIFlags.Difficulty.EASY:
		rate = _idiv(rate, 5)
	if c.random_turn_number % 100 >= rate or not c.damaging_move_in_moveset(s.atk) or _tp(s):
		return
	if not c.is_double_battle() or c.count_alive_mons_on_def_side(s.atk, s.def) == 1:
		if c.move_knocks_out_possibly_goes_first_with_best_accuracy(s.move, s.atk, s.def, true):
			s.v = c.increase_viability(s.v, 7)
		elif c.is_strongest_move(s.move, s.atk, s.def):
			s.v = c.increase_viability(s.v, 2)
	elif c.hook_increase_doubles_damage_viability.is_valid():
		s.v = int(c.hook_increase_doubles_damage_viability.call(s.v, s.atk, s.def, s.move))


static func _def_ability_checks(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var def: int = s.def
	var m: MoveData = s.move
	var mt: StringName = s.move_type
	var tp: bool = _tp(s)
	var status: bool = s.split == BC.MoveSplit.STATUS
	var lowering: bool = c.move_effect_in_table(m, &"stat_lowering")
	var set_status: bool = c.move_effect_in_table(m, &"set_status")

	match d.def_ability:
		AB.VOLT_ABSORB, AB.MOTOR_DRIVE, AB.LIGHTNING_ROD:
			if mt == &"electric" and not tp: # Good idea to attack partner
				_dec(s, 20)
				return true
		AB.WATER_ABSORB, AB.DRY_SKIN, AB.STORM_DRAIN:
			if mt == &"water" and not tp:
				_dec(s, 20)
				return true
		AB.FLASH_FIRE:
			if mt == &"fire" and not tp:
				_dec(s, 20)
				return true
		AB.SAP_SIPPER:
			if mt == &"grass" and not tp:
				_dec(s, 20)
				return true
		AB.JUSTIFIED:
			if mt == &"dark" and not status and not tp and _rise(s, def, SS.ATK) \
					and not c.move_knocks_out_x_hits(m, atk, def, 2) and c.real_physical_move_in_moveset(def):
				_dec(s, 4) # Don't risk raising enemy stats
		AB.RATTLED:
			if not status and (mt == &"dark" or mt == &"ghost" or mt == &"bug") and not tp and _rise(s, def, SS.SPEED) \
					and not _ko(s, 1) and d.atk_speed > d.def_speed:
				_dec(s, 1 if _ko(s, 2) else 9)
		AB.STEAM_ENGINE:
			if not status and (mt == &"water" or mt == &"fire") and not tp and _rise(s, def, SS.SPEED) \
					and not _ko(s, 1) and d.atk_speed > d.def_speed:
				_dec(s, 5 if _ko(s, 2) else 9)
		AB.SOUNDPROOF:
			if c.move_has_tag(m, &"sound"):
				_dec(s, 10)
				return true
		AB.BULLETPROOF:
			if c.move_has_tag(m, &"ball_bomb"):
				_dec(s, 10)
				return true
		AB.DAZZLING, AB.QUEENLY_MAJESTY:
			if c.move_priority(atk, m) > 0:
				_dec(s, 10)
				return true
		AB.AROMA_VEIL:
			if c.move_has_tag(m, &"aroma_veil_protected"):
				_dec(s, 10)
				return true
		AB.SWEET_VEIL:
			if s.effect == ME.SLEEP or s.effect == ME.YAWN:
				_dec(s, 10)
				return true
		AB.FLOWER_VEIL:
			if c.is_of_type(def, &"grass") and (set_status or lowering or s.key == &"parting_shot"):
				_dec(s, 10)
				return true
		AB.MAGIC_BOUNCE:
			if c.move_has_tag(m, &"magic_coat_affected"):
				_dec(s, 20)
				return true
		AB.CONTRARY:
			if lowering and not tp: # Good idea to attack partner
				_dec(s, 20)
				return true
		AB.MIRROR_ARMOR:
			if lowering: # Bad even when attacking a partner
				_dec(s, 20)
				return true
		AB.CLEAR_BODY, AB.FULL_METAL_BODY, AB.WHITE_SMOKE:
			if lowering or s.key == &"parting_shot":
				_dec(s, 10)
				return true
		AB.HYPER_CUTTER:
			if s.effect == ME.ATTACK_DOWN or s.effect == ME.ATTACK_DOWN_2:
				_dec(s, 10)
				return true
		AB.KEEN_EYE:
			if s.effect == ME.ACCURACY_DOWN or s.effect == ME.ACCURACY_DOWN_2:
				_dec(s, 10)
				return true
		AB.BIG_PECKS:
			if s.effect == ME.DEFENSE_DOWN or s.effect == ME.DEFENSE_DOWN_2:
				_dec(s, 10)
				return true
		AB.DEFIANT:
			if status and lowering and not tp and _rise(s, def, SS.ATK) and c.real_physical_move_in_moveset(def):
				_dec(s, 8) # Not 10 because the move still works, just isn't recommended
				return true
		AB.COMPETITIVE:
			if status and lowering and not tp and _rise(s, def, SS.SPATK) and c.special_move_in_moveset(def):
				_dec(s, 8)
				return true
		AB.COMATOSE:
			if set_status:
				_dec(s, 10)
				return true
		AB.SHIELDS_DOWN:
			if c.species_is(d.def_species, &"minior_shield") and set_status:
				_dec(s, 10)
				return true
		AB.WONDER_SKIN:
			if status:
				s.acc = 50
		AB.LEAF_GUARD:
			if (c.weather & BC.WEATHER_SUN_ANY) != 0 and not c.item_effect_ignores_sun_and_rain(d.def_item_effect) \
					and set_status and c.weather_has_effect():
				_dec(s, 10)
				return true
	return false


static func _def_partner_ability_checks(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var m: MoveData = s.move
	var mt: StringName = s.move_type

	match d.def_partner_ability:
		AB.LIGHTNING_ROD:
			if mt == &"electric" and (s.target & BC.TARGET_USER) == 0 and not c.is_move_redirection_prevented(m, d.atk_ability):
				_dec(s, 20)
				return true
		AB.STORM_DRAIN:
			if mt == &"water" and (s.target & BC.TARGET_USER) == 0 and not c.is_move_redirection_prevented(m, d.atk_ability):
				_dec(s, 20)
				return true
		AB.MAGIC_BOUNCE:
			if c.move_has_tag(m, &"magic_coat_affected") and (s.target & (BC.TARGET_SPREAD | BC.TARGET_OPPONENTS_FIELD)) != 0:
				_dec(s, 20)
				return true
		AB.SWEET_VEIL:
			if s.effect == ME.SLEEP or s.effect == ME.YAWN:
				_dec(s, 10)
				return true
		AB.FLOWER_VEIL:
			if c.is_of_type(s.def, &"grass") and (c.move_effect_in_table(m, &"set_status") \
					or c.move_effect_in_table(m, &"stat_lowering") or s.key == &"parting_shot"):
				_dec(s, 10)
				return true
		AB.AROMA_VEIL:
			if c.move_has_tag(m, &"aroma_veil_protected"):
				_dec(s, 10)
				return true
		AB.DAZZLING, AB.QUEENLY_MAJESTY:
			if c.move_priority(s.atk, m) > 0:
				_dec(s, 10)
				return true
	return false


## Attacker's partner may steal a single-target move (Lightning Rod / Storm Drain).
static func _atk_partner_ability_checks(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	if (s.target & BC.TARGET_SPREAD) != 0 or _tp(s):
		return false
	match d.atk_partner_ability:
		AB.LIGHTNING_ROD:
			if s.move_type == &"electric" and (s.target & BC.TARGET_USER) == 0 and not c.is_move_redirection_prevented(s.move, d.atk_ability):
				_dec(s, 10) # Only 10 because it wouldn't be so bad to hit the partner
				return true
		AB.STORM_DRAIN:
			if s.move_type == &"water" and (s.target & BC.TARGET_USER) == 0 and not c.is_move_redirection_prevented(s.move, d.atk_ability):
				_dec(s, 10)
				return true
	return false


static func _terrain_check(s: _S) -> bool:
	var c: BattleContext = s.ctx
	match c.terrain:
		BC.TERRAIN_ELECTRIC:
			if (s.effect == ME.SLEEP or s.effect == ME.YAWN) and c.is_grounded(s.def):
				_dec(s, 10)
				return true
		BC.TERRAIN_MISTY:
			if (c.move_effect_in_table(s.move, &"set_status") or c.move_effect_in_table(s.move, &"confusion")) and c.is_grounded(s.def):
				_dec(s, 10)
				return true
		BC.TERRAIN_PSYCHIC:
			if c.move_priority(s.atk, s.move) > 0 and c.is_grounded(s.def):
				_dec(s, 10)
				return true
	return false


# ================================================================ helpers
## DECREASE_VIABILITY(x): ctx doubles the amount in doubles and floors at 0.
static func _dec(s: _S, amount: int) -> void:
	s.v = s.ctx.decrease_viability(s.v, amount)


## IS_DOUBLE_BATTLE as redefined in ai_negatives.c (not a plain 1v1 double battle).
static func _dbl(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	return c.is_double_battle() and ((c.is_alive(d.foe1) and c.is_alive(d.foe2)) or c.is_alive(d.bank_atk_partner))


static func _ko(s: _S, hits: int) -> bool:
	return s.ctx.move_knocks_out_x_hits(s.move, s.atk, s.def, hits)


static func _hit_first(s: _S) -> bool:
	return s.ctx.move_would_hit_first(s.move, s.atk, s.def)


static func _special_result(s: _S) -> int:
	return s.ctx.ai_special_type_calc(s.move, s.atk, s.def)


## AI_SpecialTypeCalc(move, atk, def) & MOVE_RESULT_NO_EFFECT
static func _no_effect(s: _S) -> bool:
	return (_special_result(s) & BC.RESULT_NO_EFFECT) != 0


static func _fall(s: _S, bank: int, stat: int) -> bool:
	return s.ctx.ai_stat_can_fall(bank, stat)


static func _rise(s: _S, bank: int, stat: int) -> bool:
	return s.ctx.ai_stat_can_rise(bank, stat)


## MoveBlockedBySubstitute(move, atk, def)
static func _sub(s: _S) -> bool:
	return s.ctx.move_blocked_by_substitute(s.move, s.atk, s.def)


static func _good(s: _S) -> bool: # GOOD_AI
	return s.ctx.thinking.ai_flags > AIFlags.CHECK_BAD_MOVE


static func _lock(s: _S) -> bool: # GOOD_AI_MOVE_LOCKED
	var c: BattleContext = s.ctx
	return _good(s) and (c.is_choice_item_effect_or_ability(s.data.atk_item_effect, s.data.atk_ability) or c.encore_timer[s.atk] > 0)


static func _tp(s: _S) -> bool: # TARGETING_PARTNER
	return s.def == s.data.bank_atk_partner


static func _tr_active(c: BattleContext) -> bool: # Trick Room up and not about to end
	return c.trick_room and not c.trick_room_on_last_turn()


static func _slp_frz() -> int: # (STATUS1_SLEEP | STATUS1_FREEZE) under #ifndef FROSTBITE
	return BC.STATUS1_SLEEP | (0 if FROSTBITE else BC.STATUS1_FREEZE)


static func _not_really_asleep(status1: int) -> bool: # ((s & SLEEP) == 1 || !(s & SLEEP))
	var slp: int = status1 & BC.STATUS1_SLEEP
	return slp == 1 or slp == 0


static func _atk_asleep(s: _S) -> bool: # ATTACKER_ASLEEP
	return (s.data.atk_status1 & BC.STATUS1_SLEEP) != 0 and s.data.atk_status1 > 1


static func _tgt_asleep(s: _S) -> bool: # TARGET_ASLEEP
	return (s.data.def_status1 & BC.STATUS1_SLEEP) != 0 and s.data.def_status1 > 1


@warning_ignore("integer_division")
static func _idiv(a: int, b: int) -> int:
	return a / b


## COPYCAT_CHECK_LAST_MOVE
static func _copycat_check_last_move(s: _S) -> int:
	var c: BattleContext = s.ctx
	var last: MoveData = c.global_last_used_move
	if last == null or c.move_has_tag(last, &"copycat_banned") or c.find_move_slot(last, s.atk) < BattleContext.MAX_MOVES:
		_dec(s, 10) # If you have the move, use it directly
		return L.DONE
	s.recurse_move = last
	return L.RECURSE


# ---------------------------------------------------------------- partner-move macros
static func _partner_chose(s: _S) -> bool: # gChosenMovesByBanks[bankAtkPartner] != MOVE_NONE
	return s.ctx.chosen_moves[s.data.bank_atk_partner] != null


## PARTNER_MOVE_EFFECT_IS_SAME_NO_TARGET
static func _p_eff_nt(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	return _dbl(s) and pm != null and s.ctx.move_effect(s.move) == s.ctx.move_effect(pm) and _partner_chose(s)


## PARTNER_MOVE_EFFECT_IS_SAME
static func _p_eff(s: _S) -> bool:
	return _p_eff_nt(s) and s.ctx.move_targets[s.data.bank_atk_partner] == s.def


## PARTNER_MOVE_IS_SAME_NO_TARGET
static func _p_same_nt(s: _S) -> bool:
	return _dbl(s) and _partner_chose(s) and s.move == s.data.partner_move


## PARTNER_MOVE_IS_SAME
static func _p_move(s: _S) -> bool:
	return _p_same_nt(s) and s.ctx.move_targets[s.data.bank_atk_partner] == s.def


## PARTNER_MOVE_IS_MAX_MOVE_WITH_EFFECT(effect)
static func _p_max(s: _S, effect: int) -> bool:
	var pm: MoveData = s.data.partner_move
	return _dbl(s) and _partner_chose(s) and pm != null and s.ctx.is_max_move_with_effect(pm, effect)


## PARTNER_MOVE_EFFECT_IS_WEATHER
static func _p_weather(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	if not _dbl(s) or not _partner_chose(s) or pm == null:
		return false
	match s.ctx.move_effect(pm):
		ME.SUNNY_DAY, ME.RAIN_DANCE, ME.SANDSTORM, ME.HAIL:
			return true
	return s.ctx.is_max_move_with_weather_effect(pm)


## PARTNER_MOVE_EFFECT_IS_TERRAIN
static func _p_terrain(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	return _dbl(s) and _partner_chose(s) and pm != null \
			and (s.ctx.move_effect(pm) == ME.SET_TERRAIN or s.ctx.is_max_move_with_terrain_effect(pm))


## PARTNER_MOVE_EFFECT_IS_MISTY_TERRAIN (target must be grounded)
static func _p_misty(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	return _dbl(s) and _partner_chose(s) and pm != null \
			and (s.ctx.move_key(pm) == &"misty_terrain" or s.ctx.is_max_move_with_misty_terrain_effect(pm)) \
			and s.ctx.is_grounded(s.def)


## PARTNER_MOVE_EFFECT_IS_SLEEP_BLOCKING_TERRAIN
static func _p_sleep_terrain(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var pm: MoveData = s.data.partner_move
	if not _dbl(s) or not _partner_chose(s) or pm == null:
		return false
	var k: StringName = c.move_key(pm)
	return ((k == &"misty_terrain" or c.is_max_move_with_misty_terrain_effect(pm)) and c.is_grounded(s.def)) \
			or ((k == &"electric_terrain" or c.is_max_move_with_electric_terrain_effect(pm)) and c.is_affected_by_electric_terrain(s.def))


## PARTNER_MOVE_IS_TAILWIND_TRICKROOM
static func _p_tw_tr(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	if not _dbl(s) or not _partner_chose(s) or pm == null:
		return false
	var k: StringName = s.ctx.move_key(pm)
	return k == &"tailwind" or k == &"trick_room"


## PARTNER_MOVE_IS_CONFUSION_MAX_MOVE
static func _p_confusion_max(s: _S) -> bool:
	var pm: MoveData = s.data.partner_move
	return _dbl(s) and _partner_chose(s) and pm != null and s.ctx.is_max_move_with_confusion_effect(pm)


## PartnerMoveEffectIsStatusSameTarget()
static func _p_status(s: _S) -> bool:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var ap: int = d.bank_atk_partner
	var pm: MoveData = d.partner_move
	if not _dbl(s) or c.chosen_moves[ap] == null or c.move_targets[ap] != s.def or pm == null:
		return false
	match c.move_effect(pm):
		ME.SLEEP, ME.POISON, ME.TOXIC, ME.PARALYZE, ME.WILL_O_WISP, ME.YAWN:
			return true
		ME.PARALYZE_HIT, ME.BURN_HIT, ME.POISON_HIT, ME.BAD_POISON_HIT, ME.FREEZE_HIT:
			if c.calc_secondary_effect_chance(ap, pm, d.atk_partner_ability) >= 75 and not c.move_blocked_by_substitute(s.move, ap, s.def):
				return true
	return c.is_max_move_with_status_effect(pm)


# ================================================================ move-effect switch
## Returns the next label (L.DONE == `break`).
static func _effect_switch(s: _S) -> int:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var def: int = s.def
	var k: StringName = s.key

	match s.effect:
		BattleContext.MoveEffect.HIT:
			return L.STANDARD_DAMAGE

		BattleContext.MoveEffect.SLEEP:
			if _no_effect(s):
				_dec(s, 10)
				return L.DONE
			if k == &"dark_void" and not c.species_is(d.atk_species, &"darkrai"):
				_dec(s, 10)
				return L.DONE
			return L.CHECK_SLEEP

		BattleContext.MoveEffect.ABSORB:
			if d.def_ability == BattleContext.Ability.LIQUID_OOZE and not _ko(s, 1):
				_dec(s, 6)
			if k == &"strength_sap":
				if d.def_ability == BattleContext.Ability.CONTRARY:
					_dec(s, 10)
				elif not _fall(s, def, BattleContext.StatStage.ATK):
					_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		BattleContext.MoveEffect.EXPLOSION:
			if not c.ai_okay_with_suicide:
				_dec(s, 10)
				return L.DONE
			if c.no_mold_breakers(d.atk_ability, s.move) and c.ability_on_field(BattleContext.Ability.DAMP):
				_dec(s, 10)
			elif (d.def_status3 & BattleContext.STATUS3_SEMI_INVULNERABLE) != 0 and _hit_first(s):
				_dec(s, 10) # Target will still be semi-invulnerable when attack lands
			elif c.viable_mon_count_from_bank(def) == 1 and _ko(s, 1):
				pass # Good to use move
			elif _dbl(s):
				if not _ko(s, 1) \
						or not c.move_knocks_out_x_hits(s.move, atk, d.bank_def_partner, 1) \
						or c.viable_mon_count_from_bank(def) >= 3:
					_dec(s, 4)
			else:
				if _ko(s, 1):
					if c.viable_mon_count_from_bank(def) >= 2 and c.can_knock_out_without_move(s.move, atk, def, false):
						_dec(s, 4) # Better to use a different move to knock out
				else:
					_dec(s, 4)
			return L.STANDARD_DAMAGE

		BattleContext.MoveEffect.DREAM_EATER:
			if d.def_ability != BattleContext.Ability.COMATOSE and (d.def_status1 & BattleContext.STATUS1_SLEEP) == 0:
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		BattleContext.MoveEffect.MIRROR_MOVE:
			if k == &"copycat":
				if _hit_first(s):
					return _copycat_check_last_move(s)
				if s.predicted == null:
					return _copycat_check_last_move(s)
				elif c.move_has_tag(s.predicted, &"copycat_banned") or c.find_move_slot(s.predicted, atk) < 4:
					_dec(s, 10)
					return L.DONE
				s.recurse_move = s.predicted
				return L.RECURSE
			# Mirror Move
			var taken: MoveData = c.last_taken_move_from(atk, def)
			if taken != null:
				s.recurse_move = taken
				return L.RECURSE
			_dec(s, 10)
			return L.DONE

		BattleContext.MoveEffect.SPLASH:
			if not c.is_type_z_crystal(d.atk_item, c.move_base_type(s.move)) or c.zmove_used(atk):
				_dec(s, 10)
			return L.DONE

		BattleContext.MoveEffect.TELEPORT:
			if c.is_trainer_battle():
				if not c.has_mon_to_switch_to(atk):
					_dec(s, 10)
			elif c.side(atk) == BattleContext.SIDE_PLAYER:
				if not c.has_mon_to_switch_to(atk):
					_dec(s, 10)
			else: # Wild enemy
				if _dbl(s) or c.is_trapped(atk, false):
					_dec(s, 10)
			return L.DONE

		ME.ATTACK_UP, ME.ATTACK_UP_2:
			if _lock(s):
				_dec(s, 10)
			elif not (k == &"howl" and _tp(s)): # Howl on partner handled in ai_partner
				if d.atk_ability == AB.CONTRARY or not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk):
					_dec(s, 10)
			return L.DONE

		ME.DEFENSE_UP, ME.DEFENSE_UP_2, ME.DEFENSE_CURL:
			if _lock(s):
				_dec(s, 10)
				return L.DONE
			match k:
				&"flower_shield":
					if _tp(s):
						return L.DONE
					if not c.is_of_type(atk, &"grass"):
						_dec(s, 10)
						return L.DONE
				&"stuff_cheeks":
					if not c.has_consumed_berry(atk):
						_dec(s, 10)
						return L.DONE
			return L.DEFENSE_UP

		ME.SPEED_UP, ME.SPEED_UP_2:
			if d.atk_ability == AB.CONTRARY or not _rise(s, atk, SS.SPEED) or _lock(s) or _tr_active(c):
				_dec(s, 10)
			return L.DONE

		ME.SPECIAL_ATTACK_UP, ME.SPECIAL_ATTACK_UP_2:
			if d.atk_ability == AB.CONTRARY or not _rise(s, atk, SS.SPATK) or _lock(s) or not c.special_move_in_moveset(atk):
				_dec(s, 10)
			return L.DONE

		ME.SPECIAL_DEFENSE_UP, ME.SPECIAL_DEFENSE_UP_2:
			if _lock(s):
				_dec(s, 10)
				return L.DONE
			if k == &"aromatic_mist":
				if not c.is_double_battle() or not _tp(s):
					_dec(s, 10)
				return L.DONE
			return L.SPDEF_UP

		ME.ACCURACY_UP, ME.ACCURACY_UP_2:
			if d.atk_ability == AB.CONTRARY or _lock(s) or not _rise(s, atk, SS.ACC):
				_dec(s, 10)
				return L.DONE
			return L.ACC_CHECK_2

		ME.EVASION_UP, ME.EVASION_UP_2, ME.MINIMIZE:
			if _lock(s):
				_dec(s, 10)
			elif k == &"acupressure":
				if d.def_ability == AB.CONTRARY or c.stats_maxed(def):
					_dec(s, 10)
			elif d.atk_ability == AB.CONTRARY or not _rise(s, atk, SS.EVASION):
				_dec(s, 10)
			return L.DONE

		ME.ATK_SPATK_UP:
			if _lock(s):
				_dec(s, 10)
				return L.DONE
			match k:
				&"rototiller":
					if _tp(s):
						return L.DONE
					if not c.is_of_type(atk, &"grass") or not c.is_grounded(atk):
						_dec(s, 10)
						return L.DONE
				&"gear_up":
					if not c.is_plus_minus_ability(d.atk_ability) and not _tp(s):
						_dec(s, 10)
						return L.DONE
			return L.ATK_SPATK_UP

		ME.ATK_ACC_UP: # Hone Claws
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
			elif not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk):
				if not _rise(s, atk, SS.ACC):
					_dec(s, 10)
				else:
					return L.ACC_CHECK_2
			return L.DONE

		ME.DEF_SPD_UP: # Shelter
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
			elif not _rise(s, atk, SS.DEF) and not _rise(s, atk, SS.SPEED):
				_dec(s, 10)
			return L.DONE

		ME.COSMIC_POWER:
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
				return L.DONE
			if k == &"magnetic_flux":
				if _tp(s):
					return L.DONE
				if not c.is_plus_minus_ability(d.atk_ability):
					_dec(s, 10)
					return L.DONE
			return L.COSMIC_POWER

		ME.BULK_UP:
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
			elif k == &"coil":
				if not _rise(s, atk, SS.ACC) and (not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk)) \
						and not _rise(s, atk, SS.DEF):
					_dec(s, 10)
			elif (not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk)) and not _rise(s, atk, SS.DEF):
				_dec(s, 10)
			return L.DONE

		ME.CALM_MIND:
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
			elif k == &"quiver_dance" or k == &"geomancy":
				if not _rise(s, atk, SS.SPEED) and (not _rise(s, atk, SS.SPATK) or not c.special_move_in_moveset(atk)) \
						and not _rise(s, atk, SS.SPDEF):
					_dec(s, 10)
				elif _tr_active(c):
					_dec(s, 10)
			elif (not _rise(s, atk, SS.SPATK) or not c.special_move_in_moveset(atk)) and not _rise(s, atk, SS.SPDEF):
				if not (k == &"take_heart" and d.atk_status1 != 0): # Take Heart can cure status
					_dec(s, 10)
			return L.DONE

		ME.DRAGON_DANCE:
			if d.atk_ability == AB.CONTRARY or _lock(s):
				_dec(s, 10)
				return L.DONE
			if k == &"shell_smash":
				if (not _rise(s, atk, SS.SPATK) or not c.special_move_in_moveset(atk)) \
						and (not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk)) \
						and not _rise(s, atk, SS.SPEED):
					_dec(s, 10)
				elif _tr_active(c):
					_dec(s, 10)
			elif _tr_active(c):
				_dec(s, 10)
			elif (not _rise(s, atk, SS.ATK) or not c.real_physical_move_in_moveset(atk)) and not _rise(s, atk, SS.SPEED):
				_dec(s, 10)
			return L.DONE

		ME.EXTREME_EVOBOOST:
			if c.main_stats_maxed(atk) or _lock(s):
				_dec(s, 10)
			elif k == &"no_retreat":
				if c.is_trapped_by_no_retreat(atk):
					_dec(s, 10)
			elif k == &"clangorous_soul":
				if c.b_hp(atk) <= _idiv(c.b_max_hp(atk), 3):
					_dec(s, 10)
			return L.DONE

		ME.CHARGE:
			if (d.atk_status3 & BC.STATUS3_CHARGED_UP) != 0 or _lock(s):
				_dec(s, 10)
				return L.DONE
			if not c.damaging_move_type_in_moveset(atk, &"electric"):
				return L.SPDEF_UP
			return L.DONE

		# ---- decreased-stat effects
		ME.ATTACK_DOWN, ME.ATTACK_DOWN_2:
			if not c.can_stat_be_lowered(SS.ATK, def, atk, d.def_ability) or not c.real_physical_move_in_moveset(def):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.TICKLE: # Attack & Defense down
			if not c.can_stat_be_lowered(SS.ATK, def, atk, d.def_ability) \
					and (not c.can_stat_be_lowered(SS.DEF, def, atk, d.def_ability) or not c.real_physical_move_in_moveset(def)):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.PLAY_NICE: # Attack & Sp. Atk down
			if (not c.can_stat_be_lowered(SS.SPATK, def, atk, d.def_ability) or not c.special_move_in_moveset(def)) \
					and (not c.can_stat_be_lowered(SS.ATK, def, atk, d.def_ability) or not c.real_physical_move_in_moveset(def)):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.VENOM_DRENCH: # Attack, Sp. Atk & Speed down
			if (d.def_status1 & BC.STATUS1_PSN_ANY) == 0 \
					or (not c.can_stat_be_lowered(SS.SPEED, def, atk, d.def_ability) \
					and (not c.can_stat_be_lowered(SS.ATK, def, atk, d.def_ability) or not c.real_physical_move_in_moveset(def)) \
					and (not c.can_stat_be_lowered(SS.SPATK, def, atk, d.def_ability) or not c.special_move_in_moveset(def))):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.DEFENSE_DOWN, ME.DEFENSE_DOWN_2:
			return _lower_or_sub(s, SS.DEF)

		ME.SPEED_DOWN, ME.SPEED_DOWN_2:
			return _lower_or_sub(s, SS.SPEED)

		ME.SPECIAL_ATTACK_DOWN, ME.SPECIAL_ATTACK_DOWN_2:
			if k == &"captivate" and (d.atk_gender == BC.GENDERLESS or d.def_gender == BC.GENDERLESS or d.atk_gender == d.def_gender):
				_dec(s, 10)
			elif not c.can_stat_be_lowered(SS.SPATK, def, atk, d.def_ability) or not c.special_move_in_moveset(def):
				_dec(s, 10)
			else:
				return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.SPECIAL_DEFENSE_DOWN, ME.SPECIAL_DEFENSE_DOWN_2:
			return _lower_or_sub(s, SS.SPDEF)

		ME.ACCURACY_DOWN, ME.ACCURACY_DOWN_2:
			return _lower_or_sub(s, SS.ACC)

		ME.EVASION_DOWN, ME.EVASION_DOWN_2:
			return L.LOWER_EVASION

		ME.HAZE:
			return L.HAZE_CHECK

		ME.BIDE:
			if not c.damaging_move_in_moveset(def) or c.get_health_percentage(atk) < 30 or (d.def_status1 & _slp_frz()) != 0:
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.ROAR:
			if _p_eff(s):
				_dec(s, 10) # Don't blow out the same Pokemon twice
			elif c.will_faint_from_secondary_damage(def) or c.leech_seed_damage(def) > 0 or c.nightmare_damage(def) > 0 \
					or c.curse_damage(def) > 0 or c.trap_damage(def) > 0 \
					or c.poison_damage(def, true) >= _idiv(c.b_max_hp(def), 4):
				_dec(s, 10)
			elif k == &"dragon_tail" or k == &"circle_throw":
				return L.STANDARD_DAMAGE
			elif not c.has_mon_to_switch_to(def) or d.def_ability == AB.SUCTION_CUPS or (d.def_status3 & BC.STATUS3_ROOTED) != 0:
				_dec(s, 10)
			return L.DONE

		ME.CONVERSION:
			if k == &"reflect_type":
				var dt: Array[StringName] = c.battler_types(def)
				var t1: StringName = dt[0]
				var t2: StringName = dt[1]
				var t3: StringName = dt[2]
				if c.is_blank_type(t1) and c.is_blank_type(t2) and c.is_blank_type(t3):
					_dec(s, 10)
				elif _sub(s):
					_dec(s, 10)
				else:
					if c.is_blank_type(t1) and c.is_blank_type(t2) and not c.is_blank_type(t3):
						t1 = &"normal"
						t2 = &"normal"
					else:
						if c.is_blank_type(t1):
							t1 = t2
						elif c.is_blank_type(t2):
							t2 = t1
						if c.is_blank_type(t3):
							t3 = BC.TYPE_BLANK
					var at: Array[StringName] = c.battler_types(atk)
					if at[0] == t1 and at[1] == t2 and at[2] == t3:
						_dec(s, 10) # All types already match
			elif c.is_of_type(atk, c.move_base_type(c.move_at(atk, 0))):
				_dec(s, 10) # First move's type already matches
			return L.DONE

		ME.RESTORE_HP, ME.MORNING_SUN:
			return L.RECOVERY

		ME.REST:
			if not c.can_rest(atk):
				_dec(s, 10)
			return L.RECOVERY

		ME.POISON, ME.TOXIC:
			if k == &"toxic_thread" and c.can_stat_be_lowered(SS.SPEED, def, atk, d.def_ability) and d.def_ability != AB.CONTRARY:
				return L.DONE
			if _no_effect(s):
				_dec(s, 10)
				return L.DONE
			return L.POISON_CHECK

		ME.LIGHT_SCREEN:
			if (c.side_status(c.side(atk)) & BC.SIDE_LIGHTSCREEN) != 0:
				_dec(s, 10)
			elif _screen_cheese(s):
				_dec(s, 9) # Player will probably try to cheese the AI
			return L.DONE

		ME.OHKO:
			if (c.is_dynamaxed(def) and not c.has_raid_shields(def)) \
					or (_special_result(s) & (BC.RESULT_NO_EFFECT | BC.RESULT_MISSED)) != 0 \
					or (c.no_mold_breakers(d.atk_ability, s.move) and d.def_ability == AB.STURDY) \
					or c.b_level(atk) < c.b_level(def) \
					or (k == &"sheer_cold" and c.is_of_type(def, &"ice")):
				_dec(s, 10)
			return L.DONE

		ME.RECOIL_IF_MISS:
			if d.atk_ability != AB.MAGIC_GUARD and s.acc < 75:
				_dec(s, 6)
			return L.STANDARD_DAMAGE

		ME.MIST:
			if c.bank_side_has_mist(atk) or _p_eff_nt(s):
				_dec(s, 10)
			return L.DONE

		ME.FOCUS_ENERGY:
			if (d.atk_status2 & BC.STATUS2_FOCUS_ENERGY) != 0 or _p_max(s, BC.MaxEffect.CRIT_PLUS):
				_dec(s, 10)
			return L.DONE

		ME.RECOIL:
			if d.atk_ability == AB.MAGIC_GUARD or d.atk_ability == AB.ROCK_HEAD:
				return L.STANDARD_DAMAGE
			var recoil: int = c.get_final_damage(s.move, atk, def, 1)
			if c.move_has_tag(s.move, &"percent25_recoil"):
				recoil = maxi(1, _idiv(recoil, 4))
			elif c.move_has_tag(s.move, &"percent33_recoil"):
				recoil = maxi(1, _idiv(recoil, 3))
			elif c.move_has_tag(s.move, &"percent50_recoil"):
				recoil = maxi(1, _idiv(recoil, 2))
			elif c.move_has_tag(s.move, &"half_max_health_recoil"): # Mind Blown, Steel Beam
				if _sub(s):
					_dec(s, 9) # Don't use Mind Blown to break a Substitute
					return L.STANDARD_DAMAGE
				recoil = maxi(1, _idiv(c.b_max_hp(atk), 2))
			if recoil >= c.b_hp(atk) and c.viable_mon_count_from_bank(def) > 1:
				if not _ko(s, 1) or c.can_knock_out_without_move(s.move, atk, def, true):
					_dec(s, 4) # Not as good to use if you'll faint and not win
			return L.STANDARD_DAMAGE

		ME.CONFUSE:
			return L.CONFUSE

		ME.TRANSFORM:
			if (d.atk_status2 & BC.STATUS2_TRANSFORMED) != 0 \
					or (d.def_status2 & (BC.STATUS2_TRANSFORMED | BC.STATUS2_SUBSTITUTE)) != 0:
				_dec(s, 10)
			return L.DONE

		ME.REFLECT:
			if k == &"aurora_veil":
				if c.aurora_veil_timer[c.side(atk)] != 0 or (c.weather & BC.WEATHER_HAIL_ANY) == 0 or _p_eff_nt(s) \
						or _p_max(s, BC.MaxEffect.AURORA_VEIL):
					_dec(s, 10)
			elif (c.side_status(c.side(atk)) & BC.SIDE_REFLECT) != 0 or _p_eff_nt(s):
				_dec(s, 10)
			elif _screen_cheese(s):
				_dec(s, 9)
			return L.DONE

		ME.PARALYZE:
			return L.PARALYZE_CHECK

		ME.SUBSTITUTE:
			if (d.atk_status2 & BC.STATUS2_SUBSTITUTE) != 0 or c.get_health_percentage(atk) <= 25 \
					or (c.is_shadow_shield_battle() and not c.is_affected_by_shadow_shield_battle(atk)):
				_dec(s, 10)
			elif c.bypasses_screens(d.def_ability) or c.sound_move_in_moveset(def):
				_dec(s, 8)
			return L.DONE

		ME.RECHARGE:
			if d.atk_ability != AB.TRUANT and _ko(s, 1) and c.can_knock_out_without_move(s.move, atk, def, true):
				_dec(s, 9) # Never use as a finisher if you don't have to
			return L.STANDARD_DAMAGE

		ME.SPITE:
			if _hit_first(s):
				if c.last_used_move(def) == null:
					_dec(s, 10)
			elif s.predicted == null:
				_dec(s, 10)
			else:
				return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.MIMIC:
			if _hit_first(s):
				var lm: MoveData = c.last_used_move(def)
				if lm == null or c.move_has_tag(lm, &"mimic_banned") or c.is_z_move(c.last_printed_move(def)) \
						or c.is_any_max_move(c.last_printed_move(def)):
					_dec(s, 10)
			elif s.predicted == null:
				_dec(s, 10)
			else:
				return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.METRONOME:
			return L.DONE

		ME.LEECH_SEED:
			if c.is_of_type(def, &"grass") or (d.def_status3 & BC.STATUS3_LEECHSEED) != 0 \
					or d.def_ability == AB.LIQUID_OOZE or _p_eff(s):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.DISABLE:
			if c.disable_timer[def] == 0 and not c.item_effect_is(d.def_item_effect, &"cure_attract") and not _p_eff(s):
				if _hit_first(s):
					if c.last_used_move(def) == null:
						_dec(s, 10)
				elif s.predicted == null:
					_dec(s, 10)
			else:
				_dec(s, 10)
			return L.DONE

		ME.COUNTER, ME.MIRROR_COAT:
			if s.predicted == null or c.move_split(s.predicted) == BattleContext.MoveSplit.STATUS \
					or c.move_blocked_by_substitute(s.predicted, def, atk):
				_dec(s, 10)
			if k == &"metal_burst" and _hit_first(s):
				_dec(s, 10) # Metal Burst has no negative priority, so it can easily go first and fail
			var lu_def: MoveData = c.last_used_move(def)
			var lu_atk: MoveData = c.last_used_move(atk)
			if _good(s) and k != &"metal_burst" and lu_def != null and lu_atk != null \
					and c.move_effect(lu_atk) == s.effect \
					and c.calc_move_split(lu_def, def, atk) != c.calc_move_split(c.previous_move_prediction(def, atk), def, atk) \
					and (c.thinking.sim_rng[1] & 1) != 0:
				_dec(s, 8) # Player used a different split than predicted last turn; they may switch it up again
			return L.STANDARD_DAMAGE

		ME.ENCORE:
			if c.encore_timer[def] == 0 and not c.item_effect_is(d.def_item_effect, &"cure_attract") \
					and not c.is_dynamaxed(def) and not _p_eff(s):
				if _hit_first(s):
					if c.can_last_move_not_be_encored(def):
						_dec(s, 10)
				elif s.predicted == null:
					_dec(s, 10)
			else:
				_dec(s, 10)
			return L.DONE

		ME.ENDEAVOR:
			if c.b_hp(atk) > _idiv(c.b_hp(atk) + c.b_hp(def), 2):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.PAIN_SPLIT:
			if c.b_hp(atk) > _idiv(c.b_hp(atk) + c.b_hp(def), 2):
				_dec(s, 10)
			return L.DONE

		ME.SNORE:
			if _not_really_asleep(d.atk_status1) and d.atk_ability != AB.COMATOSE:
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.SLEEP_TALK:
			if _not_really_asleep(d.atk_status1) and d.atk_ability != AB.COMATOSE:
				_dec(s, 10)
			return L.DONE

		ME.CONVERSION_2:
			if c.last_used_type_none(def):
				_dec(s, 10)
			return L.DONE

		ME.LOCK_ON:
			if k == &"laser_focus":
				if c.is_laser_focused(atk):
					_dec(s, 10)
				elif d.def_ability == AB.SHELL_ARMOR or d.def_ability == AB.BATTLE_ARMOR:
					_dec(s, 8)
				return L.DONE
			if ((d.def_status3 & BC.STATUS3_LOCKON) != 0 and c.sure_hit_bank[def] == atk) \
					or d.atk_ability == AB.NO_GUARD or d.def_ability == AB.NO_GUARD or _p_eff(s):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.SKETCH:
			if c.last_used_move(def) == null:
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.DESTINY_BOND:
			if c.destiny_bond_counter[atk] != 0 or (d.atk_status2 & BC.STATUS2_DESTINY_BOND) != 0:
				_dec(s, 10)
			return L.DONE

		ME.FALSE_SWIPE:
			if _ko(s, 1) and c.can_knock_out_without_move(s.move, atk, def, false):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.HEAL_BELL:
			if c.move_has_tag(s.move, &"sound"):
				if not c.party_member_statused(atk, true) or _p_eff_nt(s): # Check Soundproof
					_dec(s, 10)
			elif not c.party_member_statused(atk, false) or _p_eff_nt(s) or _p_max(s, BC.MaxEffect.AROMATHERAPY):
				_dec(s, 10)
			return L.DONE

		ME.MEAN_LOOK:
			if s.split != BattleContext.MoveSplit.STATUS:
				return L.STANDARD_DAMAGE
			if c.is_trapped(def, true) or _p_eff(s) or _p_max(s, BC.MaxEffect.MEAN_LOOK):
				_dec(s, 10)
			return L.DONE

		ME.NIGHTMARE:
			if (d.def_status2 & BC.STATUS2_NIGHTMARE) != 0 \
					or not ((d.def_status1 & BC.STATUS1_SLEEP) != 0 or d.def_ability == AB.COMATOSE) or _p_eff(s):
				_dec(s, 10)
			return L.DONE

		ME.CURSE:
			if c.is_of_type(atk, &"ghost"):
				if (d.def_status2 & BC.STATUS2_CURSED) != 0 or _p_eff(s):
					_dec(s, 10)
				elif c.get_health_percentage(atk) <= 50:
					_dec(s, 6)
			elif d.atk_ability == AB.CONTRARY:
				if not _fall(s, atk, SS.ATK) and not _fall(s, atk, SS.DEF) and not _rise(s, atk, SS.SPEED):
					_dec(s, 10)
			elif not _rise(s, atk, SS.ATK) and not _rise(s, atk, SS.DEF) and not _fall(s, atk, SS.SPEED):
				_dec(s, 10)
			return L.DONE

		ME.PROTECT:
			return _protect(s)

		ME.SPIKES:
			return _spikes(s)

		ME.FORESIGHT:
			if k == &"miracle_eye":
				if (d.def_status3 & BC.STATUS3_MIRACLE_EYED) != 0:
					_dec(s, 10)
				if c.stat_stage(def, SS.EVASION) <= 4 or not c.is_of_type(def, &"dark") or _p_eff(s):
					_dec(s, 9)
			elif (d.def_status2 & BC.STATUS2_FORESIGHT) != 0:
				_dec(s, 10)
			elif c.stat_stage(def, SS.EVASION) <= 4 or not c.is_of_type(def, &"ghost") or _p_eff(s):
				_dec(s, 9)
			return L.DONE

		ME.PERISH_SONG:
			var foe_a: int = c.foe(atk)
			if _dbl(s):
				var foe_b: int = c.partner(foe_a)
				if c.viable_mon_count_from_bank(atk) <= 2 and d.atk_ability != AB.SOUNDPROOF \
						and d.atk_partner_ability != AB.SOUNDPROOF and c.viable_mon_count_from_bank(foe_a) >= 3:
					_dec(s, 10) # Don't wipe your team if you're going to lose
				elif (not c.is_alive(foe_a) or c.b_ability(foe_a) == AB.SOUNDPROOF or (c.b_status3(foe_a) & BC.STATUS3_PERISH_SONG) != 0) \
						and (not c.is_alive(foe_b) or c.b_ability(foe_b) == AB.SOUNDPROOF or (c.b_status3(foe_b) & BC.STATUS3_PERISH_SONG) != 0):
					_dec(s, 10) # Both enemies are already Perish Songed
				elif _p_eff(s):
					_dec(s, 10)
			else:
				if c.viable_mon_count_from_bank(atk) == 1 and d.atk_ability != AB.SOUNDPROOF and c.viable_mon_count_from_bank(def) >= 2:
					_dec(s, 10)
				if (c.b_status3(foe_a) & BC.STATUS3_PERISH_SONG) != 0 or c.b_ability(foe_a) == AB.SOUNDPROOF:
					_dec(s, 10)
			return L.DONE

		ME.SANDSTORM:
			if _weather_blocked(s, BC.WEATHER_SANDSTORM_ANY):
				_dec(s, 10)
			return L.DONE

		ME.SWAGGER, ME.FLATTER:
			if def == d.bank_atk_partner:
				if d.def_ability == AB.CONTRARY:
					_dec(s, 10)
				return L.SUBSTITUTE_CHECK
			return L.CONFUSE

		ME.ATTRACT:
			if not c.can_be_infatuated(def, atk) or _p_eff(s) or _p_max(s, BC.MaxEffect.INFATUATE_FOES):
				_dec(s, 10)
			return L.DONE

		ME.SAFEGUARD:
			if c.bank_side_has_safeguard(atk) or (c.is_shadow_shield_battle() and not c.is_affected_by_shadow_shield_battle(atk)) \
					or _p_eff_nt(s):
				_dec(s, 10)
			return L.DONE

		ME.BURN_UP:
			if not c.is_of_type(atk, &"fire"):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.BATON_PASS:
			if k == &"u_turn" or k == &"volt_switch" or k == &"flip_turn":
				return L.STANDARD_DAMAGE
			if not c.has_mon_to_switch_to(atk):
				_dec(s, 10)
			elif k == &"parting_shot":
				# Ported verbatim: CFRU decreases when BOTH stats *can* be lowered.
				if d.def_ability == AB.CONTRARY:
					if not _rise(s, def, SS.ATK) and not _rise(s, def, SS.SPATK):
						_dec(s, 10)
				elif c.can_stat_be_lowered(SS.ATK, def, atk, d.def_ability) and c.can_stat_be_lowered(SS.SPATK, def, atk, d.def_ability):
					_dec(s, 10)
			elif (d.atk_status2 & BC.STATUS2_SUBSTITUTE) != 0 \
					or (d.atk_status3 & (BC.STATUS3_ROOTED | BC.STATUS3_AQUA_RING | BC.STATUS3_LEVITATING | BC.STATUS3_POWER_TRICK)) != 0 \
					or c.any_stat_is_raised(atk):
				pass # Worth passing
			else:
				_dec(s, 6)
			return L.DONE

		ME.RAPID_SPIN:
			if k != &"defog":
				return L.STANDARD_DAMAGE
			var ds: int = c.side(def)
			if (c.side_status(ds) & (BC.SIDE_REFLECT | BC.SIDE_LIGHTSCREEN | BC.SIDE_SAFEGUARD | BC.SIDE_MIST)) != 0 \
					or c.aurora_veil_timer[ds] != 0 or (c.side_status(c.side(atk)) & BC.SIDE_SPIKES) != 0:
				if _p_eff_nt(s) or _p_max(s, BC.MaxEffect.DEFOG):
					_dec(s, 10) # Only need one hazards removal
					return L.DONE
			if (c.side_status(ds) & BC.SIDE_SPIKES) != 0:
				_dec(s, 10) # Don't blow away opposing spikes
				return L.DONE
			if _dbl(s):
				var pm: MoveData = d.partner_move
				if pm != null and c.move_effect(pm) == ME.SPIKES \
						and not c.move_would_hit_before_other_move(s.move, atk, pm, d.bank_atk_partner):
					_dec(s, 10) # Partner will set up hazards before Defog
					return L.DONE
			return L.LOWER_EVASION

		ME.RAIN_DANCE:
			if _weather_blocked(s, BC.WEATHER_RAIN_ANY) or c.bank_on_field_has_evaporate():
				_dec(s, 10)
			return L.DONE

		ME.SUNNY_DAY:
			if _weather_blocked(s, BC.WEATHER_SUN_ANY):
				_dec(s, 10)
			return L.DONE

		ME.HAIL:
			if _weather_blocked(s, BC.WEATHER_HAIL_ANY):
				_dec(s, 10)
			return L.DONE

		ME.BELLY_DRUM:
			if d.atk_ability == AB.CONTRARY or c.get_health_percentage(atk) <= 50:
				_dec(s, 10)
			return L.DONE

		ME.PSYCH_UP:
			return L.STANDARD_DAMAGE if k == &"spectral_thief" else L.HAZE_CHECK

		ME.FUTURE_SIGHT:
			if c.future_sight_counter[def] != 0:
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.SEMI_INVULNERABLE:
			if c.item_effect_is(d.atk_item_effect, &"power_herb"):
				return L.STANDARD_DAMAGE
			if s.predicted != null and _hit_first(s) and c.move_effect(s.predicted) == ME.SEMI_INVULNERABLE:
				_dec(s, 10) # Don't Fly if the foe is going to Fly after you
			return L.TWO_TURN_CHECK

		ME.SOLARBEAM:
			if (c.weather & BC.WEATHER_SUN_ANY) != 0 and not c.item_effect_ignores_sun_and_rain(d.atk_item_effect) and c.weather_has_effect():
				return L.STANDARD_DAMAGE
			return L.TWO_TURN_CHECK

		ME.RAZOR_WIND, ME.SKULL_BASH, ME.SKY_ATTACK:
			return L.TWO_TURN_CHECK

		ME.FAKE_OUT:
			if not c.is_first_turn(atk):
				_dec(s, 10)
			elif k == &"fake_out":
				if c.is_choice_item_effect_or_ability(d.atk_item_effect, d.atk_ability) \
						and (c.viable_mon_count_from_bank(def) >= 2 or not _ko(s, 1)):
					if not c.has_mon_to_switch_to(atk):
						_dec(s, 10) # Don't lock the attacker into Fake Out if it can't switch afterwards
			return L.STANDARD_DAMAGE

		ME.STOCKPILE:
			if c.stockpile_counter[atk] >= 3:
				_dec(s, 10)
			return L.DONE

		ME.SPIT_UP:
			if c.stockpile_counter[atk] == 0:
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.SWALLOW:
			if c.stockpile_counter[atk] == 0:
				_dec(s, 10)
				return L.DONE
			return L.RECOVERY

		ME.TORMENT:
			if not c.can_be_tormented(def) or _p_eff(s) or _p_max(s, BC.MaxEffect.TORMENT_FOES):
				_dec(s, 10)
				return L.DONE
			if c.item_effect_is(d.def_item_effect, &"cure_attract"):
				_dec(s, 6)
			return L.SUBSTITUTE_CHECK

		ME.WILL_O_WISP:
			return L.BURN_CHECK

		ME.MEMENTO:
			if not c.has_mon_to_switch_to(atk) or _p_eff(s):
				_dec(s, 10)
				return L.DONE
			match k:
				&"healing_wish", &"lunar_dance":
					if c.team_fully_healed_minus_bank(atk):
						_dec(s, 10)
				&"final_gambit":
					return L.STANDARD_DAMAGE
				_: # Memento
					if _sub(s):
						_dec(s, 10)
					elif not _fall(s, def, SS.ATK) and not _fall(s, def, SS.SPATK):
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.FOCUS_PUNCH:
			match k:
				&"shell_trap":
					if _good(s) and not c.check_contact(s.predicted, def, atk):
						_dec(s, 10) # Probably better not to use it
						return L.DONE
				&"beak_blast":
					pass
				_:
					if s.predicted != null and not c.move_blocked_by_substitute(s.predicted, def, atk) \
							and c.move_split(s.predicted) != BattleContext.MoveSplit.STATUS and c.move_power(s.predicted) != 0:
						_dec(s, 10) # Probably better not to use it
						return L.DONE
			return L.STANDARD_DAMAGE

		ME.NATURE_POWER:
			s.recurse_move = c.get_nature_power_move()
			return L.RECURSE

		ME.TAUNT:
			if c.is_taunted(def) or d.def_ability == AB.OBLIVIOUS or _p_eff(s):
				_dec(s, 10)
			return L.DONE

		ME.FOLLOW_ME, ME.HELPING_HAND:
			var pm2: MoveData = d.partner_move
			if not _dbl(s) or not c.is_alive(d.bank_atk_partner) or _p_eff_nt(s) \
					or (pm2 != null and c.move_split(pm2) == BattleContext.MoveSplit.STATUS) \
					or c.is_switching_out(d.bank_atk_partner) \
					or c.is_move_redirection_prevented(null, d.def_ability): # Only checks the Ability
				_dec(s, 10)
			return L.DONE

		ME.TRICK:
			if k == &"bestow":
				if d.atk_item == BC.ITEM_NONE or not c.can_transfer_item(d.atk_species, d.atk_item):
					_dec(s, 10)
					return L.DONE
			elif not c.can_swap_items(atk, def) or d.atk_item == d.def_item or d.def_ability == AB.STICKY_HOLD:
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.ROLE_PLAY:
			var rp_a: int = c.actual_ability(atk)
			var rp_d: int = c.actual_ability(def)
			if rp_a == rp_d or rp_d == AB.NONE or c.ability_has_tag(rp_a, &"role_play_attacker_banned") \
					or c.ability_has_tag(rp_d, &"role_play_banned"):
				_dec(s, 10)
			return L.DONE

		ME.WISH:
			if c.wish_counter[atk] != 0:
				_dec(s, 10)
			return L.DONE

		ME.ASSIST:
			if not c.has_other_party_member(atk):
				_dec(s, 10)
			return L.DONE

		ME.INGRAIN:
			if k == &"aqua_ring":
				if (d.atk_status3 & BC.STATUS3_AQUA_RING) != 0:
					_dec(s, 10)
			elif (d.atk_status3 & BC.STATUS3_ROOTED) != 0:
				_dec(s, 10)
			return L.DONE

		ME.SUPERPOWER:
			if k == &"hyperspace_fury" and not c.species_is(d.atk_species, &"hoopa_unbound"):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.MAGIC_COAT:
			if not c.magic_coatable_moves_in_moveset(def):
				_dec(s, 10)
			return L.DONE

		ME.RECYCLE:
			if k == &"belch":
				if not c.can_belch(atk):
					_dec(s, 10)
					return L.DONE
				return L.STANDARD_DAMAGE
			if not c.has_consumed_item(atk) or d.atk_item != BC.ITEM_NONE:
				_dec(s, 10)
			return L.DONE

		ME.YAWN:
			if (d.def_status3 & BC.STATUS3_YAWN) != 0 or (d.def_status1 & BC.STATUS1_SLEEP) != 0:
				_dec(s, 10)
				return L.DONE
			return L.CHECK_SLEEP

		ME.KNOCK_OFF:
			if c.item_effect_is(d.def_item_effect, &"assault_vest") \
					or (c.item_effect_is(d.def_item_effect, &"choice_band") and d.atk_ability != AB.GORILLA_TACTICS and c.choiced_move(def) != null):
				var strongest: MoveData = c.get_strongest_move(def, atk)
				if strongest == null or (c.ai_special_type_calc(strongest, def, atk) & (BC.RESULT_NO_EFFECT | BC.RESULT_MISSED)) != 0:
					_dec(s, 9) # Foe's only moves don't affect the AI, so the item is irrelevant
			if k == &"corrosive_gas":
				if d.def_ability == AB.STICKY_HOLD or not c.can_knock_off_item(def):
					_dec(s, 10)
					return L.DONE
				return L.SUBSTITUTE_CHECK
			return L.STANDARD_DAMAGE

		ME.SKILL_SWAP:
			var sa: int = c.actual_ability(atk)
			var sd: int = c.actual_ability(def)
			match k:
				&"worry_seed":
					if sd == AB.INSOMNIA or c.ability_has_tag(sd, &"worry_seed_banned") or _sub(s):
						_dec(s, 10)
						return L.DONE
				&"gastro_acid":
					if c.is_ability_suppressed(def) or c.ability_has_tag(sd, &"gastro_acid_banned") or _sub(s):
						_dec(s, 10)
						return L.DONE
				&"entrainment":
					if sa == AB.NONE or c.is_dynamaxed(def) or c.ability_has_tag(sa, &"entrainment_attacker_banned") \
							or c.ability_has_tag(sd, &"entrainment_target_banned") or _sub(s):
						_dec(s, 10)
						return L.DONE
				&"core_enforcer":
					return L.STANDARD_DAMAGE
				&"simple_beam":
					if sd == AB.SIMPLE or c.ability_has_tag(sd, &"simple_beam_banned") or _sub(s):
						_dec(s, 10)
						return L.DONE
				_: # Skill Swap
					if sa == AB.NONE or sd == AB.NONE or c.is_dynamaxed(atk) or c.is_dynamaxed(def) \
							or c.ability_has_tag(sa, &"skill_swap_banned") or c.ability_has_tag(sd, &"skill_swap_banned"):
						_dec(s, 10)
						return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.IMPRISON:
			if (d.atk_status3 & BC.STATUS3_IMPRISONED) != 0:
				_dec(s, 10)
			return L.DONE

		ME.REFRESH:
			var cureable: int = BC.STATUS1_PSN_ANY | BC.STATUS1_BURN | BC.STATUS1_PARALYSIS
			if FROSTBITE:
				cureable |= BC.STATUS1_FREEZE
			if (d.atk_status1 & cureable) == 0:
				_dec(s, 10)
			elif k == &"psycho_shift":
				if (d.atk_status1 & BC.STATUS1_PSN_ANY) != 0:
					return L.POISON_CHECK
				elif (d.atk_status1 & BC.STATUS1_BURN) != 0:
					return L.BURN_CHECK
				elif (d.atk_status1 & BC.STATUS1_PARALYSIS) != 0:
					return L.PARALYZE_CHECK
				elif _atk_asleep(s):
					return L.CHECK_SLEEP
				elif FROSTBITE and (d.atk_status1 & BC.STATUS1_FREEZE) != 0:
					return L.FREEZE_CHECK
				else:
					_dec(s, 10)
			return L.DONE

		ME.SNATCH:
			if not c.has_snatchable_move(def) or _p_eff_nt(s):
				_dec(s, 10)
			return L.DONE

		ME.MUD_SPORT:
			if c.mud_sport_active or _p_eff_nt(s):
				_dec(s, 10)
			return L.DONE

		ME.WATER_SPORT:
			if c.water_sport_active or _p_eff_nt(s):
				_dec(s, 10)
			return L.DONE

		ME.STAT_SWAP_SPLIT:
			if def == d.bank_atk_partner:
				return L.DONE
			if _lock(s):
				_dec(s, 10)
				return L.DONE
			match k:
				&"power_trick":
					if c.b_stat(atk, BattleContext.Stat.ATTACK) >= c.b_stat(atk, BattleContext.Stat.DEFENSE) \
							or not c.real_physical_move_in_moveset(atk):
						_dec(s, 10)
				&"power_shift":
					if c.power_shifted[atk]: # Prevent the AI from getting in a loop
						_dec(s, 10)
				&"power_swap": # Ported verbatim (CFRU compares against the foe's Sp. Atk stage twice)
					if c.stat_stage(atk, SS.ATK) >= c.stat_stage(def, SS.SPATK) and c.stat_stage(atk, SS.SPATK) >= c.stat_stage(def, SS.SPATK):
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
				&"guard_swap": # Ported verbatim
					if c.stat_stage(atk, SS.DEF) >= c.stat_stage(def, SS.SPDEF) and c.stat_stage(atk, SS.SPDEF) >= c.stat_stage(def, SS.SPDEF):
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
				&"speed_swap":
					var sp_atk: int = c.b_stat(atk, BattleContext.Stat.SPEED)
					var sp_def: int = c.b_stat(def, BattleContext.Stat.SPEED)
					if c.weight_speed_battle:
						_dec(s, 10)
					elif _tr_active(c):
						if sp_atk <= sp_def:
							_dec(s, 10)
						else:
							return L.SUBSTITUTE_CHECK
					elif sp_atk >= sp_def:
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
				&"heart_swap":
					if _good(s):
						var good_get_rid: int = c.count_useful_boosts(def) + c.count_useful_debuffs(atk)
						var bad_get_rid: int = c.count_useful_debuffs(def) + c.count_useful_boosts(atk)
						if good_get_rid < bad_get_rid:
							_dec(s, 10)
						else:
							return L.SUBSTITUTE_CHECK
					else:
						return L.SUBSTITUTE_CHECK
				&"power_split": # CFRU stores these in u8, so sums use the low 8 bits of each stat
					var a_sum: int = (c.b_stat(atk, BattleContext.Stat.ATTACK) & 0xFF) + (c.b_stat(atk, BattleContext.Stat.SP_ATTACK) & 0xFF)
					var d_sum: int = (c.b_stat(def, BattleContext.Stat.ATTACK) & 0xFF) + (c.b_stat(def, BattleContext.Stat.SP_ATTACK) & 0xFF)
					if a_sum >= d_sum:
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
				&"guard_split":
					var a_sum2: int = (c.b_stat(atk, BattleContext.Stat.DEFENSE) & 0xFF) + (c.b_stat(atk, BattleContext.Stat.SP_DEFENSE) & 0xFF)
					var d_sum2: int = (c.b_stat(def, BattleContext.Stat.DEFENSE) & 0xFF) + (c.b_stat(def, BattleContext.Stat.SP_DEFENSE) & 0xFF)
					if a_sum2 >= d_sum2:
						_dec(s, 10)
					else:
						return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.ME_FIRST:
			if k == &"me_first" and s.predicted != null:
				if not _hit_first(s):
					_dec(s, 10)
				else:
					s.recurse_move = s.predicted
					return L.RECURSE
			else:
				_dec(s, 10) # Target is most likely switching
			return L.DONE

		ME.NATURAL_GIFT:
			if d.atk_ability == AB.KLUTZ or c.magic_room_active or not c.is_berry_item(d.atk_item):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.SET_TERRAIN:
			if _p_terrain(s) or c.battle_circus_terrain:
				_dec(s, 10)
				return L.DONE
			var wanted: int = BC.TERRAIN_NONE
			match k:
				&"electric_terrain":
					wanted = BC.TERRAIN_ELECTRIC
				&"grassy_terrain":
					wanted = BC.TERRAIN_GRASSY
				&"misty_terrain":
					wanted = BC.TERRAIN_MISTY
				&"psychic_terrain":
					wanted = BC.TERRAIN_PSYCHIC
			if wanted != BC.TERRAIN_NONE and c.terrain == wanted:
				_dec(s, 10)
			return L.DONE

		ME.PLEDGE:
			if _dbl(s) and c.b_hp(d.bank_atk_partner) > 0:
				var ppm: MoveData = d.partner_move
				if ppm != null and c.move_effect(ppm) == ME.PLEDGE and s.move != ppm: # Different pledge moves
					var pst: int = c.b_status1(d.bank_atk_partner)
					if (pst & _slp_frz()) != 0 and pst != 1: # Partner stays asleep this turn
						_dec(s, 10) # Don't use combo move if your partner will cause failure
			return L.STANDARD_DAMAGE

		ME.FIELD_EFFECTS:
			match k:
				&"trick_room":
					if _p_tw_tr(s):
						_dec(s, 10)
					if c.trick_room:
						if c.pokemon_on_side_speed_average(atk) < c.pokemon_on_side_speed_average(def):
							_dec(s, 10) # Keep the Trick Room up
					elif c.pokemon_on_side_speed_average(atk) > c.pokemon_on_side_speed_average(def):
						_dec(s, 10) # Keep the Trick Room down
				&"magic_room":
					if c.magic_room_active or _p_same_nt(s):
						_dec(s, 10)
				&"wonder_room":
					if c.wonder_room_active or _p_same_nt(s):
						_dec(s, 10)
				&"gravity":
					if (c.gravity_active and not c.is_of_type(atk, &"flying") and not c.is_floating_with_magnetism(atk) \
							and not c.item_effect_is(d.atk_item_effect, &"air_balloon")) \
							or _p_same_nt(s) or _p_max(s, BC.MaxEffect.GRAVITY):
						_dec(s, 10)
					elif not c.gravity_active and c.is_floating_with_magnetism(atk):
						_dec(s, 10) # Has Gravity to revert it if set by someone else
				&"ion_deluge":
					if c.ion_deluge_active or _p_same_nt(s):
						_dec(s, 10)
				&"plasma_fists":
					return L.STANDARD_DAMAGE
				&"court_change":
					if _p_same_nt(s) or c.side(def) == c.side(atk):
						_dec(s, 10)
					elif _good(s) and (not c.should_court_change(atk, def) or c.should_court_change(def, atk)):
						_dec(s, 10)
			return L.DONE

		ME.FLING:
			if not c.can_fling(d.atk_item, d.atk_species, d.atk_ability, atk):
				_dec(s, 10)
			match c.fling_effect(d.atk_item):
				&"burn":
					return L.BURN_CHECK
				&"paralysis":
					return L.PARALYZE_CHECK
				&"poison", &"toxic":
					return L.POISON_CHECK
				&"freeze":
					if not c.can_be_frozen(def, atk, true) or _sub(s):
						_dec(s, 10)
					return L.DONE
			return L.STANDARD_DAMAGE

		ME.ATTACK_BLOCKERS:
			match k:
				&"embargo":
					if d.def_ability == AB.KLUTZ or c.magic_room_active or c.embargo_timer[def] != 0 or _p_move(s):
						_dec(s, 10)
						return L.DONE
				&"powder":
					if not c.move_type_in_moveset(def, &"fire") or _p_move(s):
						_dec(s, 10)
						return L.DONE
				&"telekinesis":
					if (d.def_status3 & (BC.STATUS3_TELEKINESIS | BC.STATUS3_ROOTED | BC.STATUS3_SMACKED_DOWN)) != 0 \
							or c.gravity_active or c.item_effect_is(d.def_item_effect, &"iron_ball") \
							or c.species_has_tag(d.def_species, &"telekinesis_ban") or _p_move(s):
						_dec(s, 10)
						return L.DONE
				&"throat_chop":
					return L.STANDARD_DAMAGE
				_: # Heal Block
					if c.is_heal_blocked(def) or _p_move(s):
						_dec(s, 10)
						return L.DONE
			return L.SUBSTITUTE_CHECK

		ME.TYPE_CHANGES:
			match k:
				&"soak":
					var st: Array[StringName] = c.battler_types(def)
					if _p_move(s) or (st[0] == &"water" and st[1] == &"water" and c.is_blank_type(st[2])):
						_dec(s, 10)
						return L.DONE
					return L.SUBSTITUTE_CHECK
				&"trick_or_treat":
					if c.is_of_type(def, &"ghost") or _p_move(s):
						_dec(s, 10)
						return L.DONE
					return L.SUBSTITUTE_CHECK
				&"forests_curse":
					if c.is_of_type(def, &"grass") or _p_move(s):
						_dec(s, 10)
						return L.DONE
					return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.HEAL_TARGET:
			if k == &"pollen_puff":
				if not _tp(s):
					return L.STANDARD_DAMAGE
				return L.HEAL_TARGET
			if not _tp(s):
				_dec(s, 10) # Don't heal enemies
				return L.DONE
			return L.HEAL_TARGET

		ME.TOPSY_TURVY_ELECTRIFY:
			if k == &"electrify":
				if not _hit_first(s) or (s.predicted != null and c.move_type_special(def, s.predicted) == &"electric") or _p_move(s):
					_dec(s, 10)
					return L.DONE
				return L.SUBSTITUTE_CHECK
			if not _tp(s): # Topsy-Turvy
				var pos: int = c.count_banks_positive_stat_stages(def)
				var neg: int = c.count_banks_negative_stat_stages(def)
				if pos == 0 or _p_move(s):
					_dec(s, 10)
				elif neg < pos:
					_dec(s, 5)
				else:
					return L.SUBSTITUTE_CHECK
			return L.DONE

		ME.FAIRY_LOCK_HAPPY_HOUR:
			match k:
				&"fairy_lock":
					if c.fairy_lock_active or _p_same_nt(s):
						_dec(s, 10)
				&"happy_hour":
					var no_z: bool = not c.is_type_z_crystal(d.atk_item, c.move_base_type(s.move)) or c.zmove_used(atk) or c.is_mega_zmove_banned_battle()
					if c.has_battle_type(BC.BATTLE_LINK | BC.BATTLE_TOWER | BC.BATTLE_FRONTIER) or not c.is_trainer_battle() \
							or c.side(atk) != BattleContext.SIDE_PLAYER:
						if no_z:
							_dec(s, 10)
					elif no_z and c.used_happy_hour:
						_dec(s, 10) # Already used Happy Hour
				&"celebrate", &"hold_hands":
					if not c.is_type_z_crystal(d.atk_item, c.move_base_type(s.move)) \
							or not c.item_quality_matches_move_type(d.atk_item_quality, s.move) or c.zmove_used(atk):
						_dec(s, 10)
			return L.DONE

		ME.INSTRUCT_AFTER_YOU_QUASH:
			match k:
				&"instruct":
					var im: MoveData = s.predicted if not _hit_first(s) else c.last_printed_move(def)
					if im == null or c.is_dynamaxed(def) or c.move_has_tag(im, &"instruct_banned") \
							or c.move_has_tag(im, &"calls_other_moves") or c.move_effect(im) == ME.RECHARGE \
							or c.is_z_move(im) or c.b_locked_move(def) != null \
							or (c.b_status2(def) & BC.STATUS2_MULTIPLETURNS) != 0 or _p_move(s):
						_dec(s, 10)
					elif _dbl(s):
						if not _tp(s):
							_dec(s, 10)
					else: # Singles only
						var half_hp_recoil: bool = c.move_has_tag(im, &"half_max_health_recoil")
						var tmask: int = BC.TARGET_SELECTED | BC.TARGET_DEPENDS | BC.TARGET_RANDOM | BC.TARGET_BOTH | BC.TARGET_ALL | BC.TARGET_OPPONENTS_FIELD
						if (c.base_move_target(im, def) & tmask) != 0 and not half_hp_recoil:
							_dec(s, 10) # Don't force the enemy to attack you again unless it can kill itself with Mind Blown
						elif not half_hp_recoil:
							_dec(s, 5) # Do something better
				&"quash":
					if not _dbl(s) or not _hit_first(s) or _p_move(s):
						_dec(s, 10)
				_: # After You
					if not _tp(s) or not _dbl(s) or not _hit_first(s) or _p_move(s):
						_dec(s, 10)
			return L.DONE

		ME.SUCKER_PUNCH:
			if not c.physical_move_in_moveset(def) and not c.special_move_in_moveset(def):
				_dec(s, 10) # Will never work
			elif not c.is_sucker_punch_okay_to_use_this_round(s.move, atk, def):
				_dec(s, 9) # Not 10 because still usable if no other moves are viable
			else:
				return L.STANDARD_DAMAGE
			return L.DONE

		ME.TEAM_EFFECTS:
			match k:
				&"tailwind":
					if c.bank_has_tailwind(atk) or _p_tw_tr(s) or _tr_active(c):
						_dec(s, 10)
				&"lucky_chant":
					if c.lucky_chant_timer[c.side(atk)] != 0 or _p_same_nt(s):
						_dec(s, 10)
				&"magnet_rise":
					if c.gravity_active or c.magnet_rise_timer[atk] != 0 or c.item_effect_is(d.atk_item_effect, &"iron_ball") \
							or (d.atk_status3 & (BC.STATUS3_ROOTED | BC.STATUS3_LEVITATING | BC.STATUS3_SMACKED_DOWN)) != 0 \
							or c.is_in_air(atk):
						_dec(s, 10)
			return L.DONE

		ME.CAMOUFLAGE:
			if c.is_of_type(atk, c.get_camouflage_type()):
				_dec(s, 10)
			return L.DONE

		ME.LAST_RESORT:
			if not c.can_use_last_resort(atk):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.SKY_DROP:
			if c.will_faint_from_weather_soon(atk) or _sub(s) \
					or c.actual_species_weight(d.def_species, d.def_ability, d.def_item_effect, def, true) >= 2000: # 200.0 kg
				_dec(s, 10)
			elif _p_eff(s):
				_dec(s, 10) # Don't pick up the same target if it won't be there
			else:
				return L.STANDARD_DAMAGE
			return L.DONE

		ME.DAMAGE_SET_TERRAIN:
			if k == &"steel_roller":
				if c.terrain == BC.TERRAIN_NONE or _p_same_nt(s): # If one mon breaks the Terrain, the second fails
					_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		ME.POLTERGEIST:
			if c.will_poltergeist_fail(d.def_item, d.def_ability):
				_dec(s, 10)
				return L.DONE
			return L.STANDARD_DAMAGE

		_:
			return L.STANDARD_DAMAGE

	return L.DONE


# ================================================================ large effect cases
static func _protect(s: _S) -> int:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var k: StringName = s.key
	var unlimited: bool = k == &"quick_guard" or k == &"wide_guard" or k == &"crafty_shield"

	if unlimited:
		if not _dbl(s):
			_dec(s, 10)
			return L.DONE
	elif k == &"mat_block":
		if not c.is_first_turn(atk):
			_dec(s, 10)
			return L.DONE
	elif k == &"endure":
		if c.b_hp(atk) == 1 or c.is_taking_secondary_damage(atk, false): # Don't Endure if you'll die after
			_dec(s, 10)
			return L.DONE

	if (c.b_status2(s.def) & BattleContext.STATUS2_RECHARGE) != 0:
		_dec(s, 10)
		return L.DONE

	if c.effect_or_hit(c.last_resulting_move(atk)) == BattleContext.MoveEffect.PROTECT and not unlimited:
		if c.will_faint_from_secondary_damage(atk) and not c.is_moxie_ability(d.def_ability):
			_dec(s, 10) # Don't protect if you're going to faint after protecting
		elif c.protect_uses(atk) >= 2:
			_dec(s, 10)
		elif k == &"kings_shield" and c.protect_uses(atk) > 0:
			_dec(s, 9) # Pretty much never use King's Shield more than once in a row
		elif c.protect_uses(atk) == 1 and (c.thinking.sim_rng[1] & 1) != 0: # 50% chance of two Protects in a row
			if not _dbl(s):
				_dec(s, 6)
			else:
				_dec(s, 10) # Don't try double protecting in doubles

	if c.thinking.ai_flags == AIFlags.CHECK_BAD_MOVE and _dbl(s): # Basic AI minimal Protect usage in doubles
		if c.hook_should_protect.is_valid():
			var sp: int = int(c.hook_should_protect.call(atk, s.def, s.move))
			if sp == BattleContext.ProtectChoice.USE_PROTECT or sp == BattleContext.ProtectChoice.PROTECT_FROM_FOES:
				if c.hook_increase_foe_protection_viability.is_valid():
					s.v = int(c.hook_increase_foe_protection_viability.call(s.v, atk, s.def))
			elif sp == BattleContext.ProtectChoice.PROTECT_FROM_ALLIES:
				if c.hook_increase_ally_protection_viability.is_valid():
					s.v = int(c.hook_increase_ally_protection_viability.call(s.v))
	return L.DONE


static func _spikes(s: _S) -> int:
	var c: BattleContext = s.ctx
	var def: int = s.def
	var ds: int = c.side(def)

	if not AIFlags.is_semi_smart_or_lower(c.thinking.ai_flags) and not c.is_incapacitated(def) \
			and c.has_used_move_with_effect(def, BattleContext.MoveEffect.RAPID_SPIN):
		_dec(s, 9) # Player will probably try to cheese AI
		return L.DONE
	elif _dbl(s):
		if c.viable_mon_count_from_bank(def) <= 2:
			_dec(s, 10)
			return L.DONE
	elif c.viable_mon_count_from_bank(def) <= 1:
		_dec(s, 10)
		return L.DONE

	match s.key:
		&"stealth_rock":
			if c.stealth_rock[ds] > 0 or _p_same_nt(s) or _p_max(s, BattleContext.MaxEffect.STEALTH_ROCK):
				_dec(s, 10)
		&"toxic_spikes":
			if c.toxic_spikes[ds] >= 2:
				_dec(s, 10)
			elif _p_same_nt(s) and c.toxic_spikes[ds] == 1:
				_dec(s, 10) # Only one mon needs to set up the last layer
			elif not AIFlags.is_dumb(c.thinking.ai_flags) and c.toxic_spikes[ds] == 1 \
					and c.hazard_clearing_move_in_moveset_that_affects(def, s.atk):
				_dec(s, 10)
		&"sticky_web":
			if c.sticky_web[ds]:
				_dec(s, 10)
		_: # Spikes
			if c.spikes[ds] >= 3:
				_dec(s, 10)
			elif _p_same_nt(s) and c.spikes[ds] == 2:
				_dec(s, 10) # Only one mon needs to set up the last layer of Spikes
			elif not AIFlags.is_dumb(c.thinking.ai_flags) and c.spikes[ds] >= 1 \
					and c.hazard_clearing_move_in_moveset_that_affects(def, s.atk):
				_dec(s, 10) # Don't set more layers if the foe will just remove them
	return L.DONE


# ================================================================ goto-label blocks
## Runs one label block and returns the next label (L.DONE == fell out of the switch).
static func _run_label(s: _S, label: int) -> int:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var def: int = s.def

	match label:
		L.STANDARD_DAMAGE: # AI_STANDARD_DAMAGE
			if s.split != BattleContext.MoveSplit.STATUS and not _tp(s):
				if (_special_result(s) & (BattleContext.RESULT_NO_EFFECT | BattleContext.RESULT_MISSED)) != 0:
					_dec(s, 15)
			return L.DONE

		L.CHECK_SLEEP: # AI_CHECK_SLEEP
			if not c.can_be_put_to_sleep(def, atk, true) or _sub(s) or _p_status(s) or _p_sleep_terrain(s):
				_dec(s, 10)
			return L.DONE

		L.SUBSTITUTE_CHECK: # AI_SUBSTITUTE_CHECK
			if _sub(s):
				_dec(s, 10)
			return L.DONE

		L.DEFENSE_UP: # AI_DEFENSE_UP
			if d.atk_ability == BattleContext.Ability.CONTRARY or not _rise(s, atk, BattleContext.StatStage.DEF):
				_dec(s, 10)
			return L.DONE

		L.SPDEF_UP: # AI_SPDEF_UP
			if d.atk_ability == BattleContext.Ability.CONTRARY or not _rise(s, atk, BattleContext.StatStage.SPDEF):
				_dec(s, 10)
			return L.DONE

		L.ATK_SPATK_UP: # AI_ATK_SPATK_UP
			if d.atk_ability == BattleContext.Ability.CONTRARY \
					or ((not _rise(s, atk, BattleContext.StatStage.ATK) or not c.real_physical_move_in_moveset(atk)) \
					and (not _rise(s, atk, BattleContext.StatStage.SPATK) or not c.special_move_in_moveset(atk))):
				_dec(s, 10)
			return L.DONE

		L.ACC_CHECK_2: # ACC_CHECK_2
			if _good(s) and not c.move_in_moveset_with_accuracy_less_than(atk, def, 100, false):
				_dec(s, 1) # Can be used, but better not to (helps the AI know when to switch out)
			return L.DONE

		L.COSMIC_POWER: # AI_COSMIC_POWER
			if not _rise(s, atk, BattleContext.StatStage.DEF) and not _rise(s, atk, BattleContext.StatStage.SPDEF):
				_dec(s, 10)
			return L.DONE

		L.LOWER_EVASION: # AI_LOWER_EVASION
			if not c.can_stat_be_lowered(BattleContext.StatStage.EVASION, def, atk, d.def_ability):
				_dec(s, 10)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		L.HAZE_CHECK: # AI_HAZE_CHECK
			return _haze(s)

		L.RECOVERY: # AI_RECOVERY
			return _recovery(s)

		L.DEFAULT_RECOVERY: # DEFAULT_RECOVERY
			return _default_recovery(s)

		L.POISON_CHECK: # AI_POISON_CHECK
			if not c.can_be_poisoned(def, atk, true) or _sub(s) or _p_status(s) or _p_misty(s):
				_dec(s, 10)
			return L.DONE

		L.PARALYZE_CHECK: # AI_PARALYZE_CHECK
			if not c.can_be_paralyzed(def, atk, true) or _sub(s) or _p_status(s) or _p_misty(s):
				_dec(s, 10)
			elif s.key != &"glare" and _no_effect(s):
				_dec(s, 10)
			return L.DONE

		L.BURN_CHECK: # AI_BURN_CHECK
			if not c.can_be_burned(def, atk, true) or _sub(s) or _p_status(s) or _p_misty(s):
				_dec(s, 10)
			return L.DONE

		L.FREEZE_CHECK: # Frostbite-only branch of Psycho Shift
			if not c.can_be_frozen(def, atk, true) or _sub(s) or _p_status(s) or _p_misty(s):
				_dec(s, 10)
			return L.DONE

		L.CONFUSE: # AI_CONFUSE
			if not c.can_be_confused(def, atk, true) or _sub(s) or _p_status(s) or _p_misty(s) or _p_confusion_max(s):
				_dec(s, 10)
			return L.DONE

		L.TWO_TURN_CHECK: # TWO_TURN_ATTACK_CHECK
			return _two_turn(s)

		L.HEAL_TARGET: # AI_HEAL_TARGET
			if c.is_max_hp(def):
				_dec(s, 10)
			if c.b_hp(def) > _idiv(c.b_max_hp(def), 2):
				_dec(s, 5)
				return L.DONE
			return L.SUBSTITUTE_CHECK

		_:
			return L.DONE


# ---------------------------------------------------------------- larger label bodies
static func _haze(s: _S) -> int:
	var c: BattleContext = s.ctx
	var atk: int = s.atk
	var ap: int = s.data.bank_atk_partner

	if AIFlags.is_semi_smart_or_lower(c.thinking.ai_flags): # Smart AI probably won't care about its own boosts
		for i: int in range(BattleContext.StatStage.ATK, BattleContext.StatStage.EVASION + 1):
			if c.stat_stage(atk, i) > 6 or (_dbl(s) and c.stat_stage(ap, i) > 6):
				_dec(s, 10) # Don't reset own high stats
				return L.DONE
	if _good(s):
		var good_get_rid: int = c.count_useful_boosts(s.def) + c.count_useful_debuffs(atk)
		var bad_get_rid: int = c.count_useful_debuffs(s.def) + c.count_useful_boosts(atk)
		if good_get_rid < bad_get_rid:
			_dec(s, 10) # Don't reset the enemy's lowered stats
			return L.DONE
	if _p_eff_nt(s):
		_dec(s, 10)
	return L.DONE


static func _recovery(s: _S) -> int:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var pct: int = c.get_health_percentage(atk)

	match s.key:
		&"purify":
			if (d.def_status1 & BattleContext.STATUS_ANY) == 0 or _sub(s):
				_dec(s, 10)
			elif s.def == d.bank_atk_partner:
				pass # Always can heal your ally (actual possibility checked in ai_partner.c)
			elif pct == 100:
				_dec(s, 10)
			elif pct >= 90:
				_dec(s, 8) # No point in healing, but should at least do it if nothing better
			return L.DONE
		&"jungle_healing":
			if not c.should_jungle_healing_fail(atk):
				return L.DONE # It'll work, so no point in not using it
			return L.DEFAULT_RECOVERY # May still be used preemptively by other logic
		&"lunar_blessing":
			if not c.should_lunar_blessing_fail(atk):
				return L.DONE
			return L.DEFAULT_RECOVERY
		_:
			return L.DEFAULT_RECOVERY


static func _default_recovery(s: _S) -> int:
	var c: BattleContext = s.ctx
	var pct: int = c.get_health_percentage(s.atk)

	if (c.thinking.ai_flags & AIFlags.CHECK_GOOD_MOVE) != 0: # Very smart AI
		if not c.is_double_battle() and c.is_taking_secondary_damage(s.def, true):
			if pct == 100:
				_dec(s, 1) # Can heal to stall out the opponent even at full health
			return L.DONE
	if pct == 100:
		_dec(s, 10)
	elif pct >= 90:
		_dec(s, 9) # No point in healing, but should at least do it if nothing better
	return L.DONE


static func _two_turn(s: _S) -> int:
	var c: BattleContext = s.ctx
	var d: BattleContext.AIScriptData = s.data
	var atk: int = s.atk
	var def: int = s.def

	if c.item_effect_is(d.atk_item_effect, &"power_herb"):
		return L.STANDARD_DAMAGE
	if c.will_faint_from_secondary_damage(atk):
		_dec(s, 10) # Attacker will faint while charging
	if _good(s):
		var cant_move_mask: int = BattleContext.STATUS1_PARALYSIS | (0 if FROSTBITE else BattleContext.STATUS1_FREEZE)
		if (d.def_status1 & cant_move_mask) == 0 \
				and (d.def_status2 & BattleContext.STATUS2_CONFUSION) < 3 \
				and (d.def_status2 & BattleContext.STATUS2_INFATUATION) == 0 \
				and not _tgt_asleep(s):
			if c.has_protection_move_in_moveset(def, BattleContext.CHECK_REGULAR_PROTECTION) and not c.will_faint_from_secondary_damage(def):
				_dec(s, 8) # Better not to use this attack, but still can if need be
			elif d.atk_speed > d.def_speed: # Charge -> Foe attack -> Charge release
				if c.can_knock_out(def, atk) and s.predicted != null:
					_dec(s, 4)
			elif c.can_2hko(def, atk) and s.predicted != null: # Foe attack -> Charge -> Foe attack -> Release
				_dec(s, 8) # You're slower so probably not a good idea
	return L.STANDARD_DAMAGE


static func _lower_or_sub(s: _S, stat: int) -> int:
	if not s.ctx.can_stat_be_lowered(stat, s.def, s.atk, s.data.def_ability):
		_dec(s, 10)
		return L.DONE
	return L.SUBSTITUTE_CHECK


static func _screen_cheese(s: _S) -> bool:
	var c: BattleContext = s.ctx
	return c.thinking.ai_flags > AIFlags.SEMI_SMART and not c.is_incapacitated(s.def) \
			and (c.has_used_move_with_effect(s.def, BattleContext.MoveEffect.BRICK_BREAK) or c.has_used_move(s.def, &"defog"))


static func _weather_blocked(s: _S, own_weather: int) -> bool:
	var c: BattleContext = s.ctx
	return (c.weather & (own_weather | BattleContext.WEATHER_PRIMAL_ANY | BattleContext.WEATHER_CIRCUS)) != 0 \
			or _p_weather(s) \
			or c.is_current_weather_partners_weather(s.data.bank_atk_partner, s.data.atk_partner_ability)


# ================================================================ other scripts in ai_negatives.c
static func register_all(master: AIMaster) -> void:
	master.register_script(AIFlags.SCRIPT_NEGATIVES, AINegatives.evaluate)
	master.register_script(AIFlags.SCRIPT_ROAMING, AINegatives.roaming)
	master.register_script(AIFlags.SCRIPT_SAFARI, AINegatives.safari)
	master.register_script(AIFlags.SCRIPT_FIRST_BATTLE, AINegatives.first_battle)


static func _flee(ctx: BattleContext) -> void: # AI_Flee
	ctx.thinking.ai_action |= AIFlags.ACTION_DONE | AIFlags.ACTION_FLEE | AIFlags.ACTION_DO_NOT_ATTACK


static func _watch(ctx: BattleContext) -> void: # AI_Watch
	ctx.thinking.ai_action |= AIFlags.ACTION_DONE | AIFlags.ACTION_WATCH | AIFlags.ACTION_DO_NOT_ATTACK


static func roaming(ctx: BattleContext, atk: int, _def: int, _move: MoveData, viability: int, _data: BattleContext.AIScriptData) -> int:
	if ctx.b_ability(atk) == AB.RUN_AWAY or ctx.item_effect_is(ctx.b_item_effect(atk), &"can_always_run") or ctx.is_of_type(atk, &"ghost"):
		_flee(ctx)
	elif ctx.is_trapped(atk, false):
		return viability
	_flee(ctx)
	return viability


static func safari(ctx: BattleContext, _atk: int, _def: int, _move: MoveData, viability: int, _data: BattleContext.AIScriptData) -> int:
	var flee_rate: int = ctx.safari_escape_factor * 5 # 0-20
	if (randi() % 100) < flee_rate:
		_flee(ctx)
	else:
		_watch(ctx)
	return viability


static func first_battle(ctx: BattleContext, _atk: int, def: int, move: MoveData, viability: int, _data: BattleContext.AIScriptData) -> int:
	var v: int = viability
	if ctx.get_health_percentage(def) < 20 and ctx.move_split(move) != BC.MoveSplit.STATUS:
		v = ctx.decrease_viability(v, 20) # Only use status moves to let the player win
	return maxi(v, 0)
