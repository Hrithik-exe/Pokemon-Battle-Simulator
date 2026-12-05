class_name AIAdvanced
extends RefCounted
## Port of CFRU src/Battle_AI/ai_advanced.c (fighting classes, ShouldX predicates, Increase*Viability).
## Everything the script layer (ai_positives / ai_negatives / AIPartner) needs is exposed twice:
##   1. as plain static functions below, and
##   2. as `ctx.ai_hooks` entries via AIAdvanced.register_hooks(ctx) (names/arg orders match Phase 3's calls).
## Project helpers this file needs that Phases 1-3 do not own are called through ctx.q*(...) and are listed in
## the wiring notes ("extra hooks"). Nothing here caches across turns except ctx.fighting_style_cache.

const E = BattleContext.MoveEffect
const A = BattleContext.Ability
const S = BattleContext.StatStage
const STATUS: int = BattleContext.MoveSplit.STATUS
const PHYSICAL: int = BattleContext.MoveSplit.PHYSICAL
const SPECIAL: int = BattleContext.MoveSplit.SPECIAL

# ---------------------------------------------------------------- fighting classes (enum FightingClasses)
const CLASS_NONE: int = 0
const CLASS_SWEEPER_KILL: int = 1
const CLASS_SWEEPER_SETUP_STATS: int = 2
const CLASS_SWEEPER_SETUP_STATUS: int = 3
const CLASS_SWEEPER_SETUP_SCREENS: int = 4
const CLASS_STALL: int = 5
const CLASS_TEAM_SUPPORT_BATON_PASS: int = 6
const CLASS_TEAM_SUPPORT_CLERIC: int = 7
const CLASS_TEAM_SUPPORT_SCREENS: int = 8
const CLASS_TEAM_SUPPORT_PHAZING: int = 9
const CLASS_ENTRY_HAZARDS: int = 10
const CLASS_DOUBLES_ALL_OUT_ATTACKER: int = 11
const CLASS_DOUBLES_SETUP_ATTACKER: int = 12
const CLASS_DOUBLES_TRICK_ROOM_ATTACKER: int = 13
const CLASS_DOUBLES_TRICK_ROOM_SETUP: int = 14
const CLASS_DOUBLES_UTILITY: int = 15
const CLASS_DOUBLES_PHAZING: int = 16
const CLASS_DOUBLES_TEAM_SUPPORT: int = 17
const CLASS_DOUBLES_TOTAL_TEAM_SUPPORT: int = 18
const NUM_FIGHT_CLASSES: int = 19
const CLASS_DUMB_AI: int = 0xFF
const CLASS_UNCACHED: int = 0xFF

const BEST_DOUBLES_KO_SCORE: int = 12
const ST_ALL: int = 0xFE # "all stats" pseudo stat (Extreme Evoboost etc.)
const ST_ANY: int = 0xFF # Spectral Thief pseudo stat
const OFFENSIVE_STAT_MIN_NUM: int = 6 - 2 # CFRU: stat stage <= -2

# SWITCHING_FLAG_* (shared with AISwitching)
const SW_RESIST_ALL_MOVES: int = 1 << 0
const SW_WALLS_FOE: int = 1 << 1
const SW_OUTSPEEDS: int = 1 << 2
const SW_KO_FOE: int = 1 << 3
const SW_CAN_REMOVE_HAZARDS: int = 1 << 4
const SW_CAN_2HKO: int = 1 << 5
const SW_FAINTS_FROM_FOE: int = 1 << 6
const SW_REVENGE_KILL: int = 1 << 7

const PIVOT_IMMEDIATELY: StringName = &"PIVOT_IMMEDIATELY"
const PIVOT: StringName = &"PIVOT"
const CAN_TRY_PIVOT: StringName = &"CAN_TRY_PIVOT"
const DONT_PIVOT: StringName = &"DONT_PIVOT"

enum ProtectQuery { DONT_PROTECT, USE_PROTECT, USE_STATUS_THEN_PROTECT, PROTECT_FROM_FOES, PROTECT_FROM_ALLIES }

## gDoublesDamageViabilityMapping[class - CLASS_DOUBLES_ALL_OUT_ATTACKER][doubles KO score 0..12]
static var DOUBLES_DAMAGE_MAPPING: Array[PackedInt32Array] = [
	PackedInt32Array([0, 9, 9, 9, 9, 10, 11, 11, 13, 14, 16, 17, 19]), # all-out
	PackedInt32Array([0, 4, 4, 4, 4, 9, 11, 11, 12, 13, 15, 16, 19]), # setup attacker
	PackedInt32Array([0, 3, 3, 3, 3, 9, 10, 10, 11, 14, 15, 16, 18]), # trick room attacker
	PackedInt32Array([0, 1, 1, 1, 1, 1, 2, 2, 3, 4, 5, 6, 18]), # trick room setup
	PackedInt32Array([0, 1, 1, 1, 1, 1, 1, 1, 2, 3, 8, 9, 18]), # utility
	PackedInt32Array([0, 4, 4, 4, 4, 4, 4, 4, 5, 6, 7, 8, 18]), # phazing
	PackedInt32Array([0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 7, 9, 16]), # team support
	PackedInt32Array([0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 7, 9, 16]), # total team support
]


# ================================================================ small shared helpers
static func norm(key: StringName) -> StringName:
	return StringName(String(key).to_upper().replace("_", "").replace(" ", "").replace("-", ""))


static func mkey(ctx: BattleContext, move: MoveData) -> StringName:
	return norm(ctx.move_key(move)) if move != null else &""


static func eff(ctx: BattleContext, move: MoveData) -> int:
	return ctx.move_effect(move) if move != null else E.NONE


static func is_move(ctx: BattleContext, move: MoveData, key: StringName) -> bool:
	return move != null and mkey(ctx, move) == key


static func has_move_key(ctx: BattleContext, key: StringName, bank: int) -> bool:
	for i: int in BattleContext.MAX_MOVES:
		var m: MoveData = ctx.move_at(bank, i)
		if m != null and mkey(ctx, m) == key:
			return true
	return false


## The attacker's own copy of a move by key (used where C names a move constant but we only hold MoveData).
static func find_own_move(ctx: BattleContext, bank: int, key: StringName) -> MoveData:
	for i: int in BattleContext.MAX_MOVES:
		var m: MoveData = ctx.move_at(bank, i)
		if m != null and mkey(ctx, m) == key:
			return m
	return null


## Redefined IS_DOUBLE_BATTLE at the top of ai_advanced.c (non-1v1 double battle).
static func is_doubles(ctx: BattleContext, atk: int) -> bool:
	if not ctx.is_double_battle():
		return false
	var f: int = ctx.foe(atk)
	return (ctx.is_alive(f) and ctx.is_alive(ctx.partner(f))) or ctx.is_alive(ctx.partner(atk))


static func stage(ctx: BattleContext, bank: int, stat: int) -> int:
	if stat >= ST_ALL: # pseudo stats read garbage in C; treat as neutral
		return BattleContext.STAT_STAGE_NEUTRAL
	return ctx.b_stat_stage(bank, stat)


static func inc(ctx: BattleContext, v: int, amount: int) -> int:
	return ctx.increase_viability(v, amount)


static func _secondary_damage(ctx: BattleContext, bank: int) -> int:
	return int(ctx.hook_secondary_effect_damage.call(bank)) if ctx.hook_secondary_effect_damage.is_valid() else 0


static func _is_egg(mon: Object) -> bool:
	var v: Variant = mon.get(&"is_egg")
	return v is bool and bool(v)


static func party_mon_alive(mon: Object) -> bool:
	return mon != null and int(mon.get(&"hp")) > 0 and not _is_egg(mon)


## ViableMonCountFromBankLoadPartyRange: viable mons among the ones this bank's trainer controls.
static func viable_count_in_range(ctx: BattleContext, bank: int) -> int:
	var party: Array = ctx.party_of(bank)
	var rng: Vector2i = ctx.party_range(bank)
	var n: int = 0
	for i: int in range(rng.x, mini(rng.y, party.size())):
		if party_mon_alive(party[i] as Object):
			n += 1
	return n


## ViableMonCountFromBank (whole side's party as one list).
static func viable_count(ctx: BattleContext, bank: int) -> int:
	return ctx.qi(&"viable_mon_count", [bank])


static func is_trick_room(ctx: BattleContext) -> bool:
	return ctx.trick_room


static func _side_timer(ctx: BattleContext, name: StringName, side_idx: int) -> int:
	return ctx.side_timer(name, side_idx)


# ================================================================ class predicates (IsClass*)
static func is_class_sweeper(c: int) -> bool:
	return c == CLASS_SWEEPER_KILL or c == CLASS_SWEEPER_SETUP_STATS or c == CLASS_SWEEPER_SETUP_STATUS


static func is_class_killer_sweeper(c: int) -> bool:
	return c == CLASS_SWEEPER_KILL


static func is_class_setup_sweeper(c: int) -> bool:
	return c == CLASS_SWEEPER_SETUP_STATS


static func is_class_status_sweeper(c: int) -> bool:
	return c == CLASS_SWEEPER_SETUP_STATUS


static func is_class_stall(c: int) -> bool:
	return c == CLASS_STALL


static func is_class_team_support(c: int) -> bool:
	return c == CLASS_TEAM_SUPPORT_BATON_PASS or c == CLASS_TEAM_SUPPORT_CLERIC \
			or c == CLASS_TEAM_SUPPORT_SCREENS or c == CLASS_TEAM_SUPPORT_PHAZING


static func is_class_baton_pass(c: int) -> bool:
	return c == CLASS_TEAM_SUPPORT_BATON_PASS


static func is_class_screener(c: int) -> bool:
	return c == CLASS_TEAM_SUPPORT_SCREENS or c == CLASS_SWEEPER_SETUP_SCREENS


static func is_class_support_screener(c: int) -> bool:
	return is_class_screener(c) and is_class_team_support(c)


static func is_class_cleric(c: int) -> bool:
	return c == CLASS_TEAM_SUPPORT_CLERIC


static func is_class_doubles_phazer(c: int) -> bool:
	return c == CLASS_DOUBLES_PHAZING


static func is_class_phazer(c: int) -> bool:
	return c == CLASS_TEAM_SUPPORT_PHAZING or is_class_doubles_phazer(c)


static func is_class_entry_hazards(c: int) -> bool:
	return c == CLASS_ENTRY_HAZARDS


static func is_class_doubles_all_out_attacker(c: int) -> bool:
	return c == CLASS_DOUBLES_ALL_OUT_ATTACKER


static func is_class_doubles_setup_attacker(c: int) -> bool:
	return c == CLASS_DOUBLES_SETUP_ATTACKER


static func is_class_doubles_trick_room_setup(c: int) -> bool:
	return c == CLASS_DOUBLES_TRICK_ROOM_SETUP


static func is_class_doubles_trick_roomer(c: int) -> bool:
	return c == CLASS_DOUBLES_TRICK_ROOM_ATTACKER or c == CLASS_DOUBLES_TRICK_ROOM_SETUP


static func is_class_doubles_utility(c: int) -> bool:
	return c == CLASS_DOUBLES_UTILITY


static func is_class_doubles_team_support(c: int) -> bool:
	return c == CLASS_DOUBLES_TEAM_SUPPORT or c == CLASS_DOUBLES_TOTAL_TEAM_SUPPORT


static func is_class_doubles_total_team_support(c: int) -> bool:
	return c == CLASS_DOUBLES_TOTAL_TEAM_SUPPORT


static func is_class_doubles_specific(c: int) -> bool:
	return c >= CLASS_DOUBLES_ALL_OUT_ATTACKER and c <= CLASS_DOUBLES_TOTAL_TEAM_SUPPORT


static func is_class_doubles_attacker(c: int) -> bool:
	return c == CLASS_DOUBLES_ALL_OUT_ATTACKER or c == CLASS_DOUBLES_TRICK_ROOM_ATTACKER \
			or c == CLASS_DOUBLES_SETUP_ATTACKER


static func is_class_damager(c: int) -> bool:
	return is_class_sweeper(c) or is_class_doubles_attacker(c) or c == CLASS_SWEEPER_SETUP_SCREENS


static func is_class_good_to_taunt(c: int) -> bool:
	return c == CLASS_STALL or c == CLASS_SWEEPER_SETUP_SCREENS or c == CLASS_TEAM_SUPPORT_BATON_PASS \
			or c == CLASS_TEAM_SUPPORT_CLERIC or c == CLASS_TEAM_SUPPORT_SCREENS or c == CLASS_ENTRY_HAZARDS \
			or c == CLASS_DOUBLES_TRICK_ROOM_SETUP or c == CLASS_DOUBLES_UTILITY \
			or c == CLASS_DOUBLES_TEAM_SUPPORT or c == CLASS_DOUBLES_TOTAL_TEAM_SUPPORT


# ================================================================ fighting style prediction
## GetBankFightingStyle (cached per turn in ctx.fighting_style_cache).
static func fighting_style(ctx: BattleContext, bank: int) -> int:
	if bank < 0 or bank >= BattleContext.MAX_BATTLERS:
		return CLASS_NONE
	if ctx.fighting_style_cache[bank] == CLASS_UNCACHED:
		ctx.fighting_style_cache[bank] = predict_bank_fighting_style(ctx, bank)
	return ctx.fighting_style_cache[bank]


static func predict_bank_fighting_style(ctx: BattleContext, bank: int) -> int:
	var ability: int = ctx.b_ability(bank)
	var item_effect: int = ctx.b_item_effect(bank)
	var moves: Array[MoveData] = []

	if ctx.is_dynamaxed(bank):
		var is_raid_boss: bool = ctx.has_battle_type(BattleContext.BATTLE_RAID) and bank == BattleContext.BANK_RAID_BOSS
		for i: int in BattleContext.MAX_MOVES:
			var base: MoveData = ctx.move_at(bank, i)
			if base != null and is_raid_boss and ctx.move_split(base) == STATUS:
				moves.append(base) # Raid Boss can't use Max Guard
			else:
				moves.append(ctx.qm(&"get_max_move", [bank, i]))
		return predict_fighting_style(ctx, moves, ability, item_effect, bank)

	for i: int in BattleContext.MAX_MOVES:
		moves.append(ctx.move_at(bank, i))
	return predict_fighting_style(ctx, moves, ability, item_effect, bank)


## PredictFightingStyle. `bank` = BattleContext.NO_BANK (-1) mirrors C's 0xFF (no battler context).
static func predict_fighting_style(ctx: BattleContext, moves: Array[MoveData], ability: int, item_effect: int, bank: int) -> int:
	var cls: int = CLASS_NONE
	var attack_moves: int = 0
	var entry_hazards: int = 0
	var reflections: int = 0
	var status_moves: int = 0
	var boosting: bool = false
	var healing: bool = false
	var aurora_veil: bool = false
	var phazing: bool = false

	var single: bool
	if bank == BattleContext.NO_BANK:
		single = not ctx.is_double_battle()
	else:
		single = not is_doubles(ctx, bank)

	if single:
		var leech_seed: bool = false
		var protection: bool = false
		var foe_side: int = ctx.side(ctx.foe(bank))
		var own_side: int = ctx.side(bank)

		for move: MoveData in moves:
			if move == null:
				continue
			var effect: int = ctx.move_effect(move)
			var key: StringName = mkey(ctx, move)

			var run_switch: bool = true
			if key == &"BATONPASS":
				if bank != BattleContext.NO_BANK:
					if viable_count_in_range(ctx, bank) > 1:
						cls = CLASS_TEAM_SUPPORT_BATON_PASS
						run_switch = false
					# else: goto MOVE_EFFECT_SWITCH (run the effect switch below)
				else:
					cls = CLASS_TEAM_SUPPORT_BATON_PASS
					run_switch = false

			if run_switch:
				match effect:
					E.ROAR:
						phazing = true # Could be Roar support for breaking setups
					E.HAZE, E.REMOVE_TARGET_STAT_CHANGES:
						cls = CLASS_TEAM_SUPPORT_PHAZING
					E.WISH, E.HEAL_BELL:
						cls = CLASS_TEAM_SUPPORT_CLERIC
					E.REFLECT:
						if key == &"AURORAVEIL":
							if ctx.aurora_veil_timer[own_side] == 0: # don't check Hail: being a Screener helps set up Hail
								aurora_veil = true
						else:
							reflections += 1
					E.LIGHT_SCREEN:
						reflections += 1
					E.LEECH_SEED:
						leech_seed = true
					E.PROTECT:
						protection = true
					E.TRAP, E.MEAN_LOOK:
						cls = CLASS_STALL
					_:
						if ctx.is_choice_item_effect_or_ability(item_effect, ability) \
								or ctx.item_effect_is(item_effect, &"assault_vest"):
							cls = CLASS_SWEEPER_KILL
						elif effect == E.RESTORE_HP or effect == E.MORNING_SUN or effect == E.SWALLOW:
							healing = true

			if cls != CLASS_NONE:
				break # found a class

			if ctx.move_split(move) != STATUS:
				attack_moves += 1

			match effect:
				E.ATTACK_UP, E.DEFENSE_UP, E.SPEED_UP, E.SPECIAL_ATTACK_UP, E.SPECIAL_DEFENSE_UP, E.ACCURACY_UP, \
				E.EVASION_UP, E.ATK_SPATK_UP, E.ATK_ACC_UP, E.DEF_SPD_UP, E.ATTACK_UP_2, E.DEFENSE_UP_2, \
				E.SPEED_UP_2, E.SPECIAL_ATTACK_UP_2, E.SPECIAL_DEFENSE_UP_2, E.ACCURACY_UP_2, E.EVASION_UP_2, \
				E.COSMIC_POWER, E.DRAGON_DANCE, E.CALM_MIND, E.BULK_UP:
					boosting = true
				E.SPIKES:
					match key: # consider hazards already set up
						&"STEALTHROCK":
							if ctx.stealth_rock[foe_side] == 0:
								entry_hazards += 1
						&"TOXICSPIKES":
							if ctx.toxic_spikes[foe_side] < 2:
								entry_hazards += 1
						&"STICKYWEB":
							if ctx.sticky_web[foe_side] == 0:
								entry_hazards += 1
						_:
							if ctx.spikes[foe_side] < 3:
								entry_hazards += 1
				_:
					if ctx.move_split(move) == STATUS:
						status_moves += 1

		if cls == CLASS_NONE:
			if reflections >= 2 or aurora_veil:
				cls = CLASS_SWEEPER_SETUP_SCREENS if attack_moves >= 2 else CLASS_TEAM_SUPPORT_SCREENS
			elif entry_hazards >= 1:
				cls = CLASS_TEAM_SUPPORT_PHAZING if phazing else CLASS_ENTRY_HAZARDS
			elif attack_moves >= 3:
				if boosting:
					cls = CLASS_SWEEPER_SETUP_STATS
				elif status_moves > 0:
					cls = CLASS_SWEEPER_SETUP_STATUS
				elif phazing: # goal is to phaze out when stats are up
					cls = CLASS_SWEEPER_SETUP_STATUS
				else:
					cls = CLASS_SWEEPER_KILL
			elif leech_seed and protection:
				cls = CLASS_STALL
			elif attack_moves >= 2 and (boosting or status_moves > 0 or phazing):
				cls = CLASS_SWEEPER_SETUP_STATS if boosting else CLASS_SWEEPER_SETUP_STATUS
			elif healing:
				cls = CLASS_STALL
			else:
				cls = CLASS_STALL # returns STALL by default
	else: # Doubles
		var has_trick_room: bool = false
		var has_phazing: bool = false
		var has_redirection: bool = false
		var has_team_support: bool = false
		var has_pivot: bool = false
		var has_personal_protect: bool = false
		var has_fake_out: bool = false
		var offensive_boosts: int = 0

		for move: MoveData in moves:
			if move == null:
				continue
			var effect: int = ctx.move_effect(move)
			var key: StringName = mkey(ctx, move)

			if key == &"TRICKROOM":
				has_trick_room = true
			else:
				match effect:
					E.ATTACK_UP, E.SPEED_UP, E.SPECIAL_ATTACK_UP, E.ACCURACY_UP, E.ATTACK_UP_2, E.SPEED_UP_2, \
					E.SPECIAL_ATTACK_UP_2, E.ACCURACY_UP_2, E.DRAGON_DANCE, E.CALM_MIND, E.BULK_UP, E.ATK_ACC_UP:
						offensive_boosts += 1
					E.ATK_SPATK_UP:
						var counts: bool = true
						if key == &"ROTOTILLER":
							if bank == BattleContext.NO_BANK or not ctx.is_of_type(bank, &"grass") or not ctx.is_grounded(bank):
								counts = false # don't boost self
						elif key == &"GEARUP":
							if not (ability == A.PLUS or ability == A.MINUS):
								counts = false
						if counts:
							offensive_boosts += 1
					E.ROAR, E.HAZE, E.REMOVE_TARGET_STAT_CHANGES:
						has_phazing = true
					E.FOLLOW_ME:
						has_redirection = true
					E.REFLECT, E.LIGHT_SCREEN, E.HEAL_BELL, E.SAFEGUARD, E.MIST:
						has_team_support = true
					E.TEAM_EFFECTS:
						if key != &"MAGNETRISE":
							has_team_support = true
					E.BATON_PASS:
						if key != &"BATONPASS": # U-Turn & Volt Switch
							has_pivot = true
					E.SUPERPOWER:
						if ctx.item_effect_is(item_effect, &"eject_pack") and key != &"HYPERSPACEHOLE":
							has_pivot = true
					E.FAKE_OUT:
						if key == &"FAKEOUT":
							has_fake_out = true
					E.PROTECT:
						if key == &"QUICKGUARD" or key == &"WIDEGUARD" or key == &"CRAFTYSHIELD":
							pass # team protect
						elif key == &"MATBLOCK":
							pass
						elif key != &"ENDURE": # the rest of protects
							has_personal_protect = true

			if ctx.move_split(move) != STATUS and key != &"NUZZLE" and key != &"FAKEOUT":
				attack_moves += 1

		var trick_room_item: bool = ctx.item_effect_is(item_effect, &"room_service") \
				or ctx.item_effect_is(item_effect, &"iron_ball") or ctx.item_effect_is(item_effect, &"macho_brace")

		if has_trick_room:
			cls = CLASS_DOUBLES_TRICK_ROOM_SETUP if attack_moves <= 1 else CLASS_DOUBLES_TRICK_ROOM_ATTACKER
		elif has_redirection or (ability == A.INTIMIDATE and has_fake_out) or (has_fake_out and has_pivot):
			cls = CLASS_DOUBLES_UTILITY
		elif has_phazing:
			if attack_moves == 3 or (attack_moves == 2 and has_personal_protect):
				cls = CLASS_DOUBLES_SETUP_ATTACKER
			else:
				cls = CLASS_DOUBLES_PHAZING
		elif attack_moves >= BattleContext.MAX_MOVES or (attack_moves == 3 and has_personal_protect):
			cls = CLASS_DOUBLES_TRICK_ROOM_ATTACKER if trick_room_item else CLASS_DOUBLES_ALL_OUT_ATTACKER
		elif attack_moves + offensive_boosts >= 3 or (attack_moves + offensive_boosts == 2 and has_personal_protect):
			cls = CLASS_DOUBLES_TRICK_ROOM_ATTACKER if trick_room_item else CLASS_DOUBLES_SETUP_ATTACKER
		elif has_team_support:
			cls = CLASS_DOUBLES_TOTAL_TEAM_SUPPORT if attack_moves <= 1 else CLASS_DOUBLES_TEAM_SUPPORT
		else:
			cls = CLASS_DOUBLES_UTILITY # the default class is Utility
	return cls


# ================================================================ doubles target-priority helpers
static func should_prioritize_ko_foes_doubles(ctx: BattleContext, bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_dumb(ctx.thinking.ai_flags):
		return true
	return is_class_doubles_attacker(fighting_style(ctx, bank))


static func should_prioritize_most_damage_doubles(ctx: BattleContext, bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_semi_smart_or_lower(ctx.thinking.ai_flags):
		return true
	if is_class_doubles_attacker(fighting_style(ctx, bank)):
		return (ctx.ai_random() % 4) == 0 # 25% chance this turn
	return false


static func should_prioritize_dangerous_target(ctx: BattleContext, bank: int) -> bool:
	if ctx.side(bank) == BattleContext.SIDE_PLAYER:
		return true
	if AIFlags.is_semi_smart_or_lower(ctx.thinking.ai_flags):
		return false
	return is_class_doubles_attacker(fighting_style(ctx, bank))
