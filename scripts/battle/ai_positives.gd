class_name AIPositives
extends RefCounted
## Port of CFRU src/Battle_AI/ai_positives.c (AIScript_Positives, DamageMoveViabilityIncrease, AIScript_SemiSmart).
## Uses BattleContext's Phase 2 helpers; the rest is bound by name through BattleContext.ai_hooks.


static func evaluate(ctx: BattleContext, atk: int, def: int, move: MoveData, viability: int, data: BattleContext.AIScriptData) -> int:
	return _Run.new(ctx, atk, def, move, viability, data).positives()


static func evaluate_semi_smart(ctx: BattleContext, atk: int, def: int, move: MoveData, viability: int, data: BattleContext.AIScriptData) -> int:
	return _Run.new(ctx, atk, def, move, viability, data).semi_smart()


class _Run:
	extends RefCounted
	const E = BattleContext.MoveEffect
	const A = BattleContext.Ability
	const S = BattleContext.StatStage
	const STATUS: int = BattleContext.MoveSplit.STATUS
	const PHYSICAL: int = BattleContext.MoveSplit.PHYSICAL
	const SPECIAL: int = BattleContext.MoveSplit.SPECIAL
	const ST_MAX: int = 12
	const ST_ALL: int = 0xFE
	const ST_ANY: int = 0xFF
	const FROSTBITE: bool = false # CFRU's #ifdef FROSTBITE
	const HAZARDS: int = BattleContext.SIDE_SPIKES | BattleContext.SIDE_TOXIC_SPIKES \
			| BattleContext.SIDE_STEALTH_ROCK | BattleContext.SIDE_STICKY_WEB
	const SCREENS: int = BattleContext.SIDE_REFLECT | BattleContext.SIDE_LIGHT_SCREEN
	const MAX_REDIRECTS: int = 3 # guards Copycat/Mirror Move/Nature Power recursion

	var ctx: BattleContext
	var atk: int
	var def: int
	var original_move: MoveData
	var original_viability: int
	var data: BattleContext.AIScriptData
	var depth: int = 0

	var v: int = 0
	var move: MoveData
	var mk: StringName = &""
	var predicted: MoveData = null
	var cls: int = 0
	var atk_ab: int = A.NONE
	var def_ab: int = A.NONE
	var redirected: bool = false


	func _init(p_ctx: BattleContext, p_atk: int, p_def: int, p_move: MoveData, p_viability: int, p_data: BattleContext.AIScriptData) -> void:
		ctx = p_ctx
		atk = p_atk
		def = p_def
		original_move = p_move
		original_viability = p_viability
		data = p_data
		v = p_viability


	# ============================================================ entry points
	func positives() -> int:
		predicted = ctx.valid_move_prediction(def, atk)
		cls = ctx.qi(&"fighting_style", [atk])
		move = ctx.try_replace_with_zmove(atk, def, original_move)
		mk = norm(ctx.move_key(move))
		atk_ab = ctx.get_ai_ability(atk, def, move)
		def_ab = ctx.get_ai_ability(def, atk, predicted)
		if ctx.is_target_ability_ignored(def_ab, atk_ab, move):
			def_ab = A.NONE
		var effect: int = ctx.move_effect(move)
		var split: int = ctx.calc_move_split(move, atk, def)

		if doubles() and def == data.bank_atk_partner:
			return ctx.qv(&"partner_script", original_viability, [atk, data.bank_atk_partner, original_move, data])
		if ctx.qb(&"is_any_max_move", [move]):
			effect = ctx.qi(&"move_effect_for_max_move", [move, atk, def])

		_apply_effect(effect, split)
		if redirected:
			return v

		if split != STATUS:
			_damage_move_increase()
		_unfreeze_bonus()
		return mini(v, AIFlags.MAX_VIABILITY)


	func semi_smart() -> int:
		if AIFlags.has_flag(ctx.thinking.ai_flags, AIFlags.CHECK_GOOD_MOVE):
			return original_viability
		move = ctx.try_replace_with_zmove(atk, def, original_move)
		mk = norm(ctx.move_key(move))

		if doubles() and def == data.bank_atk_partner:
			return ctx.qv(&"partner_script", original_viability, [atk, data.bank_atk_partner, original_move, data])

		match ctx.move_effect(move):
			E.HIT, E.SLEEP, E.YAWN, E.ABSORB, E.DREAM_EATER, E.POISON_HIT, E.BURN_HIT, E.FREEZE_HIT, \
			E.PARALYZE_HIT, E.BAD_POISON_HIT, E.EXPLOSION, E.MIRROR_MOVE, E.ATTACK_UP, E.ATTACK_UP_2, \
			E.ATK_SPATK_UP, E.ATK_ACC_UP, E.SPEED_UP, E.SPEED_UP_2, E.SPECIAL_ATTACK_UP, E.SPECIAL_ATTACK_UP_2, \
			E.MULTI_HIT, E.TRIPLE_KICK, E.DOUBLE_HIT, E.FLINCH_HIT, E.RESTORE_HP, E.MORNING_SUN, E.SWALLOW, \
			E.TOXIC, E.POISON, E.REST, E.CONFUSE, E.PARALYZE, E.CONFUSE_HIT, E.SUBSTITUTE, E.LEECH_SEED, \
			E.SPLASH, E.ENCORE, E.PAIN_SPLIT, E.SNORE, E.SLEEP_TALK, E.DESTINY_BOND, E.NIGHTMARE, E.PROTECT, \
			E.PERISH_SONG, E.ROLLOUT, E.SWAGGER, E.FLATTER, E.FURY_CUTTER, E.ATTRACT, E.BATON_PASS, \
			E.ATTACK_UP_HIT, E.HIGHER_OFFENSES_DEFENSES_UP_HIT, E.BELLY_DRUM, E.SEMI_INVULNERABLE, \
			E.DEFENSE_CURL, E.FAKE_OUT, E.STOCKPILE, E.WILL_O_WISP, E.MEMENTO, E.FOLLOW_ME, E.NATURE_POWER, \
			E.WISH, E.MAGIC_COAT, E.BRICK_BREAK, E.KNOCK_OFF, E.EXTREME_EVOBOOST, E.BULK_UP, E.CALM_MIND, \
			E.DRAGON_DANCE, E.RELIC_SONG, E.DAMAGE_SET_TERRAIN, E.PLEDGE, E.FEINT, E.POLTERGEIST, \
			E.REFLECT, E.LIGHT_SCREEN:
				return positives()

		if split_of(move) != STATUS:
			cls = ctx.qi(&"fighting_style", [atk])
			predicted = ctx.valid_move_prediction(def, atk)
			atk_ab = ctx.get_ai_ability(atk, def, move)
			def_ab = ctx.get_ai_ability(def, atk, predicted)
			_damage_move_increase()
		_unfreeze_bonus()
		return v


	func _unfreeze_bonus() -> void:
		if not FROSTBITE and status(atk, &"FREEZE") and ctx.qb(&"move_unfreezes_user", [move]):
			inc(20 if ctx.is_double_battle() else 10)


	func _redirect(other: MoveData) -> void:
		if other == null or depth >= MAX_REDIRECTS:
			return
		var run: _Run = _Run.new(ctx, atk, def, other, original_viability, data)
		run.depth = depth + 1
		v = run.positives()
		redirected = true


	# ============================================================ small helpers
	func doubles() -> bool:
		return ctx.is_double_battle() and ((ctx.is_alive(data.foe1) and ctx.is_alive(data.foe2)) or ctx.is_alive(data.bank_atk_partner))


	## Assumes CFRU's IS_SINGLE_BATTLE is the negation of the redefined IS_DOUBLE_BATTLE.
	func singles() -> bool:
		return not doubles()


	func inc(amount: int) -> void:
		v = ctx.increase_viability(v, amount)


	func dec(amount: int) -> void:
		v = ctx.decrease_viability(v, amount)


	func status_inc(amount: int) -> void: # INCREASE_STATUS_VIABILITY
		v = ctx.qv(&"increase_status_viability", v, [amount, cls, atk, def, move])


	func stat_inc(stat: int, limit: int, amount: int) -> void: # INCREASE_STAT_VIABILITY
		v = ctx.qv(&"increase_stat_viability", v, [stat, limit, amount, cls, atk, def, move])


	func boost(name: StringName, args: Array) -> void: # the Increase*Viability family
		v = ctx.qv(name, v, args)


	func doubles_damage_to_score(score: int) -> void:
		boost(&"increase_doubles_damage_viability_to_score", [cls, score, atk, def])


	func class_is(name: StringName) -> bool:
		return ctx.qb(name, [cls])


	func effect_of(m: MoveData) -> int:
		return ctx.move_effect(m) if m != null else E.NONE


	func split_of(m: MoveData) -> int:
		return ctx.calc_move_split(m, atk, def) if m != null else PHYSICAL # MOVE_NONE is physical in CFRU


	## Upper-case type name; MOVE_NONE counts as Normal, as in CFRU.
	func type_of(m: MoveData, bank: int) -> StringName:
		return StringName(String(ctx.move_type_special(bank, m)).to_upper()) if m != null else &"NORMAL"


	func base_target(m: MoveData, bank: int) -> int:
		return ctx.base_move_target(m, bank) if m != null else 0


	func atk_item(tag: StringName) -> bool:
		return ctx.item_effect_is(data.atk_item_effect, tag)


	func def_item(tag: StringName) -> bool:
		return ctx.item_effect_is(data.def_item_effect, tag)


	## First tag below that the item effect carries; &"" if none.
	func item_tag(effect_id: int) -> StringName:
		for tag: StringName in [&"choice", &"toxic_orb", &"flame_orb", &"black_sludge", &"iron_ball",
				&"lagging_tail", &"sticky_barb", &"utility_umbrella", &"eject_button", &"assault_vest"]:
			if ctx.item_effect_is(effect_id, tag):
				return tag
		return &""


	func status(bank: int, name: StringName) -> bool:
		var s1: int = ctx.b_status1(bank)
		var s2: int = ctx.b_status2(bank)
		var s3: int = ctx.b_status3(bank)
		match name:
			&"ANY":
				return (s1 & BattleContext.STATUS1_ANY) != 0
			&"FREEZE":
				return (s1 & BattleContext.STATUS1_FREEZE) != 0
			&"PARALYSIS":
				return (s1 & BattleContext.STATUS1_PARALYSIS) != 0
			&"BURN":
				return (s1 & BattleContext.STATUS1_BURN) != 0
			&"PSN_ANY":
				return (s1 & BattleContext.STATUS1_PSN_ANY) != 0
			&"CONFUSION":
				return (s2 & BattleContext.STATUS2_CONFUSION) != 0
			&"INFATUATION":
				return (s2 & BattleContext.STATUS2_INFATUATION) != 0
			&"WRAPPED":
				return (s2 & BattleContext.STATUS2_WRAPPED) != 0
			&"DEFENSE_CURL":
				return (s2 & BattleContext.STATUS2_DEFENSE_CURL) != 0
			&"SUBSTITUTE":
				return (s2 & BattleContext.STATUS2_SUBSTITUTE) != 0
			&"DESTINY_BOND":
				return (s2 & BattleContext.STATUS2_DESTINY_BOND) != 0
			&"LEECHSEED":
				return (s3 & BattleContext.STATUS3_LEECHSEED) != 0
			&"YAWN":
				return (s3 & BattleContext.STATUS3_YAWN) != 0
			&"SEMI_INVULNERABLE":
				return (s3 & BattleContext.STATUS3_SEMI_INVULNERABLE_ANY) != 0
			_:
				push_error("Unknown status: %s" % name)
				return false


	func sleep_turns(bank: int) -> int:
		return ctx.b_status1(bank) & BattleContext.STATUS1_SLEEP


	func attacker_asleep() -> bool:
		return sleep_turns(atk) > 1


	func of_type(bank: int, type_name: StringName) -> bool:
		return ctx.is_of_type(bank, StringName(String(type_name).to_lower()))


	## "QUIVERDANCE", "quiver_dance" and "Quiver Dance" all compare equal.
	func norm(key: StringName) -> StringName:
		return StringName(String(key).to_upper().replace("_", "").replace(" ", "").replace("-", ""))


	func has_move(key: StringName, bank: int) -> bool:
		for i: int in BattleContext.MAX_MOVES:
			var m: MoveData = ctx.move_at(bank, i)
			if m != null and norm(ctx.move_key(m)) == key:
				return true
		return false


	func has_effect(effect: int, bank: int) -> bool:
		return ctx.moveset_has_effect(effect, bank)


	func has_usable(key: StringName, bank: int) -> bool:
		return ctx.qb(&"move_in_moveset_and_usable", [key, bank])


	func damaging_type(bank: int, type_name: StringName) -> bool:
		return ctx.qb(&"damaging_move_type_in_moveset", [bank, type_name])


	func has_type_move(bank: int, type_name: StringName) -> bool:
		return ctx.qb(&"move_type_in_moveset", [bank, type_name])


	func stage(bank: int, stat: int) -> int:
		return ctx.b_stat_stage(bank, stat)


	func contrary() -> bool:
		return atk_ab == A.CONTRARY


	func sec_chance() -> int:
		return ctx.calc_secondary_effect_chance(atk, move, atk_ab)


	func sub_blocks() -> bool:
		return ctx.move_blocked_by_substitute(move, atk, def)


	func hits_first() -> bool:
		return ctx.move_would_hit_first(move, atk, def)


	func foe_ko() -> bool:
		return ctx.can_knock_out(def, atk)


	func has_priority() -> bool:
		return ctx.move_priority(atk, move) > 0


	func max_hp(bank: int) -> bool:
		return ctx.b_hp(bank) == ctx.b_max_hp(bank)


	func z_ready(check_used: bool = true) -> bool:
		if not ctx.qb(&"is_type_z_crystal", [data.atk_item, move]) or ctx.qb(&"is_mega_z_banned", []):
			return false
		return not check_used or not ctx.qb(&"z_move_used", [atk])


	func good_raise(name: StringName, amount: int) -> bool:
		return ctx.qb(name, [atk, def, amount])


	func good_attack(amount: int) -> bool:
		return good_raise(&"good_idea_to_raise_attack", amount)


	func good_sp_atk(amount: int) -> bool:
		return good_raise(&"good_idea_to_raise_sp_attack", amount)


	func good_sp_def(amount: int) -> bool:
		return good_raise(&"good_idea_to_raise_sp_defense", amount)


	func good_defense(amount: int) -> int: # 0 = no, 1 = vs physical, other = Body Press
		return ctx.qi(&"good_idea_to_raise_defense", [atk, def, amount])


	func good_speed(amount: int) -> bool:
		return ctx.qb(&"good_idea_to_raise_speed", [atk, def, amount, data.atk_speed, data.def_speed])


	func good_accuracy(amount: int) -> bool:
		return good_raise(&"good_idea_to_raise_accuracy", amount)


	func good_evasion(amount: int) -> bool:
		return good_raise(&"good_idea_to_raise_evasion", amount)


	func real_physical() -> bool:
		return ctx.real_physical_move_in_moveset(atk)


	func special_moves() -> bool:
		return ctx.special_move_in_moveset(atk)


	func phaze_predicted() -> bool:
		return ctx.qb(&"is_prediction_phazing_move", [def, atk])


	func should_phaze() -> bool:
		return ctx.qb(&"should_phaze", [atk, def, move, cls])


	# ============================================================ shared goto targets
	func attack_plus() -> void:
		stat_inc(S.ATK, 8, 2)


	func defense_plus(def_ret: int) -> void:
		if def_ret == 1:
			stat_inc(S.ATK, 10, 2) # sic: CFRU passes STAT_STAGE_ATK here
		else:
			stat_inc(S.DEF, 8, 1)


	func defense_plus_full() -> void:
		if not contrary():
			var r: int = good_defense(1)
			if r != 0:
				defense_plus(r)


	func sp_attack_plus() -> void:
		stat_inc(S.SPATK, 8, 2)


	func sp_defense_plus() -> void:
		stat_inc(S.SPDEF, 10, 1)


	func sp_defense_plus_full() -> void:
		if not contrary() and good_sp_def(1):
			sp_defense_plus()


	func speed_plus() -> void:
		stat_inc(S.SPEED, 8, 3)


	func speed_plus_full() -> void:
		if not contrary() and good_speed(1):
			speed_plus()


	func accuracy_plus() -> void:
		stat_inc(S.ACC, ST_MAX, 2)


	func evasion_plus() -> void:
		stat_inc(S.EVASION, ST_MAX, 4)


	func work_up() -> void:
		if real_physical() and good_attack(1):
			attack_plus()
		elif special_moves() and good_sp_atk(1):
			sp_attack_plus()


	func cosmic_power() -> void:
		var r: int = good_defense(1)
		if r != 0:
			defense_plus(r)
		elif good_sp_def(1):
			sp_defense_plus()


	func lower(name: StringName, amount: int) -> void:
		if ctx.qb(name, [def, atk, move]):
			status_inc(amount)


	func attack_minus() -> void:
		lower(&"good_idea_to_lower_attack", 1)


	func defense_minus() -> void:
		lower(&"good_idea_to_lower_defense", 1)


	func sp_atk_minus() -> void:
		lower(&"good_idea_to_lower_sp_atk", 1)


	func sp_def_minus() -> void:
		lower(&"good_idea_to_lower_sp_def", 1)


	func accuracy_minus() -> void:
		lower(&"good_idea_to_lower_accuracy", 1)


	func evasion_minus() -> void:
		lower(&"good_idea_to_lower_evasion", 2)


	func good_lower_speed(amount: int) -> bool:
		return ctx.qb(&"good_idea_to_lower_speed", [def, atk, move, amount])


	func speed_minus() -> void:
		if singles():
			if good_lower_speed(1):
				inc(3)
		elif not ctx.ability_has_tag(def_ab, &"clear_body") and def_ab != A.CONTRARY \
				and ctx.ai_stat_can_fall(def, S.SPEED):
			ctx.qa(&"increase_viability_for_speed_control", self, [cls, atk, def])


	func stat_down_hit_check() -> bool:
		return singles() and not class_is(&"is_class_damager") and sec_chance() >= 50 and not sub_blocks()


	func sp_def_down_hit() -> void:
		if stat_down_hit_check():
			sp_def_minus()


	func sleep_checks() -> void:
		boost(&"increase_sleep_viability", [cls, atk, def, move])


	func drain_check() -> void:
		if ctx.qb(&"should_recover", [atk, def, move]):
			if class_is(&"is_class_stall"):
				status_inc(2)
			elif class_is(&"is_class_doubles_trick_room_setup"):
				inc(16)
			elif singles():
				inc(3)
			else:
				doubles_damage_to_score(5)


	func recover() -> void:
		if ctx.qb(&"should_recover", [atk, def, move]):
			recover_increase()
		elif mk == &"JUNGLEHEALING" or mk == &"LUNARBLESSING":
			refresh()


	func recover_increase() -> void:
		if class_is(&"is_class_stall") or class_is(&"is_class_phazer"):
			inc(8)
		elif class_is(&"is_class_doubles_trick_room_setup"):
			inc(16)
		else:
			status_inc(3)


	func poison_checks() -> void:
		if ctx.qb(&"bad_idea_to_poison", [def, atk]):
			return
		if has_move(&"VENOSHOCK", atk) or has_move(&"BARBBARRAGE", atk) or has_effect(E.VENOM_DRENCH, atk) \
				or (atk_ab == A.MERCILESS and not ctx.qb(&"species_has_drill_beak", [atk])):
			status_inc(2)
		elif _double_damage_status() and has_effect(E.WILL_O_WISP, atk) \
				and (not ctx.qb(&"physical_move_in_moveset", [def]) or ctx.qb(&"bad_idea_to_burn", [def, atk]) or def_ab == A.FLASH_FIRE):
			status_inc(2)
		else:
			status_inc(1)


	func _double_damage_status() -> bool:
		return ctx.qb(&"double_damage_with_status_move_that_affects", [atk, def]) \
				or (doubles() and ctx.qb(&"double_damage_with_status_move_that_affects", [data.bank_atk_partner, def]))


	func burn_checks() -> void:
		if ctx.qb(&"bad_idea_to_burn", [def, atk]):
			return
		if (class_is(&"is_class_doubles_utility") or class_is(&"is_class_doubles_team_support")) \
				and ctx.qb(&"physical_move_in_moveset", [def]):
			inc(11)
		elif predicted != null and ctx.calc_move_split(predicted, def, atk) == PHYSICAL and ctx.move_knocks_out_x_hits(predicted, def, atk, 1):
			status_inc(3)
		elif _double_damage_status() or has_move(&"INFERNALPARADE", atk) or ctx.qb(&"physical_move_in_moveset", [def]):
			status_inc(2)
		else:
			status_inc(1)


	func freeze_checks() -> void:
		if not FROSTBITE:
			boost(&"increase_freeze_viability", [cls, atk, def])
			return
		if ctx.qb(&"bad_idea_to_freeze", [def, atk]):
			return
		if (class_is(&"is_class_doubles_utility") or class_is(&"is_class_doubles_team_support")) \
				and ctx.special_move_in_moveset(def):
			inc(11)
		elif predicted != null and ctx.calc_move_split(predicted, def, atk) == SPECIAL and ctx.move_knocks_out_x_hits(predicted, def, atk, 1):
			status_inc(3)
		elif _double_damage_status() or has_move(&"BITTERMALICE", atk) or ctx.special_move_in_moveset(def):
			status_inc(2)
		else:
			status_inc(1)


	func paralyze_checks() -> void:
		if ctx.qb(&"bad_idea_to_paralyze", [def, atk]):
			return
		if ctx.qa(&"increase_viability_for_speed_control", self, [cls, atk, def]):
			return
		if (data.def_speed >= data.atk_speed and data.def_speed / 2 < data.atk_speed) \
				or _double_damage_status() \
				or ctx.qb(&"flinching_move_in_moveset", [atk]) \
				or status(def, &"INFATUATION") \
				or status(def, &"CONFUSION"):
			status_inc(2)
		else:
			status_inc(1)


	func confuse_check() -> void:
		if not ctx.can_be_confused(def):
			return
		if ctx.has_battle_type(BattleContext.BATTLE_FRONTIER) and (def_item(&"cure_confusion") or def_item(&"cure_status")):
			return
		if status(def, &"PARALYSIS") or status(def, &"INFATUATION") \
				or (atk_ab == A.SERENE_GRACE and ctx.qb(&"flinching_move_in_moveset", [atk])):
			status_inc(2)
		else:
			status_inc(1)


	func flinch_checks() -> void:
		if not ctx.qb(&"can_be_flinched", [def, atk, def_ab, move]):
			return
		if atk_ab == A.SERENE_GRACE or status(def, &"PARALYSIS") or status(def, &"INFATUATION") or status(def, &"CONFUSION"):
			if ctx.qb(&"is_useful_to_flinch", [def]) and (sec_chance() >= 60 or not ctx.can_2hko(atk, def)):
				status_inc(3)


	func trap_checks() -> void:
		if has_move(&"RAPIDSPIN", def) or of_type(def, &"GHOST") or status(def, &"WRAPPED"):
			return
		if ctx.qb(&"should_trap", [atk, def, move, cls]):
			inc(7)


	func refresh() -> void:
		if mk == &"PSYCHOSHIFT":
			if status(atk, &"PSN_ANY"):
				poison_checks()
			elif status(atk, &"BURN"):
				burn_checks()
			elif status(atk, &"PARALYSIS"):
				paralyze_checks()
			elif FROSTBITE and status(atk, &"FREEZE"):
				freeze_checks()
			elif attacker_asleep():
				sleep_checks()
		elif status(atk, &"ANY"):
			status_inc(3)


	func pivot_check() -> void:
		if singles():
			var pivot: StringName = ctx.qn(&"should_pivot", [atk, def, move, cls])
			if pivot == &"PIVOT" or pivot == &"PIVOT_IMMEDIATELY":
				boost(&"increase_pivot_viability", [cls, atk, def, pivot])
			elif pivot == &"DONT_PIVOT":
				if ctx.is_strongest_move(move, atk, def):
					ctx.recalc_strongest_move_ignoring(atk, def, move)
				dec(9)
			elif ctx.wish_counter[atk] > 0 and ctx.qb(&"should_use_wish_aromatherapy", [atk, def, &"WISH", cls]):
				inc(7)
		else:
			if not ctx.qb(&"has_mon_to_switch_to", [atk]):
				return
			if ctx.qi(&"next_switch_in_ability", [atk]) == A.INTIMIDATE and ctx.qb(&"move_split_on_team", [def, PHYSICAL]):
				if class_is(&"is_class_doubles_utility"):
					inc(16)
				elif class_is(&"is_class_doubles_all_out_attacker"):
					inc(18)


	func omniboost() -> void:
		if contrary():
			return
		var old: int = v
		if real_physical() and stage(atk, S.ATK) < 7 and good_attack(1):
			stat_inc(ST_ALL, 7, 3)
			if v != old:
				return
		if special_moves() and stage(atk, S.SPATK) < 7 and good_sp_atk(1):
			stat_inc(ST_ALL, 7, 3)
			if v != old:
				return
		if stage(atk, S.SPEED) < 7 and good_speed(1):
			stat_inc(ST_ALL, 7, 3)


	## Weather moves: shared tail for Tailwind-style setup, else team support / status.
	func weather_setup_by_speed(speed_ability: int) -> bool:
		if class_is(&"is_class_doubles_setup_attacker") and z_ready() and not contrary():
			boost(&"increase_tailwind_viability", [cls, atk, def])
			return true
		if class_is(&"is_class_doubles_setup_attacker") and atk_ab == speed_ability:
			boost(&"increase_tailwind_viability", [cls, atk, def])
			return true
		return false


	func weather_support() -> void:
		if class_is(&"is_class_doubles_team_support"):
			inc(17)
		else:
			status_inc(2)


	## Phase 2's ProtectChoice has no "protect from allies" value, so both positive choices mean "from foes".
	func protect_checks(protect_move: MoveData) -> void:
		if ctx.should_protect(atk, def, protect_move) != BattleContext.ProtectChoice.DONT_PROTECT:
			boost(&"increase_foe_protection_viability", [cls, atk, def])


	## Guard moves: in singles treat as Protect (the hook receives the guard move itself), in doubles protect the team.
	func guard_move() -> void:
		if singles():
			protect_checks(move)
		else:
			boost(&"increase_team_protection_viability", [cls])


	# ============================================================ effect switch
	func _apply_effect(effect: int, split: int) -> void:
		match effect:
			E.HIT:
				pass
			E.SLEEP, E.YAWN:
				sleep_checks()
			E.ABSORB, E.DREAM_EATER:
				drain_check()
			E.PARALYZE_HIT:
				if sec_chance() >= 75 and not sub_blocks():
					paralyze_checks()
			E.BURN_HIT:
				if sec_chance() >= 75 and not sub_blocks():
					burn_checks()
			E.POISON_HIT, E.BAD_POISON_HIT:
				if sec_chance() >= 75 and not sub_blocks():
					poison_checks()
			E.FREEZE_HIT:
				if sec_chance() >= 75 and not sub_blocks():
					freeze_checks()
			E.EXPLOSION:
				_explosion()
			E.MIRROR_MOVE:
				_mirror_move()
			E.ATTACK_UP:
				if not contrary() and good_attack(1):
					attack_plus()
			E.ATTACK_UP_2:
				if not contrary() and good_attack(2):
					attack_plus()
			E.DEFENSE_UP:
				defense_plus_full()
			E.DEFENSE_UP_2:
				if not contrary():
					var r2: int = good_defense(2)
					if r2 != 0:
						defense_plus(r2)
			E.SPECIAL_ATTACK_UP:
				if not contrary() and good_sp_atk(1):
					sp_attack_plus()
			E.SPECIAL_ATTACK_UP_2:
				if not contrary() and good_sp_atk(2):
					sp_attack_plus()
			E.SPECIAL_DEFENSE_UP:
				sp_defense_plus_full()
			E.SPECIAL_DEFENSE_UP_2:
				if not contrary() and good_sp_def(2):
					sp_defense_plus()
			E.SPEED_UP:
				speed_plus_full()
			E.SPEED_UP_2:
				if not contrary() and good_speed(2):
					speed_plus()
			E.ACCURACY_UP:
				if not contrary() and good_accuracy(1):
					accuracy_plus()
			E.ACCURACY_UP_2:
				if not contrary() and good_accuracy(2):
					accuracy_plus()
			E.EVASION_UP:
				if mk == &"ACUPRESSURE":
					if def != data.bank_atk_partner and ctx.thinking.sim_rng[1] < 25 and not contrary() \
							and not ctx.qb(&"bad_idea_to_raise_stat", [atk, def, true]):
						stat_inc(ST_ALL, ST_MAX, 2)
				elif not contrary() and good_evasion(1):
					evasion_plus()
			E.EVASION_UP_2, E.MINIMIZE:
				if not contrary() and good_evasion(2):
					evasion_plus()
			E.ATK_SPATK_UP:
				if not contrary():
					work_up()
			E.ATK_ACC_UP:
				if not contrary():
					if real_physical() and good_attack(1):
						attack_plus()
					elif good_accuracy(1):
						accuracy_plus()
			E.DEF_SPD_UP:
				if not contrary():
					if good_speed(2):
						evasion_plus() # sic
					else:
						var r3: int = good_defense(1)
						if r3 != 0:
							defense_plus(r3)
			E.COSMIC_POWER:
				if not contrary():
					cosmic_power()
			E.BULK_UP:
				if not contrary():
					var amount: int = 2 if mk == &"VICTORYDANCE" else 1
					if real_physical() and good_attack(amount):
						attack_plus()
					elif good_defense(1) != 0:
						stat_inc(S.DEF, 8, 1)
			E.CALM_MIND:
				_calm_mind()
			E.DRAGON_DANCE:
				_dragon_dance()
			E.EXTREME_EVOBOOST:
				_evoboost()
			E.DEFENSE_CURL:
				if has_effect(E.ROLLOUT, atk) and not status(atk, &"DEFENSE_CURL"):
					stat_inc(S.DEF, ST_MAX, 5)
				else:
					defense_plus_full()
			E.CHARGE:
				if ctx.qb(&"damaging_move_type_in_moveset_that_affects", [atk, def, &"ELECTRIC"]):
					status_inc(2)
				else:
					sp_defense_plus_full()
			E.STOCKPILE:
				if has_effect(E.SWALLOW, atk) or has_effect(E.SPIT_UP, atk):
					status_inc(2)
				elif not contrary():
					cosmic_power()
			E.ATTACK_DOWN, E.ATTACK_DOWN_2:
				attack_minus()
			E.DEFENSE_DOWN, E.DEFENSE_DOWN_2:
				defense_minus()
			E.SPEED_DOWN:
				if good_lower_speed(1):
					status_inc(2)
			E.SPEED_DOWN_2:
				if good_lower_speed(2):
					status_inc(2)
			E.SPECIAL_ATTACK_DOWN, E.SPECIAL_ATTACK_DOWN_2:
				sp_atk_minus()
			E.SPECIAL_DEFENSE_DOWN, E.SPECIAL_DEFENSE_DOWN_2:
				sp_def_minus()
			E.ACCURACY_DOWN, E.ACCURACY_DOWN_2:
				accuracy_minus()
			E.EVASION_DOWN, E.EVASION_DOWN_2:
				evasion_minus()
			E.PLAY_NICE:
				if ctx.qb(&"good_idea_to_lower_attack", [def, atk, move]) or ctx.qb(&"good_idea_to_lower_sp_atk", [def, atk, move]):
					status_inc(1)
			E.VENOM_DRENCH:
				if ctx.qb(&"good_idea_to_lower_attack", [def, atk, move]) or ctx.qb(&"good_idea_to_lower_sp_atk", [def, atk, move]) \
						or good_lower_speed(1):
					status_inc(1)
			E.TICKLE:
				if ctx.qb(&"good_idea_to_lower_attack", [def, atk, move]) or ctx.qb(&"good_idea_to_lower_defense", [def, atk, move]):
					status_inc(1)
			E.HAZE:
				if should_phaze():
					if class_is(&"is_class_doubles_phazer"):
						inc(15)
					elif class_is(&"is_class_phazer"):
						inc(8)
					elif class_is(&"is_class_doubles_setup_attacker"):
						inc(12)
					else:
						status_inc(2)
				elif ctx.qi(&"count_useful_debuffs", [atk]) > 0:
					status_inc(1)
			E.ROAR:
				if not sub_blocks() and should_phaze():
					if class_is(&"is_class_doubles_phazer"):
						inc(16)
					elif class_is(&"is_class_phazer"):
						inc(1 if foe_ko() and ctx.qi(&"base_priority", [move]) < 0 else 8)
					else:
						status_inc(2)
			E.MULTI_HIT, E.TRIPLE_KICK, E.DOUBLE_HIT:
				var strongest_effect: int = effect_of(ctx.get_strongest_move(atk, def))
				if singles() and class_is(&"is_class_sweeper") and not ctx.is_strongest_move(move, atk, def) \
						and strongest_effect != E.MULTI_HIT and strongest_effect != E.TRIPLE_KICK and strongest_effect != E.DOUBLE_HIT \
						and (sub_blocks() or atk_item(&"flinch")):
					inc(3)
				elif mk == &"SCALESHOT":
					speed_plus_full()
			E.CONVERSION:
				if mk != &"REFLECTTYPE" and not of_type(atk, type_of(ctx.move_at(atk, 0), atk)) and class_is(&"is_class_sweeper"):
					status_inc(1)
			E.FLINCH_HIT:
				flinch_checks()
			E.RESTORE_HP, E.MORNING_SUN, E.SWALLOW:
				recover()
			E.TOXIC, E.POISON:
				poison_checks()
			E.REST:
				_rest()
			E.TRAP:
				trap_checks()
			E.MIST:
				if singles():
					if class_is(&"is_class_screener"):
						inc(6)
				elif class_is(&"is_class_doubles_team_support") and ctx.qi(&"viable_mon_count", [def]) > 1:
					inc(8)
			E.FOCUS_ENERGY:
				status_inc(2 if atk_ab == A.SUPER_LUCK or atk_ab == A.SNIPER or atk_item(&"scope_lens") else 1)
			E.CONFUSE:
				confuse_check()
			E.REFLECT, E.LIGHT_SCREEN:
				if ctx.qb(&"should_set_up_screens", [atk, def, move]):
					if class_is(&"is_class_screener"):
						inc(8 if mk in [&"AURORAVEIL", &"GMAXRESONANCEP", &"GMAXRESONANCES"] else 7)
					elif class_is(&"is_class_doubles_team_support"):
						inc(15)
					else:
						status_inc(2)
			E.PARALYZE:
				paralyze_checks()
			E.ATTACK_DOWN_HIT:
				if stat_down_hit_check():
					attack_minus()
			E.DEFENSE_DOWN_HIT:
				if stat_down_hit_check():
					defense_minus()
			E.SPEED_DOWN_HIT:
				if sec_chance() >= 50 and not sub_blocks():
					speed_minus()
			E.SPECIAL_ATTACK_DOWN_HIT:
				if stat_down_hit_check():
					sp_atk_minus()
			E.SPECIAL_DEFENSE_DOWN_HIT, E.SPECIAL_DEFENSE_DOWN_2_HIT:
				sp_def_down_hit()
			E.ACCURACY_DOWN_HIT:
				if stat_down_hit_check():
					accuracy_minus()
			E.EVASION_DOWN_HIT:
				if stat_down_hit_check():
					evasion_minus()
			E.CONFUSE_HIT:
				if sec_chance() >= 75 and not sub_blocks() and ctx.move_will_hit(move, atk, def):
					confuse_check()
			E.SUBSTITUTE:
				boost(&"increase_substitute_viability", [cls, atk, def])
			E.MIMIC:
				_mimic()
			E.LEECH_SEED:
				if not (of_type(def, &"GRASS") or status(def, &"LEECHSEED") or has_move(&"RAPIDSPIN", def) \
						or def_ab == A.LIQUID_OOZE or def_ab == A.MAGIC_GUARD):
					status_inc(3)
			E.SPLASH:
				if z_ready():
					inc(9)
			E.TELEPORT:
				if ctx.is_trainer_battle() or ctx.side(atk) == BattleContext.SIDE_PLAYER:
					pivot_check()
			E.DISABLE:
				if ctx.disable_timer[def] == 0 and not def_item(&"cure_attract"):
					if hits_first():
						var last_d: MoveData = ctx.last_used_moves[def]
						if last_d != null:
							if last_d == predicted:
								status_inc(3)
							elif ctx.move_knocks_out_x_hits(last_d, def, atk, 1):
								status_inc(2)
					elif predicted != null and split_of(predicted) == STATUS:
						status_inc(1)
			E.ENCORE:
				if ctx.encore_timer[def] == 0 and not def_item(&"cure_attract"):
					if hits_first():
						var last_e: MoveData = ctx.last_used_moves[def]
						if last_e != null and (split_of(last_e) == STATUS or (ctx.ai_special_type_calc(last_e, def, atk) & BattleContext.RESULT_DOESNT_AFFECT_FOE) != 0):
							status_inc(3)
					elif predicted != null and split_of(predicted) == STATUS:
						status_inc(3)
			E.PAIN_SPLIT:
				if (ctx.b_hp(atk) + ctx.b_hp(def)) / 2 > (ctx.b_hp(atk) * 12) / 10:
					drain_check()
			E.SNORE, E.SLEEP_TALK:
				if attacker_asleep():
					inc(10)
			E.LOCK_ON:
				if mk == &"LASERFOCUS":
					if ctx.can_knock_out(atk, def):
						return
					if data.atk_speed > data.def_speed:
						if foe_ko():
							return
					elif ctx.can_2hko(def, atk):
						return
					status_inc(1)
				elif ctx.qb(&"ohko_move_in_moveset_that_affects", [atk, def, data]):
					status_inc(2)
			E.SPEED_UP_1_HIT:
				if sec_chance() >= 75:
					speed_plus_full()
			E.DESTINY_BOND:
				if foe_ko() if hits_first() else ctx.can_2hko(def, atk):
					status_inc(3)
			E.SPITE:
				var slot: int = ctx.find_move_slot(predicted, def)
				if hits_first() and predicted != null and slot < BattleContext.MAX_MOVES and ctx.b_pp(def, slot) <= 4:
					status_inc(3)
			E.HEAL_BELL:
				if ctx.qb(&"should_use_wish_aromatherapy", [atk, def, mk, cls]):
					inc(7)
			E.THIEF:
				_thief()
			E.MEAN_LOOK:
				if not ctx.is_trapped(def, true):
					trap_checks()
			E.NIGHTMARE:
				if def_ab != A.MAGIC_GUARD and (def_ab == A.COMATOSE or sleep_turns(def) > 1):
					status_inc(3)
			E.CURSE:
				_curse()
			E.PROTECT:
				_protect()
			E.SPIKES:
				_entry_hazards()
			E.FORESIGHT:
				if mk == &"MIRACLEEYE":
					if stage(def, S.EVASION) > 6 or (of_type(def, &"DARK") and damaging_type(atk, &"PSYCHIC")):
						status_inc(2)
				elif atk_ab != A.SCRAPPY:
					if stage(def, S.EVASION) > 6 \
							or (of_type(def, &"GHOST") and (damaging_type(atk, &"NORMAL") or damaging_type(atk, &"FIGHTING"))):
						status_inc(2)
			E.PERISH_SONG:
				if ctx.is_trapped(def, true):
					status_inc(3)
			E.SANDSTORM:
				if weather_setup_by_speed(A.SAND_RUSH):
					return
				if atk_ab in [A.SAND_VEIL, A.SAND_RUSH, A.SAND_FORCE, A.OVERCOAT, A.MAGIC_GUARD] \
						or atk_item(&"safety_goggles") or of_type(atk, &"ROCK") or of_type(atk, &"STEEL") \
						or of_type(atk, &"GROUND") or has_move(&"SHOREUP", atk) or has_move(&"WEATHERBALL", atk) \
						or atk_item(&"smooth_rock"):
					weather_support()
			E.ROLLOUT:
				if class_is(&"is_class_sweeper") and status(atk, &"DEFENSE_CURL"):
					inc(8)
			E.SWAGGER:
				if has_move(&"FOULPLAY", atk) or has_effect(E.PSYCH_UP, atk):
					status_inc(2)
				else:
					confuse_check()
			E.FLATTER:
				if has_effect(E.PSYCH_UP, atk):
					status_inc(2)
				else:
					confuse_check()
			E.FURY_CUTTER:
				if singles() and class_is(&"is_class_sweeper") and atk_item(&"metronome"):
					inc(3)
			E.ATTRACT:
				if singles() and ctx.qb(&"will_faint_from_secondary_damage", [def]) and not hits_first():
					return
				if status(def, &"ANY") or status(def, &"CONFUSION") or ctx.is_trapped(def, true):
					status_inc(2)
				else:
					status_inc(1)
			E.SAFEGUARD:
				if singles():
					if class_is(&"is_class_team_support") and (not ctx.terrain == BattleContext.TERRAIN_MISTY or not ctx.is_grounded(atk)):
						status_inc(1)
				elif class_is(&"is_class_doubles_team_support") and ctx.qi(&"viable_mon_count", [def]) > 1:
					inc(8)
			E.BATON_PASS:
				match mk:
					&"UTURN", &"VOLTSWITCH", &"FLIPTURN", &"PARTINGSHOT":
						pivot_check()
					&"BATONPASS":
						if class_is(&"is_class_baton_pass"):
							inc(3)
			E.PURSUIT:
				if class_is(&"is_class_sweeper"):
					if ctx.is_predicted_to_switch(def, atk) \
							or (ctx.qb(&"is_predicted_to_use_pursuitable_move", [def, atk]) and not hits_first()):
						inc(3)
			E.RAPID_SPIN:
				_rapid_spin()
			E.RAIN_DANCE:
				if weather_setup_by_speed(A.SWIFT_SWIM):
					return
				if not ctx.item_effect_ignores_sun_and_rain(data.atk_item_effect) \
						and (atk_ab in [A.SWIFT_SWIM, A.FORECAST, A.HYDRATION, A.RAIN_DISH, A.DRY_SKIN] \
						or has_effect(E.THUNDER, atk) or has_effect(E.MORNING_SUN, def) or has_move(&"WEATHERBALL", atk) \
						or has_type_move(atk, &"WATER") or has_type_move(def, &"FIRE") or atk_item(&"damp_rock")):
					weather_support()
			E.SUNNY_DAY:
				if weather_setup_by_speed(A.CHLOROPHYLL):
					return
				if not ctx.item_effect_ignores_sun_and_rain(data.atk_item_effect) \
						and (atk_ab in [A.CHLOROPHYLL, A.FLOWER_GIFT, A.FORECAST, A.LEAF_GUARD, A.SOLAR_POWER, A.HARVEST] \
						or has_effect(E.SOLARBEAM, atk) or has_effect(E.MORNING_SUN, atk) or has_effect(E.THUNDER, def) \
						or has_move(&"WEATHERBALL", atk) or has_move(&"GROWTH", atk) or has_type_move(atk, &"FIRE") \
						or has_type_move(def, &"WATER") or atk_item(&"heat_rock")):
					weather_support()
			E.ATTACK_UP_HIT:
				_attack_up_hit()
			E.HIGHER_OFFENSES_DEFENSES_UP_HIT:
				if not contrary() and sec_chance() >= 75:
					if ctx.qb(&"are_defenses_higher_than_offenses", [atk]):
						cosmic_power()
					else:
						work_up()
			E.BELLY_DRUM:
				if not contrary() and real_physical() and not ctx.qb(&"bad_idea_to_raise_stat", [atk, def, true]):
					if z_ready(false):
						stat_inc(S.ATK, ST_MAX, 5)
					else:
						stat_inc(S.ATK, 8, 2)
			E.PSYCH_UP:
				if mk != &"SPECTRALTHIEF":
					boost(&"increase_psych_up_viability", [cls, atk, def])
				elif not contrary():
					var higher: bool = false
					for i: int in range(S.ATK, S.EVASION + 1):
						if stage(def, i) >= 8:
							higher = true
							break
					if higher:
						if class_is(&"is_class_damager"):
							stat_inc(ST_ANY, ST_MAX, 3)
						else:
							inc(3)
			E.SEMI_INVULNERABLE:
				if singles() and class_is(&"is_class_sweeper"):
					if hits_first():
						if effect_of(predicted) == E.EXPLOSION or effect_of(predicted) == E.PROTECT:
							inc(3)
					elif effect_of(predicted) == E.SEMI_INVULNERABLE and not status(def, &"SEMI_INVULNERABLE"):
						inc(3)
			E.FAKE_OUT:
				if mk == &"FAKEOUT" and ctx.qb(&"should_use_fake_out", [atk, def, def_ab]):
					boost(&"increase_fake_out_viability", [cls, atk, def, move])
			E.HAIL:
				_hail()
			E.TORMENT:
				status_inc(2 if ctx.is_choice_item_effect_or_ability(data.def_item_effect, def_ab) else 0)
			E.WILL_O_WISP:
				burn_checks()
			E.MEMENTO:
				if mk == &"MEMENTO":
					dec(5)
			E.FOLLOW_ME:
				if doubles() and mk != &"SPOTLIGHT" and not ctx.is_incapacitated(def) \
						and (mk != &"RAGEPOWDER" or ctx.is_affected_by_powder(def)) \
						and ctx.is_alive(data.bank_atk_partner):
					if split_of(ctx.valid_move_prediction(def, data.bank_atk_partner)) != STATUS:
						if class_is(&"is_class_doubles_utility"):
							inc(16)
						else:
							status_inc(3)
			E.NATURE_POWER:
				_redirect(ctx.qm(&"nature_power_move", []))
			E.TAUNT:
				_taunt()
			E.TRICK:
				_trick()
			E.ROLE_PLAY:
				pass # unimplemented in CFRU
			E.WISH:
				if ctx.qb(&"should_use_wish_aromatherapy", [atk, def, mk, cls]):
					inc(8)
				else:
					recover()
			E.INGRAIN:
				status_inc(2 if atk_item(&"big_root") else 1)
			E.SUPERPOWER:
				if not contrary():
					if atk_item(&"eject_pack"):
						pivot_check()
				elif (mk == &"HAMMERARM" or mk == &"ICEHAMMER") and good_speed(1):
					speed_plus()
				elif mk == &"SUPERPOWER" and good_attack(1):
					attack_plus()
			E.OVERHEAT:
				if contrary() and good_sp_atk(2):
					sp_attack_plus()
			E.MAGIC_COAT:
				var coatable: int = BattleContext.TARGET_OPPONENTS_FIELD | BattleContext.TARGET_BOTH
				# TARGET_SELECTED is 0, as in CFRU, so it contributes nothing to the mask.
				if split_of(predicted) == STATUS and (base_target(predicted, def) & coatable) != 0:
					status_inc(3)
			E.RECYCLE:
				if ctx.qi(&"saved_consumed_item", [atk]) != 0 and data.atk_item == 0:
					status_inc(1)
			E.BRICK_BREAK:
				if ctx.has_battle_type(BattleContext.BATTLE_RAID) and ctx.side(atk) == BattleContext.SIDE_PLAYER \
						and ctx.raid_shields[BattleContext.BANK_RAID_BOSS] >= 2 and not sub_blocks() \
						and not (ctx.ai_special_type_calc(move, atk, def) & BattleContext.RESULT_DOESNT_AFFECT_FOE) != 0:
					inc(18)
				elif (ctx.side_status(ctx.side(def)) & SCREENS) != 0 or ctx.aurora_veil_timer[ctx.side(def)] > 0:
					if class_is(&"is_class_sweeper"):
						inc(3)
					else:
						status_inc(2)
			E.KNOCK_OFF:
				if not (def_item(&"iron_ball") or def_item(&"lagging_tail") or def_item(&"sticky_barb")) \
						and ctx.qb(&"can_knock_off_item", [def]) and not has_effect(E.POLTERGEIST, atk):
					if mk == &"CORROSIVEGAS":
						status_inc(2)
					elif not ctx.qb(&"can_knock_out_without_move", [move, atk, def, true]):
						inc(3)
			E.SKILL_SWAP:
				var def_rating: int = ctx.qi(&"ability_rating", [def_ab])
				var atk_rating: int = ctx.qi(&"ability_rating", [atk_ab])
				match mk:
					&"WORRYSEED", &"GASTROACID", &"SIMPLEBEAM":
						if def_rating >= 5:
							status_inc(2)
					&"ENTRAINMENT":
						if (def_rating >= 5 or atk_rating <= 0) and def_ab != atk_ab and not ctx.qb(&"is_ability_suppressed", [def]):
							status_inc(2)
					&"SKILLSWAP":
						if def_rating > atk_rating:
							status_inc(1)
			E.IMPRISON:
				status_inc(3 if predicted != null and ctx.moveset_has_move(predicted, atk) else 1)
			E.REFRESH:
				refresh()
			E.GRUDGE:
				pass
			E.SNATCH:
				if predicted != null and ctx.qb(&"is_snatch_affected", [predicted]):
					status_inc(3)
			E.SECRET_POWER:
				_secret_power()
			E.SPRINGTIDE_STORM:
				if ctx.qb(&"is_springtide_storm_sp_def_down", [atk]):
					sp_def_down_hit()
				else:
					omniboost()
			E.MUD_SPORT:
				if damaging_type(def, &"ELECTRIC") and not damaging_type(atk, &"ELECTRIC"):
					status_inc(1)
			E.WATER_SPORT:
				if damaging_type(def, &"FIRE") and not damaging_type(atk, &"FIRE"):
					status_inc(1)
			E.STAT_SWAP_SPLIT:
				_stat_swap_split()
			E.EAT_BERRY:
				if not status(def, &"SUBSTITUTE") and def_ab != A.STICKY_HOLD:
					match mk:
						&"BUGBITE", &"PLUCK":
							if ctx.qb(&"is_berry", [data.def_item]):
								inc(3)
						&"INCINERATE":
							if ctx.qb(&"is_berry", [data.def_item]) or ctx.qb(&"is_gem", [data.def_item]):
								inc(3)
			E.SMACK_DOWN:
				if not ctx.is_grounded(def):
					inc(3)
			E.REMOVE_TARGET_STAT_CHANGES:
				if not sub_blocks() and should_phaze():
					if class_is(&"is_class_doubles_phazer"):
						inc(16)
					elif class_is(&"is_class_phazer"):
						inc(8)
					elif class_is(&"is_class_doubles_setup_attacker"):
						inc(12)
					else:
						status_inc(2)
			E.RELIC_SONG:
				if (ctx.species_is(data.atk_species, &"meloetta") and data.def_defense < data.def_sp_def) \
						or (ctx.species_is(data.atk_species, &"meloetta_pirouette") and data.def_sp_def < data.def_defense):
					inc(3)
			E.SET_TERRAIN:
				_set_terrain()
			E.PLEDGE:
				if doubles() and has_effect(E.PLEDGE, data.bank_atk_partner):
					inc(3)
			E.FIELD_EFFECTS:
				_field_effects()
			E.FLING:
				if not sub_blocks():
					match ctx.qn(&"fling_effect", [data.atk_item]):
						&"BURN":
							burn_checks()
						&"FLINCH":
							flinch_checks()
						&"PARALYSIS":
							paralyze_checks()
						&"POISON", &"TOXIC":
							poison_checks()
						&"FREEZE":
							freeze_checks()
			E.FEINT:
				if effect_of(predicted) == E.PROTECT:
					inc(3)
			E.ATTACK_BLOCKERS:
				_attack_blockers()
			E.TYPE_CHANGES:
				match mk:
					&"SOAK":
						if class_is(&"is_class_sweeper") and (damaging_type(atk, &"ELECTRIC") or damaging_type(atk, &"GRASS")):
							status_inc(2)
					&"TRICKORTREAT", &"FORESTSCURSE":
						if def_ab == A.WONDER_GUARD:
							status_inc(2)
			E.TOPSY_TURVY_ELECTRIFY:
				if mk == &"ELECTRIFY":
					if type_of(predicted, def) == &"NORMAL" and ctx.is_electric_absorption_ability(atk_ab):
						status_inc(3)
				elif ctx.qi(&"count_positive_stat_stages", [def]) > ctx.qi(&"count_negative_stat_stages", [def]):
					status_inc(1)
			E.FAIRY_LOCK_HAPPY_HOUR:
				match mk:
					&"FAIRYLOCK":
						if not ctx.is_trapped(def, true) and ctx.qb(&"should_trap", [atk, def, move, cls]):
							inc(7)
					&"CELEBRATE", &"HOLDHANDS", &"HAPPYHOUR":
						if z_ready() and not phaze_predicted():
							inc(9)
			E.INSTRUCT_AFTER_YOU_QUASH, E.QUASH:
				if doubles() and mk == &"QUASH" \
						and not ctx.move_would_hit_first(data.partner_move, data.bank_atk_partner, def):
					if class_is(&"is_class_doubles_team_support"):
						inc(7)
					else:
						status_inc(1)
			E.TEAM_EFFECTS:
				_team_effects()
			E.CAMOUFLAGE:
				if hits_first() and split != STATUS and not (ctx.ai_special_type_calc(predicted, def, atk) & BattleContext.RESULT_DOESNT_AFFECT_FOE) != 0:
					status_inc(1)
			E.FLAMEBURST:
				var dp: int = data.bank_def_partner
				if doubles() and ctx.is_alive(dp) and ctx.get_health_percentage(dp) < 12 \
						and ctx.b_ability(dp) != A.MAGIC_GUARD and not of_type(dp, &"FIRE"):
					doubles_damage_to_score(10)
			E.SKY_DROP:
				if ctx.qb(&"is_taking_secondary_damage", [def]):
					if doubles():
						doubles_damage_to_score(5)
					elif class_is(&"is_class_sweeper"):
						inc(3)


	# ============================================================ large cases
	func _explosion() -> void:
		if predicted == null or effect_of(predicted) == E.PROTECT:
			return
		if atk_item(&"gem") and ctx.qn(&"item_quality_type", [data.atk_item_quality]) == type_of(move, atk):
			inc(4)
		elif atk_item(&"custap_berry") and ctx.get_health_percentage(atk) <= 25:
			inc(4)
		elif not ctx.qb(&"can_knock_out_without_move", [move, atk, def, true]):
			if data.atk_speed >= data.def_speed:
				if ctx.can_2hko(atk, def) and not foe_ko():
					return
			elif ctx.can_2hko(atk, def) and not ctx.can_2hko(def, atk):
				return
			inc(4)


	func _mirror_move() -> void:
		var last: MoveData = ctx.global_last_used_move
		if mk == &"COPYCAT":
			if hits_first() or predicted == null:
				if last != null and not ctx.qb(&"is_copycat_banned", [last]) and not has_usable(ctx.move_key(last), atk):
					_redirect(last)
			elif not ctx.qb(&"is_copycat_banned", [predicted]) and not has_usable(ctx.move_key(predicted), atk):
				_redirect(predicted)
		elif hits_first() or predicted == null:
			var taken: MoveData = ctx.qm(&"last_taken_move_from", [atk, def])
			# CFRU checks LastUsedMove here but redirects to the last taken move.
			if taken != null and not (last != null and has_usable(ctx.move_key(last), atk)):
				_redirect(taken)
		elif not has_usable(ctx.move_key(predicted), atk):
			_redirect(predicted)


	func _calm_mind() -> void:
		if contrary():
			return
		if mk == &"GEOMANCY":
			if atk_item(&"power_herb") or z_ready() or ctx.is_incapacitated(def) \
					or (not foe_ko() and ctx.high_chance_of_being_immobilized(def)):
				if ctx.qb(&"phazing_move_in_moveset_that_affects", [def, atk]):
					return
				if good_speed(2):
					speed_plus()
				elif good_sp_atk(2):
					sp_attack_plus()
				elif good_sp_def(2):
					stat_inc(S.SPDEF, 8, 1)
			return
		if mk == &"QUIVERDANCE":
			if def_ab == A.DANCER:
				return
			if good_speed(2):
				speed_plus()
				return
		if good_sp_atk(1):
			sp_attack_plus()
		elif good_sp_def(1):
			stat_inc(S.SPDEF, 8, 1)
		elif mk == &"TAKEHEART":
			refresh()


	func _dragon_dance() -> void:
		if mk == &"SHELLSMASH":
			if contrary():
				cosmic_power()
			elif good_speed(2):
				speed_plus()
			elif good_attack(2):
				attack_plus()
			elif good_sp_atk(2):
				sp_attack_plus()
		elif not contrary():
			if good_speed(1):
				speed_plus()
			elif good_attack(1):
				attack_plus()


	func _evoboost() -> void:
		var old: int = v
		if phaze_predicted():
			return
		if mk == &"EXTREMEEVOBOOST":
			for i: int in range(S.ATK, S.SPDEF + 1):
				stat_inc(i, ST_MAX, 3)
				if v != old:
					break
			return
		if mk != &"CLANGOROUSSOUL" and mk != &"NORETREAT":
			return
		if mk == &"CLANGOROUSSOUL":
			if ctx.move_knocks_out_x_hits(predicted, def, atk, 1):
				return
			if ctx.move_knocks_out_x_hits(predicted, def, atk, 3) and not ctx.move_knocks_out_x_hits(predicted, def, atk, 2):
				return
		if contrary():
			return
		if real_physical():
			stat_inc(S.ATK, 8, 2)
			if v != old:
				return
		if special_moves():
			stat_inc(S.SPATK, 8, 2)
			if v != old:
				return
		stat_inc(S.SPEED, 8, 3)


	func _rest() -> void:
		var taking: bool = ctx.qb(&"is_taking_secondary_damage", [def])
		if ctx.qb(&"resists_all_moves_at_full_health", [def, atk]) and not ctx.qb(&"offensive_setup_move_in_moveset", [def, atk]):
			if not max_hp(atk) and taking:
				recover_increase()
			else:
				recover()
		elif atk_item(&"cure_slp") or atk_item(&"cure_status") \
				or has_effect(E.SLEEP_TALK, atk) or has_effect(E.SNORE, atk) \
				or atk_ab == A.SHED_SKIN or atk_ab == A.EARLY_BIRD \
				or ((ctx.weather & BattleContext.WEATHER_RAIN_ANY) != 0 and ctx.qi(&"weather_duration", []) != 1 and atk_ab == A.HYDRATION \
					and not ctx.item_effect_ignores_sun_and_rain(data.atk_item_effect)):
			recover()
		elif taking and class_is(&"is_class_stall"):
			recover_increase()
		elif status(atk, &"ANY") and (randi() & 1) == 1:
			recover()


	func _mimic() -> void:
		if hits_first():
			var last: MoveData = ctx.last_used_moves[def]
			if last != null:
				if not foe_ko() and ctx.move_knocks_out_x_hits(last, atk, def, 1):
					status_inc(2)
				elif has_effect(E.IMPRISON, atk):
					status_inc(1)
		elif predicted != null:
			if not ctx.can_2hko(def, atk) and ctx.move_knocks_out_x_hits(predicted, atk, def, 1):
				status_inc(1)
			elif has_effect(E.IMPRISON, atk):
				status_inc(1)


	func _thief() -> void:
		if data.atk_item != 0 or data.def_item == 0 \
				or not ctx.qb(&"can_transfer_item", [ctx.b_species(def), data.def_item]) \
				or not ctx.qb(&"can_transfer_item", [ctx.b_species(atk), data.def_item]) \
				or ctx.qb(&"is_item_corroded", [atk]) or has_move(&"ACROBATICS", atk) \
				or def_ab == A.STICKY_HOLD or not class_is(&"is_class_sweeper"):
			return
		match item_tag(ctx.b_item_effect(def)):
			&"choice":
				var quality: int = ctx.b_item_quality(def)
				if ctx.qb(&"is_choice_scarf_quality", [quality]) or ctx.qb(&"move_split_in_moveset", [quality, atk]):
					status_inc(2)
			&"toxic_orb":
				if ctx.qb(&"good_idea_to_poison_self", [atk]):
					status_inc(2)
			&"flame_orb":
				if ctx.qb(&"good_idea_to_burn_self", [atk]):
					status_inc(2)
			&"black_sludge":
				if of_type(atk, &"POISON"):
					status_inc(2)
			&"iron_ball":
				if has_move(&"FLING", atk):
					status_inc(2)
			&"lagging_tail", &"sticky_barb":
				pass
			_:
				inc(1)


	func _curse() -> void:
		if of_type(atk, &"GHOST"):
			status_inc(3 if ctx.is_trapped(def, true) else 1)
			return
		if contrary() or def_ab == A.MAGIC_GUARD or phaze_predicted():
			return
		if has_move(&"GYROBALL", atk):
			stat_inc(S.ATK, ST_MAX, 4)
		elif stage(atk, S.SPEED) < 3:
			return
		elif stage(atk, S.ATK) < 8:
			stat_inc(S.ATK, 8, 2)
		elif stage(atk, S.DEF) < 8:
			stat_inc(S.DEF, 8, 1)


	func _contact_threat() -> bool: # predicted contact move
		return predicted != null and ctx.qb(&"check_contact", [predicted, def, atk])


	func _protect() -> void:
		var target: int = base_target(predicted, def)
		var on_user: bool = (target & BattleContext.TARGET_USER) != 0
		match mk:
			&"QUICKGUARD":
				if predicted != null and ctx.move_priority(def, predicted) > 0:
					guard_move()
			&"WIDEGUARD":
				if predicted != null and (target & BattleContext.TARGET_SPREAD) != 0:
					guard_move()
				elif doubles() and (base_target(data.partner_move, data.bank_atk_partner) & BattleContext.TARGET_ALL) != 0:
					if atk_ab != A.TELEPATHY and not (ctx.ai_special_type_calc(data.partner_move, data.bank_atk_partner, atk) & BattleContext.RESULT_NO_EFFECT) != 0:
						boost(&"increase_ally_protection_viability", [cls])
			&"CRAFTYSHIELD":
				if predicted != null and split_of(predicted) == STATUS and not on_user:
					guard_move()
			&"MATBLOCK":
				if ctx.qb(&"is_first_turn", [atk]) and predicted != null and split_of(predicted) != STATUS and not on_user:
					guard_move()
			&"ENDURE":
				if foe_ko():
					if ctx.b_hp(atk) > ctx.b_max_hp(atk) / 4 and ctx.qb(&"is_pinch_berry_effect", [data.atk_item_effect]):
						status_inc(3)
					elif ctx.b_hp(atk) > 1 and (has_effect(E.FLAIL, atk) or has_effect(E.ENDEAVOR, atk)):
						status_inc(3)
			&"KINGSSHIELD":
				if atk_ab == A.STANCE_CHANGE and not ctx.is_incapacitated(def):
					_kings_shield()
				else:
					protect_checks(move)
			&"BANEFULBUNKER":
				if _contact_threat() and ctx.can_be_poisoned(def, atk):
					if class_is(&"is_class_stall"):
						inc(8)
						return
					if doubles():
						inc(19)
						return
				protect_checks(move)
			_:
				protect_checks(move)


	func _kings_shield() -> void:
		var physical_contact: bool = _contact_threat() and ctx.real_physical_move_in_moveset(def)
		if not (ctx.species_is(data.atk_species, &"aegislash_blade") \
				or (doubles() and ctx.thinking.sim_rng[1] < 80) or class_is(&"is_class_stall") or physical_contact):
			return
		if class_is(&"is_class_stall"):
			if not max_hp(atk) and atk_item(&"leftovers"):
				inc(8)
			else:
				inc(8 if physical_contact else 3)
		elif doubles():
			inc(19)
		else:
			status_inc(3)
			if class_is(&"is_class_setup_sweeper") and ctx.can_2hko(def, atk):
				inc(3)


	## True when defender-side party slot i is a live, hazard-affected benched mon.
	func _hazard_target(i: int) -> bool:
		return ctx.qb(&"party_mon_alive", [def, i]) and ctx.qb(&"party_mon_affected_by_hazards", [def, i]) \
				and i != ctx.qi(&"party_index", [data.foe1]) and i != ctx.qi(&"party_index", [data.foe2])


	func _add_hazard() -> void:
		boost(&"increase_entry_hazards_viability", [cls, atk, def, move])


	func _entry_hazards() -> void:
		var size: int = ctx.qi(&"party_size", [def])
		match mk:
			&"STICKYWEB":
				for i: int in ctx.qi(&"party_size", [atk]):
					if not ctx.qb(&"party_mon_alive", [atk, i]):
						continue
					for j: int in size:
						if _hazard_target(j) and ctx.qb(&"party_mon_grounded", [def, j]) \
								and ctx.qi(&"party_mon_speed", [atk, i]) < ctx.qi(&"party_mon_speed", [def, j]):
							_add_hazard()
							return
			&"STEALTHROCK", &"GMAXSTONESURGEP", &"GMAXSTONESURGES", &"GMAXSTEELSURGEP", &"GMAXSTEELSURGES":
				for i: int in size:
					if _hazard_target(i):
						_add_hazard()
						return
			&"TOXICSPIKES":
				for i: int in size:
					if _hazard_target(i) and ctx.qb(&"party_mon_grounded", [def, i]):
						if ctx.qb(&"party_mon_is_type", [def, i, &"POISON"]):
							return # it would just absorb the spikes
						if ctx.qb(&"party_mon_can_be_poisoned", [def, i]):
							_add_hazard()
							return
			_:
				for i: int in size:
					if _hazard_target(i) and ctx.qb(&"party_mon_grounded", [def, i]):
						_add_hazard()
						return


	func _rapid_spin() -> void:
		if (ctx.side_status(ctx.side(atk)) & HAZARDS) != 0:
			var alive: int = ctx.qi(&"viable_mon_count", [atk])
			if (singles() and alive >= 2) or (doubles() and alive >= 3):
				if doubles():
					boost(&"increase_helping_hand_viability", [cls])
				else:
					status_inc(3)
				return
		if mk == &"DEFOG":
			if (ctx.side_status(ctx.side(def)) & (SCREENS | BattleContext.SIDE_SAFEGUARD | BattleContext.SIDE_MIST)) != 0 \
					or ctx.aurora_veil_timer[ctx.side(def)] > 0:
				if doubles():
					boost(&"increase_helping_hand_viability", [cls])
				else:
					status_inc(3)
			elif not (ctx.side_status(ctx.side(def)) & HAZARDS) != 0:
				if doubles() and effect_of(data.partner_move) == E.SPIKES \
						and not ctx.move_would_hit_before_other_move(move, atk, data.partner_move, data.bank_atk_partner):
					return
				evasion_minus()
		elif not (ctx.ai_special_type_calc(move, atk, def) & BattleContext.RESULT_DOESNT_AFFECT_FOE) != 0:
			if status(atk, &"LEECHSEED") or status(atk, &"WRAPPED"):
				status_inc(3)


	func _attack_up_hit() -> void:
		if contrary():
			return
		if mk == &"FELLSTINGER":
			if ctx.ai_stat_can_rise(atk, S.ATK) and ctx.move_knocks_out_x_hits(move, atk, def, 1):
				if singles():
					inc(9 if hits_first() else 3)
				else:
					doubles_damage_to_score(6)
		elif sec_chance() >= 75 and good_attack(1):
			attack_plus()


	func _hail() -> void:
		if has_usable(&"AURORAVEIL", atk):
			if class_is(&"is_class_screener"):
				inc(8)
			elif class_is(&"is_class_doubles_team_support"):
				inc(17)
			return
		if weather_setup_by_speed(A.SLUSH_RUSH):
			return
		if atk_ab in [A.SNOW_CLOAK, A.ICE_BODY, A.FORECAST, A.SLUSH_RUSH, A.MAGIC_GUARD, A.OVERCOAT] \
				or has_move(&"BLIZZARD", atk) or has_move(&"AURORAVEIL", atk) or has_move(&"WEATHERBALL", atk) \
				or has_effect(E.MORNING_SUN, def) or atk_item(&"icy_rock"):
			weather_support()


	func _taunt() -> void:
		var turns: int = sleep_turns(def)
		if turns > 0 and not has_effect(E.SLEEP_TALK, def) and not ctx.qb(&"will_faint_from_secondary_damage", [atk]):
			if turns > (2 if data.atk_speed <= data.def_speed else 1):
				return
		# AIMaster never fills data.def_ability, so read the battler's ability directly.
		var true_ability: int = ctx.b_ability(def)
		if ctx.is_choice_item_effect_or_ability(data.def_item_effect, true_ability) and ctx.qm(&"choiced_move", [def]) == null:
			return
		var guards: bool = ctx.qb(&"has_quick_or_wide_guard", [def])
		if split_of(predicted) == STATUS or ctx.qb(&"is_class_good_to_taunt", [ctx.qi(&"fighting_style", [def])]):
			status_inc(3)
		elif class_is(&"is_class_doubles_utility") and guards:
			inc(15)
		elif class_is(&"is_class_doubles_team_support") and guards:
			inc(13)
		elif class_is(&"is_class_doubles_trick_roomer") and has_move(&"TRICKROOM", def):
			inc(13)
		elif ctx.qb(&"status_move_in_moveset", [def]):
			status_inc(2)


	func _trick() -> void:
		match item_tag(data.atk_item_effect):
			&"choice":
				if ctx.qb(&"is_choice_scarf_quality", [data.atk_item_quality]) \
						or not ctx.qb(&"move_split_in_moveset", [data.atk_item_quality, def]):
					status_inc(2)
			&"toxic_orb":
				if not ctx.qb(&"good_idea_to_poison_self", [atk]) and not ctx.qb(&"bad_idea_to_poison", [def, atk]):
					status_inc(2)
			&"flame_orb":
				if not ctx.qb(&"good_idea_to_burn_self", [atk]) and not ctx.qb(&"bad_idea_to_burn", [def, atk]):
					status_inc(2)
			&"black_sludge":
				if not of_type(def, &"POISON"):
					status_inc(3)
			&"iron_ball":
				if not has_move(&"FLING", def) or not ctx.is_grounded(def):
					status_inc(2)
			&"lagging_tail", &"sticky_barb":
				status_inc(3)
			&"utility_umbrella":
				if atk_ab != A.SOLAR_POWER and atk_ab != A.DRY_SKIN:
					match def_ab:
						A.SWIFT_SWIM:
							if (ctx.weather & BattleContext.WEATHER_RAIN_ANY) != 0:
								status_inc(3)
						A.CHLOROPHYLL, A.FLOWER_GIFT:
							if (ctx.weather & BattleContext.WEATHER_SUN_ANY) != 0:
								status_inc(3)
						_: # Evaporate (CFRU custom ability)
							if ctx.qb(&"bank_has_evaporate", [def]):
								status_inc(2)
			&"eject_button":
				if not ctx.has_battle_type(BattleContext.BATTLE_RAID) and ctx.is_dynamaxed(def) \
						and ctx.qi(&"dynamax_timer", [def]) > 1 \
						and (ctx.damaging_move_in_moveset(atk) or (doubles() and ctx.is_alive(data.bank_atk_partner) \
							and ctx.damaging_move_in_moveset(data.bank_atk_partner))):
					status_inc(2)
			&"assault_vest":
				if ctx.qb(&"is_class_stall", [ctx.qi(&"fighting_style", [def])]) and ctx.qb(&"status_move_in_moveset", [def]):
					status_inc(2)
			_:
				if mk == &"BESTOW" or data.atk_item != 0:
					return
				match item_tag(data.def_item_effect):
					&"choice", &"lagging_tail", &"sticky_barb":
						pass
					&"toxic_orb":
						if ctx.qb(&"good_idea_to_poison_self", [atk]):
							status_inc(2)
					&"flame_orb":
						if ctx.qb(&"good_idea_to_burn_self", [atk]):
							status_inc(2)
					&"black_sludge":
						if of_type(atk, &"POISON"):
							status_inc(3)
					&"iron_ball":
						if has_move(&"FLING", atk):
							status_inc(2)
					_:
						status_inc(1)


	func _secret_power() -> void:
		if sec_chance() < 60 or sub_blocks():
			return
		match ctx.qn(&"secret_power_effect", []):
			&"SLEEP":
				sleep_checks()
			&"POISON":
				poison_checks()
			&"BURN":
				burn_checks()
			&"FREEZE":
				freeze_checks()
			&"PARALYSIS":
				paralyze_checks()
			&"CONFUSION":
				confuse_check()
			&"FLINCH":
				flinch_checks()
			&"ATK_MINUS_1":
				attack_minus()
			&"DEF_MINUS_1":
				defense_minus()
			&"SPD_MINUS_1":
				speed_minus()
			&"SP_ATK_MINUS_1":
				sp_atk_minus()
			&"SP_DEF_MINUS_1":
				sp_def_minus()
			&"ACC_MINUS_1":
				accuracy_minus()
			&"EVS_MINUS_1":
				evasion_minus()
			&"ALL_STATS_UP":
				omniboost()


	func _stage_gain(a: int, b: int) -> bool: # target beats us in one stat and ties or beats in the other
		return (stage(def, a) > stage(atk, a) and stage(def, b) >= stage(atk, b)) \
				or (stage(def, b) > stage(atk, b) and stage(def, a) >= stage(atk, a))


	func _split_gain(a0: int, b0: int, a1: int, b1: int) -> bool:
		var na: int = (a0 + a1) / 2
		var nb: int = (b0 + b1) / 2
		return (na > a0 and nb >= b0) or (nb > b0 and na >= a0)


	func _stat_swap_split() -> void:
		match mk:
			&"GUARDSWAP":
				if _stage_gain(S.DEF, S.SPDEF):
					status_inc(1)
			&"POWERSWAP":
				if _stage_gain(S.ATK, S.SPATK):
					status_inc(1)
			&"POWERTRICK":
				if not ctx.qb(&"is_power_tricked", [atk]) and data.atk_defense > data.atk_attack and real_physical():
					status_inc(2)
			&"POWERSHIFT":
				if class_is(&"is_class_damager") and ((data.atk_defense > data.atk_attack and real_physical()) \
						or (data.atk_sp_def > data.atk_sp_atk and special_moves())):
					status_inc(2)
			&"HEARTSWAP":
				if ctx.qb(&"good_idea_to_swap_stat_stages", [atk, def]):
					status_inc(2)
			&"SPEEDSWAP":
				if data.def_speed > data.atk_speed:
					status_inc(3)
			&"GUARDSPLIT":
				if _split_gain(data.atk_defense, data.atk_sp_def, data.def_defense, data.def_sp_def):
					status_inc(1)
			&"POWERSPLIT":
				if _split_gain(data.atk_attack, data.atk_sp_atk, data.def_attack, data.def_sp_atk):
					status_inc(1)


	func _set_terrain() -> void:
		if status(atk, &"YAWN") and ctx.is_grounded(atk) and mk in [&"ELECTRICTERRAIN", &"MISTYTERRAIN",
				&"MAXLIGHTNINGP", &"MAXLIGHTNINGS", &"MAXSTARFALLP", &"MAXSTARFALLS"]:
			boost(&"increase_fake_out_viability", [cls, atk, def, move])
		if not doubles():
			status_inc(2)
			return
		var partner_expands: bool = ctx.is_alive(data.bank_atk_partner) and has_usable(&"EXPANDINGFORCE", data.bank_atk_partner)
		if class_is(&"is_class_doubles_setup_attacker"):
			inc(17)
		elif class_is(&"is_class_doubles_team_support") and partner_expands:
			inc(15)
		elif class_is(&"is_class_doubles_utility") and partner_expands:
			inc(15)
		else:
			status_inc(2)


	func _field_effects() -> void:
		var floating: bool = atk_ab == A.LEVITATE or ctx.qb(&"is_floating_with_magnetism", [atk])
		match mk:
			&"TRICKROOM":
				if not ctx.trick_room \
						and ctx.qi(&"side_speed_average", [atk]) < ctx.qi(&"side_speed_average", [def]):
					if class_is(&"is_class_doubles_trick_roomer"):
						inc(19)
					else:
						status_inc(3)
			&"MAGICROOM":
				status_inc(1)
			&"WONDERROOM":
				if (ctx.real_physical_move_in_moveset(def) and data.atk_defense < data.atk_sp_def) \
						or (ctx.special_move_in_moveset(def) and data.atk_sp_def < data.atk_defense):
					status_inc(2)
			&"GRAVITY", &"GMAXGRAVITASP", &"GMAXGRAVITASS":
				if not ctx.gravity_active:
					if ctx.qb(&"sleep_move_with_low_accuracy", [atk, def]):
						sleep_checks()
					elif not floating:
						status_inc(2 if ctx.qb(&"move_with_accuracy_less_than", [atk, def, 90, false]) else 1)
				elif floating:
					status_inc(2)
			&"IONDELUGE":
				if ctx.is_electric_absorption_ability(atk_ab) and type_of(predicted, def) == &"NORMAL":
					status_inc(2)
			&"COURTCHANGE":
				if ctx.side(atk) != ctx.side(def) and ctx.qb(&"should_court_change", [atk, def]) \
						and not ctx.qb(&"should_court_change", [def, atk]):
					status_inc(2)


	func _attack_blockers() -> void:
		match mk:
			&"EMBARGO":
				if data.def_item_effect != 0:
					status_inc(1)
			&"POWDER":
				if split_of(predicted) != STATUS and type_of(predicted, def) == &"FIRE":
					status_inc(3)
			&"TELEKINESIS":
				if ctx.qb(&"move_with_accuracy_less_than", [atk, def, 90, false]):
					status_inc(1)
			&"THROATCHOP":
				if hits_first() and predicted != null and ctx.qb(&"is_sound_move", [predicted]):
					status_inc(3)
				elif doubles():
					doubles_damage_to_score(5)
				elif class_is(&"is_class_sweeper") and ctx.qb(&"sound_move_in_moveset", [def]):
					inc(3)
			_: # Heal Block
				if hits_first() and ctx.qb(&"is_prediction_healing_move", [def, atk]):
					status_inc(3)
				elif ctx.qb(&"healing_move_in_moveset", [def]) or def_item(&"leftovers") \
						or (def_item(&"black_sludge") and of_type(def, &"POISON")):
					status_inc(2)


	func _team_effects() -> void:
		match mk:
			&"TAILWIND":
				boost(&"increase_tailwind_viability", [cls, atk, def])
			&"LUCKYCHANT":
				if singles():
					status_inc(1)
				elif class_is(&"is_class_doubles_team_support") and ctx.qi(&"viable_mon_count", [def]) > 1:
					inc(8)
			&"MAGNETRISE":
				if ctx.is_grounded(atk) and damaging_type(def, &"GROUND") \
						and not ctx.qb(&"ground_resisted_or_immune", [def, atk]):
					var ground: bool = type_of(predicted, def) == &"GROUND"
					if hits_first() and ground:
						status_inc(3)
					else:
						status_inc(2 if ground else 1)


	# ============================================================ DamageMoveViabilityIncrease
	func _sucker_punch_gate() -> bool:
		return effect_of(predicted) != E.SUCKER_PUNCH or class_is(&"is_class_damager") \
				or (has_priority() and data.atk_speed > data.def_speed)


	func _moxie_or_healing() -> bool:
		return ctx.qb(&"is_prediction_healing_move", [def, atk]) or ctx.ability_has_tag(atk_ab, &"moxie")


	func _damage_move_increase() -> void:
		if doubles():
			if ctx.hook_increase_doubles_damage_viability.is_valid():
				v = int(ctx.hook_increase_doubles_damage_viability.call(v, atk, def, move))
			return
		var switching: bool = ctx.is_predicted_to_switch(def, atk)
		if not switching and ctx.move_knocks_out_possibly_goes_first_with_best_accuracy(move, atk, def, true) \
				and (ctx.calc_ai_accuracy(move, atk, def) >= 70 \
					or not ctx.qb(&"move_that_helps_attacks_hit_in_moveset", [atk]) or foe_ko()):
			if _sucker_punch_gate() and (not status(def, &"DESTINY_BOND") or foe_ko()):
				inc(9)
		elif not switching and not has_effect(E.PROTECT, atk) and not hits_first() \
				and ctx.move_knocks_out_possibly_goes_first_with_best_accuracy(move, atk, def, false) \
				and ((not ctx.qb(&"will_faint_from_secondary_damage", [def]) \
					and not ctx.qb(&"will_faint_from_contact_damage", [def, atk, predicted])) or _moxie_or_healing()):
			boost(&"increase_viability_for_slow_ko_move", [cls, atk, def])
		elif _can_use_desperate_move():
			if _sucker_punch_gate():
				inc(9)
			elif ctx.is_strongest_move(move, atk, def):
				_strongest_move_check()
		elif ctx.is_strongest_move(move, atk, def):
			_strongest_move_check()


	func _can_use_desperate_move() -> bool:
		if ctx.qb(&"is_benjamin_butterfree_battle", []):
			return false
		if ctx.using_desperate_move[atk]:
			var last: MoveData = ctx.qm(&"last_printed_move", [def])
			if ctx.thinking.sim_rng[3] >= (25 if last != null and split_of(last) == STATUS else 75):
				return false
		var slow_priority: bool = has_priority() and data.atk_speed < data.def_speed
		return not has_effect(E.PROTECT, atk) \
				and not ((ctx.qb(&"is_taking_secondary_damage", [def]) or ctx.high_chance_of_being_immobilized(def)) \
					and ctx.qb(&"can_heal_first_to_prevent_ko", [atk, def])) \
				and ctx.move_knocks_out_x_hits(predicted, def, atk, 1) \
				and ctx.strongest_move_goes_first(move, atk, def) \
				and (not class_is(&"is_class_entry_hazards") or (ctx.thinking.sim_rng[3] & 1) != 0 \
					or ctx.qb(&"no_usable_hazards_in_moveset", [atk, def, data])) \
				and (not class_is(&"is_class_phazer") or slow_priority) \
				and (not class_is(&"is_class_stall") or slow_priority) \
				and not ctx.good_to_pivot[atk] \
				and (not has_usable(&"FAKEOUT", atk) or not ctx.qb(&"should_use_fake_out", [atk, def, def_ab]))


	func _strongest_move_check() -> void:
		var first: bool = hits_first()
		if not (first or not ctx.qb(&"will_faint_from_secondary_damage", [def]) or _moxie_or_healing()):
			return
		if status(def, &"DESTINY_BOND") and not foe_ko() and first:
			return
		if v == AIFlags.BASE_VIABILITY and ctx.move_knocks_out_x_hits(move, atk, def, 1) \
				and not ctx.qb(&"is_prediction_hp_draining_move", [def, atk]) \
				and not ctx.qb(&"is_prediction_healing_move", [def, atk]):
			if class_is(&"is_class_cleric"):
				inc(5)
			elif class_is(&"is_class_support_screener") or class_is(&"is_class_baton_pass"):
				inc(6)
			elif class_is(&"is_class_phazer") or class_is(&"is_class_stall"):
				inc(8)
			elif class_is(&"is_class_entry_hazards"):
				inc(4)
			else:
				inc(2)
		else:
			inc(2)
