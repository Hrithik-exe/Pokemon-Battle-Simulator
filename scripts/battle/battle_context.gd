class_name BattleContext
extends RefCounted
## Replaces CFRU globals (gBattleMons, gBattleTypeFlags, gNewBS->ai, AI_THINKING_STRUCT).
## Bank indexing matches CFRU: 0 = player left, 1 = opponent left, 2 = player right, 3 = opponent right.
## Everything project-specific lives in the "PROJECT BINDINGS" region; edit only that.

const MAX_BATTLERS: int = 4
const MAX_MOVES: int = 4
const BIT_SIDE: int = 1
const BIT_FLANK: int = 2
const SIDE_PLAYER: int = 0
const SIDE_OPPONENT: int = 1
const UNCACHED: int = -1

# gBattleTypeFlags
const BATTLE_TRAINER: int = 1 << 0
const BATTLE_DOUBLE: int = 1 << 1
const BATTLE_SAFARI: int = 1 << 2
const BATTLE_ROAMER: int = 1 << 3
const BATTLE_TUTORIAL: int = 1 << 4
const BATTLE_FRONTIER: int = 1 << 5
const BATTLE_TOWER: int = 1 << 6 # EREADER_TRAINER | TRAINER_TOWER
const BATTLE_RAID: int = 1 << 7
const BATTLE_SHADOW_WARRIOR: int = 1 << 8
const BATTLE_SCRIPTED_WILD: int = 1 << 9
const BATTLE_LEGENDARY: int = 1 << 10
const BATTLE_TWO_OPPONENTS: int = 1 << 11
const BATTLE_INGAME_PARTNER: int = 1 << 12
const BATTLE_MOCK: int = 1 << 13

# MOVE_LIMITATION_*
const LIMIT_ZEROMOVE: int = 1 << 0
const LIMIT_PP: int = 1 << 1
const LIMIT_TAUNT: int = 1 << 2
const LIMIT_ALL: int = 0xFF

# MOVE_TARGET_*
const TARGET_SELECTED: int = 0
const TARGET_DEPENDS: int = 1 << 0
const TARGET_USER_OR_PARTNER: int = 1 << 1
const TARGET_RANDOM: int = 1 << 2
const TARGET_BOTH: int = 1 << 3
const TARGET_USER: int = 1 << 4
const TARGET_ALL: int = 1 << 5 # foes and ally
const TARGET_OPPONENTS_FIELD: int = 1 << 6
const TARGET_SPREAD: int = TARGET_BOTH | TARGET_ALL

enum MoveSplit { PHYSICAL, SPECIAL, STATUS }
enum Stat { ATTACK, DEFENSE, SPEED, SP_ATTACK, SP_DEFENSE }
const NO_BANK: int = -1
const BANK_RAID_BOSS: int = 1
const GENDERLESS: int = 255
const MON_MALE: int = 0
const MON_FEMALE: int = 254
const ITEM_NONE: int = 0
const TYPE_BLANK: StringName = &"blank"
const BATTLE_LINK: int = 1 << 14
const CHECK_REGULAR_PROTECTION: int = 1 << 0
const TARGET_FOES_AND_ALLY: int = TARGET_ALL
const STAT_STAGE_MIN: int = 0
const STAT_STAGE_NEUTRAL: int = 6
const STAT_STAGE_MAX: int = 12

# STATUS1
const STATUS1_SLEEP: int = 0x7
const STATUS1_POISON: int = 0x8
const STATUS1_BURN: int = 0x10
const STATUS1_FREEZE: int = 0x20
const STATUS1_PARALYSIS: int = 0x40
const STATUS1_TOXIC_POISON: int = 0x80
const STATUS1_TOXIC_COUNTER: int = 0xF00
const STATUS1_PSN_ANY: int = STATUS1_POISON | STATUS1_TOXIC_POISON
const STATUS1_ANY: int = STATUS1_SLEEP | STATUS1_PSN_ANY | STATUS1_BURN | STATUS1_FREEZE | STATUS1_PARALYSIS
const STATUS_ANY: int = STATUS1_ANY

# STATUS2
const STATUS2_CONFUSION: int = 0x7
const STATUS2_FLINCHED: int = 1 << 3
const STATUS2_UPROAR: int = 0x70
const STATUS2_BIDE: int = 0x300
const STATUS2_LOCK_CONFUSE: int = 0xC00
const STATUS2_MULTIPLETURNS: int = 1 << 12
const STATUS2_WRAPPED: int = 0xE000
const STATUS2_INFATUATION: int = 0xF0000
const STATUS2_FOCUS_ENERGY: int = 1 << 20
const STATUS2_TRANSFORMED: int = 1 << 21
const STATUS2_RECHARGE: int = 1 << 22
const STATUS2_RAGE: int = 1 << 23
const STATUS2_SUBSTITUTE: int = 1 << 24
const STATUS2_DESTINY_BOND: int = 1 << 25
const STATUS2_ESCAPE_PREVENTION: int = 1 << 26
const STATUS2_NIGHTMARE: int = 1 << 27
const STATUS2_CURSED: int = 1 << 28
const STATUS2_FORESIGHT: int = 1 << 29
const STATUS2_DEFENSE_CURL: int = 1 << 30
const STATUS2_TORMENT: int = 1 << 31

# STATUS3
const STATUS3_LEECHSEED_BATTLER: int = 0x3
const STATUS3_LEECHSEED: int = 0x4
const STATUS3_ALWAYS_HITS: int = 0x18
const STATUS3_PERISH_SONG: int = 0x20
const STATUS3_ON_AIR: int = 0x40
const STATUS3_UNDERGROUND: int = 0x80
const STATUS3_MINIMIZED: int = 0x100
const STATUS3_CHARGED_UP: int = 0x200
const STATUS3_ROOTED: int = 0x400
const STATUS3_YAWN: int = 0x1800
const STATUS3_IMPRISONED_OTHERS: int = 0x2000
const STATUS3_GRUDGE: int = 0x4000
const STATUS3_CANT_SCORE_A_CRIT: int = 0x8000
const STATUS3_MUDSPORT: int = 0x10000
const STATUS3_WATERSPORT: int = 0x20000
const STATUS3_UNDERWATER: int = 0x40000
const STATUS3_INTIMIDATE_POKES: int = 0x80000
const STATUS3_TRACE: int = 0x100000
const STATUS3_SEMI_INVULNERABLE_ANY: int = STATUS3_ON_AIR | STATUS3_UNDERGROUND | STATUS3_UNDERWATER
const STATUS3_LEVITATING: int = 1 << 21
const STATUS3_TELEKINESIS: int = 1 << 22
const STATUS3_AQUA_RING: int = 1 << 23
const STATUS3_ROOSTING: int = 1 << 24
const STATUS3_ABILITY_SUPPRESSED: int = 1 << 25
const STATUS3_SMACKED_DOWN: int = 1 << 26
const STATUS3_MIRACLE_EYED: int = 1 << 27

# WEATHER
const WEATHER_RAIN_TEMPORARY: int = 1 << 0
const WEATHER_RAIN_DOWNPOUR: int = 1 << 1
const WEATHER_RAIN_PERMANENT: int = 1 << 2
const WEATHER_RAIN_PRIMAL: int = 1 << 3
const STATUS3_SEMI_INVULNERABLE: int = 1 << 6
const STATUS3_LOCKON: int = 1 << 7
const STATUS3_POWER_TRICK: int = 1 << 8
const STATUS3_IMPRISONED: int = 1 << 9
const SIDE_LIGHTSCREEN: int = 1 << 1
const WEATHER_PRIMAL_ANY: int = WEATHER_SUN_PRIMAL | WEATHER_RAIN_PRIMAL
const WEATHER_CIRCUS: int = 1 << 10
const WEATHER_SUN_TEMPORARY: int = 1 << 4
const WEATHER_SUN_PERMANENT: int = 1 << 5
const WEATHER_SUN_PRIMAL: int = 1 << 6
const WEATHER_SANDSTORM_TEMPORARY: int = 1 << 7
const WEATHER_SANDSTORM_PERMANENT: int = 1 << 8
const WEATHER_HAIL_TEMPORARY: int = 1 << 9
const WEATHER_HAIL_PERMANENT: int = 1 << 10
const WEATHER_FOG: int = 1 << 11
const WEATHER_AIR_CURRENT_PRIMAL: int = 1 << 12
const WEATHER_RAIN_ANY: int = WEATHER_RAIN_TEMPORARY | WEATHER_RAIN_DOWNPOUR | WEATHER_RAIN_PERMANENT | WEATHER_RAIN_PRIMAL
const WEATHER_SUN_ANY: int = WEATHER_SUN_TEMPORARY | WEATHER_SUN_PERMANENT | WEATHER_SUN_PRIMAL
const WEATHER_SANDSTORM_ANY: int = WEATHER_SANDSTORM_TEMPORARY | WEATHER_SANDSTORM_PERMANENT
const WEATHER_HAIL_ANY: int = WEATHER_HAIL_TEMPORARY | WEATHER_HAIL_PERMANENT

# TERRAIN
const TERRAIN_NONE: int = 0
const TERRAIN_ELECTRIC: int = 1
const TERRAIN_GRASSY: int = 2
const TERRAIN_MISTY: int = 3
const TERRAIN_PSYCHIC: int = 4

# SIDE statuses
const SIDE_REFLECT: int = 1 << 0
const SIDE_LIGHT_SCREEN: int = 1 << 1
const SIDE_SAFEGUARD: int = 1 << 2
const SIDE_MIST: int = 1 << 3
const SIDE_SPIKES: int = 1 << 4
const SIDE_TOXIC_SPIKES: int = 1 << 5
const SIDE_STEALTH_ROCK: int = 1 << 6
const SIDE_STICKY_WEB: int = 1 << 7
const SIDE_WIDE_GUARD: int = 1 << 8
const SIDE_QUICK_GUARD: int = 1 << 9
const SIDE_MAT_BLOCK: int = 1 << 10
const SIDE_CRAFTY_SHIELD: int = 1 << 11
const SIDE_AURORA_VEIL: int = 1 << 12
const SIDE_TAILWIND: int = 1 << 13
const SIDE_LUCKY_CHANT: int = 1 << 14

# MOVE_RESULT_*
const RESULT_MISSED: int = 1 << 0
const RESULT_SUPER_EFFECTIVE: int = 1 << 1
const RESULT_NOT_VERY_EFFECTIVE: int = 1 << 2
const RESULT_DOESNT_AFFECT_FOE: int = 1 << 3
const RESULT_ONE_HIT_KO: int = 1 << 4
const RESULT_FAILED: int = 1 << 5
const RESULT_FOE_ENDURED: int = 1 << 6
const RESULT_FOE_HUNG_ON: int = 1 << 7
const RESULT_NO_EFFECT: int = RESULT_MISSED | RESULT_DOESNT_AFFECT_FOE | RESULT_FAILED

enum StatStage { ATK, DEF, SPEED, SPATK, SPDEF, ACC, EVASION }
enum ProtectChoice { DONT_PROTECT, PROTECT, PROTECT_LIKELY,USE_PROTECT,
	PROTECT_FROM_FOES,
	PROTECT_FROM_ALLIES }
enum MaxEffect {
	NONE, RAISE_TEAM_ATTACK, RAISE_TEAM_DEFENSE, RAISE_TEAM_SPEED, RAISE_TEAM_SP_ATK, RAISE_TEAM_SP_DEF,
	LOWER_TARGET_ATTACK, LOWER_TARGET_DEFENSE, LOWER_TARGET_SPEED, LOWER_TARGET_SP_ATK, LOWER_TARGET_SP_DEF,
	SUN, RAIN, SANDSTORM, HAIL, ELECTRIC_TERRAIN, GRASSY_TERRAIN, MISTY_TERRAIN, PSYCHIC_TERRAIN,
	VINE_LASH, WILDFIRE, CANNONADE, VOLCALITH, SPORE_FOES, PARALYZE_FOES, POISON_FOES, POISON_PARALYZE_FOES,
	CONFUSE_FOES, CONFUSE_FOES_PAY_DAY, CRIT_PLUS, MEAN_LOOK, AURORA_VEIL, INFATUATE_FOES, RECYCLE_BERRIES,
	POWDER_FOES, STEALTH_ROCK, STEELSURGE, DEFOG, SPITE, GRAVITY, DECREASE_PP, HEAL_TEAM,AROMATHERAPY,
	TORMENT_FOES,
}

## Effect tags used by Phase 1 (first 13) and Phase 2 (rest).
enum MoveEffect {
	NONE, SUPER_FANG, PURSUIT, EXPLOSION, FUTURE_SIGHT, RECHARGE,
	OHKO, COUNTER, MIRROR_COAT, FAKE_OUT, QUASH, SLEEP_TALK, SNORE,
	HIT, SLEEP, POISON_HIT, ABSORB, BURN_HIT, FREEZE_HIT, PARALYZE_HIT, DREAM_EATER, MIRROR_MOVE,
	ATTACK_UP, DEFENSE_UP, SPEED_UP, SPECIAL_ATTACK_UP, SPECIAL_DEFENSE_UP, ACCURACY_UP, EVASION_UP, ALWAYS_HIT,
	ATTACK_DOWN, DEFENSE_DOWN, SPEED_DOWN, SPECIAL_ATTACK_DOWN, SPECIAL_DEFENSE_DOWN, ACCURACY_DOWN, EVASION_DOWN,
	HAZE, BIDE, RAMPAGE, ROAR, MULTI_HIT, CONVERSION, FLINCH_HIT, RESTORE_HP, TOXIC, PAY_DAY, LIGHT_SCREEN,
	TRI_ATTACK, REST, RAZOR_WIND, DRAGON_RAGE, TRAP, HIGH_CRITICAL, DOUBLE_HIT, RECOIL_IF_MISS, MIST,
	FOCUS_ENERGY, RECOIL, CONFUSE,
	ATTACK_UP_2, DEFENSE_UP_2, SPEED_UP_2, SPECIAL_ATTACK_UP_2, SPECIAL_DEFENSE_UP_2, ACCURACY_UP_2, EVASION_UP_2,
	TRANSFORM,
	ATTACK_DOWN_2, DEFENSE_DOWN_2, SPEED_DOWN_2, SPECIAL_ATTACK_DOWN_2, SPECIAL_DEFENSE_DOWN_2, ACCURACY_DOWN_2, EVASION_DOWN_2,
	REFLECT, POISON, PARALYZE,
	ATTACK_DOWN_HIT, DEFENSE_DOWN_HIT, SPEED_DOWN_HIT, SPECIAL_ATTACK_DOWN_HIT, SPECIAL_DEFENSE_DOWN_HIT,
	ACCURACY_DOWN_HIT, EVASION_DOWN_HIT,
	SKY_ATTACK, CONFUSE_HIT, TWINEEDLE, VITAL_THROW, SUBSTITUTE, RAGE, MIMIC, METRONOME, LEECH_SEED, SPLASH,
	DISABLE, LEVEL_DAMAGE, PSYWAVE, ENCORE, PAIN_SPLIT, CONVERSION_2, LOCK_ON, SKETCH, DESTINY_BOND, FLAIL, SPITE,
	FALSE_SWIPE, HEAL_BELL, QUICK_ATTACK, TRIPLE_KICK, THIEF, MEAN_LOOK, NIGHTMARE, MINIMIZE, CURSE, PROTECT,
	SPIKES, FORESIGHT, PERISH_SONG, SANDSTORM, ENDURE, ROLLOUT, SWAGGER, FURY_CUTTER, ATTRACT, RETURN, PRESENT,
	FRUSTRATION, SAFEGUARD, THAW_HIT, MAGNITUDE, BATON_PASS, RAPID_SPIN, SONICBOOM, MORNING_SUN, SYNTHESIS,
	MOONLIGHT, HIDDEN_POWER, RAIN_DANCE, SUNNY_DAY, DEFENSE_UP_HIT, ATTACK_UP_HIT, ALL_STATS_UP_HIT, BELLY_DRUM,
	PSYCH_UP, SKULL_BASH, TWISTER, EARTHQUAKE, GUST, FLINCH_MINIMIZE_HIT, SOLARBEAM, THUNDER, TELEPORT, BEAT_UP,
	SEMI_INVULNERABLE, DEFENSE_CURL, SOFTBOILED, UPROAR, STOCKPILE, SPIT_UP, SWALLOW, HAIL, TORMENT, FLATTER,
	WILL_O_WISP, MEMENTO, FACADE, FOCUS_PUNCH, SMELLINGSALT, FOLLOW_ME, NATURE_POWER, CHARGE, TAUNT, HELPING_HAND,
	TRICK, ROLE_PLAY, WISH, ASSIST, INGRAIN, SUPERPOWER, MAGIC_COAT, RECYCLE, REVENGE, BRICK_BREAK, YAWN,
	KNOCK_OFF, ENDEAVOR, ERUPTION, SKILL_SWAP, IMPRISON, REFRESH, GRUDGE, SNATCH, LOW_KICK, SECRET_POWER,
	DOUBLE_EDGE, TEETER_DANCE, BLAZE_KICK, MUD_SPORT, POISON_FANG, WEATHER_BALL, OVERHEAT, TICKLE, COSMIC_POWER,
	SKY_UPPERCUT, BULK_UP, POISON_TAIL, WATER_SPORT, CALM_MIND, DRAGON_DANCE, CAMOUFLAGE,
	SET_TERRAIN, BAD_POISON_HIT,ATK_SPATK_UP,
	ATK_ACC_UP,
	DEF_SPD_UP,
	EXTREME_EVOBOOST,
	PLAY_NICE,
	VENOM_DRENCH,
	BURN_UP,
	STAT_SWAP_SPLIT,
	ME_FIRST,
	NATURAL_GIFT,
	PLEDGE,
	FIELD_EFFECTS,
	FLING,
	ATTACK_BLOCKERS,
	TYPE_CHANGES,
	HEAL_TARGET,
	TOPSY_TURVY_ELECTRIFY,
	FAIRY_LOCK_HAPPY_HOUR,
	INSTRUCT_AFTER_YOU_QUASH,
	SUCKER_PUNCH,
	TEAM_EFFECTS,
	LAST_RESORT,
	SKY_DROP,
	DAMAGE_SET_TERRAIN,
	POLTERGEIST,
	HIGHER_OFFENSES_DEFENSES_UP_HIT,
	RELIC_SONG,
	FEINT,
	SPECIAL_DEFENSE_DOWN_2_HIT,
	SPEED_UP_1_HIT,
	SPRINGTIDE_STORM,
	EAT_BERRY,
	SMACK_DOWN,
	REMOVE_TARGET_STAT_CHANGES,
	FLAMEBURST
}

enum Ability {
	NONE, STENCH, DRIZZLE, SPEED_BOOST, BATTLE_ARMOR, STURDY, DAMP, LIMBER, SAND_VEIL, STATIC, VOLT_ABSORB,
	WATER_ABSORB, OBLIVIOUS, CLOUD_NINE, COMPOUND_EYES, INSOMNIA, COLOR_CHANGE, IMMUNITY, FLASH_FIRE, SHIELD_DUST,
	OWN_TEMPO, SUCTION_CUPS, INTIMIDATE, SHADOW_TAG, ROUGH_SKIN, WONDER_GUARD, LEVITATE, EFFECT_SPORE, SYNCHRONIZE,
	CLEAR_BODY, NATURAL_CURE, LIGHTNING_ROD, SERENE_GRACE, SWIFT_SWIM, CHLOROPHYLL, ILLUMINATE, TRACE, HUGE_POWER,
	POISON_POINT, INNER_FOCUS, MAGMA_ARMOR, WATER_VEIL, MAGNET_PULL, SOUNDPROOF, RAIN_DISH, SAND_STREAM, PRESSURE,
	THICK_FAT, EARLY_BIRD, FLAME_BODY, RUN_AWAY, KEEN_EYE, HYPER_CUTTER, PICKUP, TRUANT, HUSTLE, CUTE_CHARM, PLUS,
	MINUS, FORECAST, STICKY_HOLD, SHED_SKIN, GUTS, MARVEL_SCALE, LIQUID_OOZE, OVERGROW, BLAZE, TORRENT, SWARM,
	ROCK_HEAD, DROUGHT, ARENA_TRAP, VITAL_SPIRIT, WHITE_SMOKE, PURE_POWER, SHELL_ARMOR, AIR_LOCK, TANGLED_FEET,
	MOTOR_DRIVE, RIVALRY, STEADFAST, SNOW_CLOAK, GLUTTONY, ANGER_POINT, UNBURDEN, HEATPROOF, SIMPLE, DRY_SKIN,
	DOWNLOAD, IRON_FIST, POISON_HEAL, ADAPTABILITY, SKILL_LINK, HYDRATION, SOLAR_POWER, QUICK_FEET, NORMALIZE,
	SNIPER, MAGIC_GUARD, NO_GUARD, STALL, TECHNICIAN, LEAF_GUARD, KLUTZ, MOLD_BREAKER, SUPER_LUCK, AFTERMATH,
	ANTICIPATION, FOREWARN, UNAWARE, TINTED_LENS, FILTER, SLOW_START, SCRAPPY, STORM_DRAIN, ICE_BODY, SOLID_ROCK,
	SNOW_WARNING, HONEY_GATHER, FRISK, RECKLESS, MULTITYPE, FLOWER_GIFT, BAD_DREAMS, PICKPOCKET, SHEER_FORCE,
	CONTRARY, UNNERVE, DEFIANT, DEFEATIST, CURSED_BODY, HEALER, FRIEND_GUARD, WEAK_ARMOR, HEAVY_METAL,
	LIGHT_METAL, MULTISCALE, TOXIC_BOOST, FLARE_BOOST, HARVEST, TELEPATHY, MOODY, OVERCOAT, POISON_TOUCH,
	REGENERATOR, BIG_PECKS, SAND_RUSH, WONDER_SKIN, ANALYTIC, ILLUSION, IMPOSTER, INFILTRATOR, MUMMY, MOXIE,
	JUSTIFIED, RATTLED, MAGIC_BOUNCE, SAP_SIPPER, PRANKSTER, SAND_FORCE, IRON_BARBS, ZEN_MODE, VICTORY_STAR,
	TURBOBLAZE, TERAVOLT, AROMA_VEIL, FLOWER_VEIL, CHEEK_POUCH, PROTEAN, FUR_COAT, MAGICIAN, BULLETPROOF,
	COMPETITIVE, STRONG_JAW, REFRIGERATE, SWEET_VEIL, STANCE_CHANGE, GALE_WINGS, MEGA_LAUNCHER, GRASS_PELT,
	SYMBIOSIS, TOUGH_CLAWS, PIXILATE, GOOEY, AERILATE, PARENTAL_BOND, DARK_AURA, FAIRY_AURA, AURA_BREAK,
	PRIMORDIAL_SEA, DESOLATE_LAND, DELTA_STREAM, STAMINA, WIMP_OUT, EMERGENCY_EXIT, WATER_COMPACTION, MERCILESS,
	SHIELDS_DOWN, STAKEOUT, WATER_BUBBLE, STEELWORKER, BERSERK, SLUSH_RUSH, LONG_REACH, LIQUID_VOICE, TRIAGE,
	GALVANIZE, SURGE_SURFER, SCHOOLING, DISGUISE, BATTLE_BOND, POWER_CONSTRUCT, CORROSION, COMATOSE,
	QUEENLY_MAJESTY, INNARDS_OUT, DANCER, BATTERY, FLUFFY, DAZZLING, SOUL_HEART, TANGLING_HAIR, RECEIVER,
	POWER_OF_ALCHEMY, BEAST_BOOST, RKS_SYSTEM, ELECTRIC_SURGE, PSYCHIC_SURGE, MISTY_SURGE, GRASSY_SURGE,
	FULL_METAL_BODY, SHADOW_SHIELD, PRISM_ARMOR, NEUROFORCE, INTREPID_SWORD, DAUNTLESS_SHIELD, LIBERO, BALL_FETCH,
	COTTON_DOWN, PROPELLER_TAIL, MIRROR_ARMOR, GULP_MISSILE, STALWART, STEAM_ENGINE, PUNK_ROCK, SAND_SPIT,
	ICE_SCALES, RIPEN, ICE_FACE, POWER_SPOT, MIMICRY, SCREEN_CLEANER, STEELY_SPIRIT, PERISH_BODY,
	WANDERING_SPIRIT, GORILLA_TACTICS, NEUTRALIZING_GAS, PASTEL_VEIL, HUNGER_SWITCH, UNSEEN_FIST,
	CURIOUS_MEDICINE, TRANSISTOR, DRAGONS_MAW, CHILLING_NEIGH, GRIM_NEIGH, AS_ONE_ICE, AS_ONE_SHADOW,
}


## AI_ThinkingStruct
class AIThinking:
	extends RefCounted
	var score: Array[int] = [0, 0, 0, 0]
	var sim_rng: Array[int] = [0, 0, 0, 0]
	var ai_flags: int = 0
	var ai_state: int = 0
	var ai_action: int = 0
	var ai_logic_id: int = 0
	var moveset_index: int = 0
	var move_considered: MoveData = null


## struct AIScript (ai_scripts.h): per-attacker/defender snapshot handed to every script.
class AIScriptData:
	extends RefCounted
	var atk_species: int = 0
	var def_species: int = 0
	var atk_ability: int = 0
	var def_ability: int = 0
	var atk_item_effect: int = 0
	var def_item_effect: int = 0
	var def_item: int = 0
	var atk_item: int = 0
	var atk_item_quality: int = 0
	var def_item_quality: int = 0
	var atk_status1: int = 0
	var def_status1: int = 0
	var atk_status2: int = 0
	var def_status2: int = 0
	var atk_status3: int = 0
	var def_status3: int = 0
	var atk_gender: int = 0
	var def_gender: int = 0
	var atk_attack: int = 0
	var atk_defense: int = 0
	var atk_speed: int = 0
	var atk_sp_atk: int = 0
	var atk_sp_def: int = 0
	var def_attack: int = 0
	var def_defense: int = 0
	var def_speed: int = 0
	var def_sp_atk: int = 0
	var def_sp_def: int = 0
	var bank_atk_partner: int = 0
	var bank_def_partner: int = 0
	var atk_partner_ability: int = 0
	var def_partner_ability: int = 0
	var foe1: int = 0
	var foe2: int = 0
	var partner_move: MoveData = null


# ---------------------------------------------------------------- state
var battlers: Array[Battler] = [null, null, null, null]
var battle_type: int = 0
var difficulty: int = AIFlags.Difficulty.NORMAL
var trainer_ai_flags: int = 0
var second_trainer_ai_flags: int = 0
var frontier_ai_flags: int = 0
var smart_wild_flag: bool = false # FLAG_SMART_WILD
var wild_always_smart: bool = false # WILD_ALWAYS_SMART
var trick_room: bool = false

var thinking: AIThinking = AIThinking.new()
var active_battler: int = 0 # gActiveBattler / gBankAttacker
var bank_target: int = 0 # gBankTarget
var chosen_moves: Array[MoveData] = [null, null, null, null] # gChosenMovesByBanks
var move_targets: Array[int] = [0, 1, 2, 3] # gBattleStruct->moveTarget
var player_switched_count: int = 0

var using_desperate_move: Array[bool] = [false, false, false, false]
var sucker_punch_okay: Array[bool] = [false, false, false, false]
var good_to_pivot: Array[bool] = [false, false, false, false]
var calculated_predictions: bool = false
var rand_seed: int = 0

var move_predictions: Array[MoveData] = []
var switch_predictions: PackedByteArray = PackedByteArray()
var previous_move_predictions: Array[MoveData] = []

var _damage: PackedInt32Array = PackedInt32Array()
var _ko1: PackedInt32Array = PackedInt32Array()
var _ko2: PackedInt32Array = PackedInt32Array()
var _can_ko: PackedInt32Array = PackedInt32Array()
var _can_2hko: PackedInt32Array = PackedInt32Array()
var _strongest: Array[MoveData] = []
var _strongest_cached: PackedByteArray = PackedByteArray()
var _goes_first: Array[MoveData] = []
var _goes_first_cached: PackedByteArray = PackedByteArray()

# Optional hooks (leave invalid to use the defaults noted on each).
var hook_move_limitations: Callable = Callable() # (bank:int, flags:int) -> int  extra unusable-slot bits
var hook_temp_gimmick_begin: Callable = Callable() # (bank:int) -> Variant token (null = nothing done)
var hook_temp_gimmick_end: Callable = Callable() # (bank:int, token:Variant) -> void
var hook_update_gimmick_potential: Callable = Callable() # () -> void
var hook_should_dynamax: Callable = Callable() # (bank:int) -> bool
var hook_replace_with_zmove: Callable = Callable() # (atk:int, def:int, move:MoveData) -> MoveData
var hook_adjust_chosen_move: Callable = Callable() # (bank:int, move:MoveData) -> MoveData (Z/Max replacement)
var hook_is_doubles_attacker: Callable = Callable() # (bank:int) -> bool
var hook_secondary_effect_damage: Callable = Callable() # (bank:int) -> int
var hook_damage_halved_at_full_hp: Callable = Callable() # (def:int, move:MoveData, atk:int) -> bool
var hook_extra_hit_needed: Callable = Callable() # (move, atk, def) -> bool  (substitute/Disguise)
var hook_needs_charge_turn: Callable = Callable() # (move, atk) -> bool
var hook_move_will_hit: Callable = Callable() # (move, atk, def) -> bool
var hook_damaging_move_unusable: Callable = Callable() # (move, atk, def) -> bool
var hook_range_move_can_hurt_partner: Callable = Callable() # (move, atk, partner) -> bool
var hook_high_chance_immobilized: Callable = Callable() # (bank:int) -> bool
var hook_should_switch: Callable = Callable() # (bank:int) -> bool        (ai_switching.c equivalent)
var hook_pick_switch_target: Callable = Callable() # (bank:int) -> int party index, -1 = none
var hook_should_use_item: Callable = Callable() # (bank:int) -> Variant item (null = none)
var hook_should_use_gimmick: Callable = Callable() # (bank:int, target:int, move:MoveData) -> bool

# ---- field / battle state (Phase 2)
var weather: int = 0
var terrain: int = TERRAIN_NONE
var trick_room_timer: int = 0
var gravity_active: bool = false
var mud_sport_active: bool = false
var water_sport_active: bool = false
var magic_room_active: bool = false
var wonder_room_active: bool = false
var ion_deluge_active: bool = false
var fairy_lock_active: bool = false
var weight_speed_battle: bool = false
var battle_circus_terrain: bool = false
var used_happy_hour: bool = false
var ai_okay_with_suicide: bool = false
var bag_disabled: bool = false
var no_catching_flag: bool = false
var ai_try_to_kill_rate: int = 0 # 0 disables the AI_TRY_TO_KILL_RATE block
var random_turn_number: int = 0
var safari_escape_factor: int = 0
var global_last_used_move: MoveData = null

# per side (index = side())
var side_statuses: Array[int] = [0, 0]
var spikes: Array[int] = [0, 0]
var toxic_spikes: Array[int] = [0, 0]
var stealth_rock: Array[int] = [0, 0]
var sticky_web: Array[int] = [0, 0]
var aurora_veil_timer: Array[int] = [0, 0]
var lucky_chant_timer: Array[int] = [0, 0]

# per bank (index = bank)
var encore_timer: Array[int] = [0, 0, 0, 0]
var disable_timer: Array[int] = [0, 0, 0, 0]
var embargo_timer: Array[int] = [0, 0, 0, 0]
var magnet_rise_timer: Array[int] = [0, 0, 0, 0]
var heal_block_timer: Array[int] = [0, 0, 0, 0]
var throat_chop_timer: Array[int] = [0, 0, 0, 0]
var future_sight_counter: Array[int] = [0, 0, 0, 0]
var stockpile_counter: Array[int] = [0, 0, 0, 0]
var wish_counter: Array[int] = [0, 0, 0, 0]
var destiny_bond_counter: Array[int] = [0, 0, 0, 0]
var raid_shields: Array[int] = [0, 0, 0, 0]
var sure_hit_bank: Array[int] = [NO_BANK, NO_BANK, NO_BANK, NO_BANK]
var power_shifted: Array[bool] = [false, false, false, false]
var last_used_moves: Array[MoveData] = [null, null, null, null]
var last_resulting_moves: Array[MoveData] = [null, null, null, null]
var used_move_keys: Array[Dictionary] = [{}, {}, {}, {}]

# ---- registries (filled via register_* below)
var _defaults_built: bool = false
var _move_tags: Dictionary = {}
var _ability_tags: Dictionary = {}
var _item_tags: Dictionary = {}
var _species_tags: Dictionary = {}
var _effect_tables: Dictionary = {}

# ---- Phase 2 hooks
var hook_increase_doubles_damage_viability: Callable = Callable() # (v:int, atk:int, def:int, move:MoveData) -> int
var hook_get_ai_ability: Callable = Callable() # (bank:int, other:int, move:MoveData) -> int
var hook_move_key: Callable = Callable() # (move:MoveData) -> String/StringName
var hook_move_has_tag: Callable = Callable() # (move:MoveData, tag:StringName) -> bool
var hook_move_type: Callable = Callable() # (atk:int, move:MoveData) -> type name
var hook_type_name: Callable = Callable() # (type:Variant) -> String/StringName (lowercase)
var hook_item_effect_is: Callable = Callable() # (item_effect:int, tag:StringName) -> bool
var hook_calc_move_split: Callable = Callable() # (move, atk, def) -> int
var hook_base_move_target: Callable = Callable() # (move, atk) -> int
var hook_ai_special_type_calc: Callable = Callable() # (move, atk, def) -> int RESULT_* flags
var hook_is_grounded: Callable = Callable() # (bank:int) -> bool
var hook_is_trapped: Callable = Callable() # (bank:int, switching:bool) -> bool
var hook_should_protect: Callable = Callable() # (atk:int, def:int, move:MoveData) -> int ProtectChoice
var hook_is_mon_shiny: Callable = Callable() # (bank:int) -> bool
var hook_stat_stage: Callable = Callable() # (bank:int, stat:int StatStage) -> int 0..12
var hook_max_move_effect: Callable = Callable() # (move:MoveData) -> int MaxEffect
var hook_calc_secondary_effect_chance: Callable = Callable() # (bank:int, move:MoveData, ability:int) -> int


func _init() -> void:
	reset_all_caches()


# ---------------------------------------------------------------- AI HOOK DISPATCH + PARTY BINDINGS
## name:StringName -> Callable. Unregistered queries return neutral defaults.
var ai_hooks: Dictionary = {}
var parties: Array[Array] = [[], []] # per side (bank & BIT_SIDE)
var fighting_style_cache: Array[int] = [0xFF, 0xFF, 0xFF, 0xFF]


func _hook(name: StringName, args: Array) -> Variant:
	var c: Variant = ai_hooks.get(name)
	if c is Callable and (c as Callable).is_valid():
		return (c as Callable).callv(args)
	return null


func q(name: StringName, args: Array = []) -> Variant:
	return _hook(name, args)


func qb(name: StringName, args: Array = []) -> bool:
	var r: Variant = _hook(name, args)
	return r != null and bool(r)


func qi(name: StringName, args: Array = []) -> int:
	var r: Variant = _hook(name, args)
	return int(r) if r != null else 0


func qn(name: StringName, args: Array = []) -> StringName:
	var r: Variant = _hook(name, args)
	if r != null:
		return StringName(str(r))
	return &"DONT_PIVOT" if name == &"should_pivot" else &""


func qm(name: StringName, args: Array = []) -> MoveData:
	var r: Variant = _hook(name, args)
	return r as MoveData if r is MoveData else null


func qv(name: StringName, v: int, args: Array = []) -> int:
	var r: Variant = _hook(name, args)
	return int(r) if r != null else v


func qa(name: StringName, state: Object, args: Array = []) -> bool:
	var c: Variant = ai_hooks.get(name)
	if c is Callable and (c as Callable).is_valid():
		var r: Variant = (c as Callable).callv([state] + args)
		return r != null and bool(r)
	return false


func party_of(bank: int) -> Array:
	return parties[bank & BIT_SIDE]


func party_range(bank: int) -> Vector2i:
	return Vector2i(0, parties[bank & BIT_SIDE].size())


func b_status(bank: int) -> int:
	return b_status1(bank)


func side_timer(name: StringName, side_idx: int) -> int:
	match name:
		&"aurora_veil", &"AURORA_VEIL":
			return aurora_veil_timer[side_idx]
		&"lucky_chant", &"LUCKY_CHANT":
			return lucky_chant_timer[side_idx]
	return 0


func can_stat_be_lowered(_stat: int, _target: int, _source: int, _target_ability: int) -> bool:
	return true


func recalc_strongest_move_ignoring(atk: int, def: int, _ignored: MoveData) -> void:
	var k: int = _i2(atk, def)
	if k < _strongest_cached.size():
		_strongest_cached[k] = 0



# ---------------------------------------------------------------- AI CALL STUBS (override via ai_hooks[name])
func ability_on_field(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"ability_on_field", [a0])
	return r != null and bool(r)

func actual_ability(a0: Variant = null) -> int:
	var r: Variant = _hook(&"actual_ability", [a0])
	return int(r) if r != null else 0

func actual_species_weight(a0: Variant = null, a1: Variant = null, a2: Variant = null, a3: Variant = null, a4: Variant = null) -> int:
	var r: Variant = _hook(&"actual_species_weight", [a0, a1, a2, a3, a4])
	return int(r) if r != null else 0

func any_stat_is_raised(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"any_stat_is_raised", [a0])
	return r != null and bool(r)

func bank_has_tailwind(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"bank_has_tailwind", [a0])
	return r != null and bool(r)

func bank_on_field_has_evaporate() -> bool:
	var r: Variant = _hook(&"bank_on_field_has_evaporate", [])
	return r != null and bool(r)

func bank_side_has_mist(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"bank_side_has_mist", [a0])
	return r != null and bool(r)

func bank_side_has_safeguard(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"bank_side_has_safeguard", [a0])
	return r != null and bool(r)

func battler_types(bank: int) -> Array[StringName]:
	var out: Array[StringName] = [TYPE_BLANK, TYPE_BLANK, TYPE_BLANK]
	if b_present(bank):
		for i: int in range(mini(3, battlers[bank].types.size())):
			var t: StringName = type_to_name(battlers[bank].types[i])
			out[i] = t if t != &"" else TYPE_BLANK
	return out

func bypasses_screens(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"bypasses_screens", [a0])
	return r != null and bool(r)

func can_belch(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"can_belch", [a0])
	return r != null and bool(r)

func can_fling(a0: Variant = null, a1: Variant = null, a2: Variant = null, a3: Variant = null) -> bool:
	var r: Variant = _hook(&"can_fling", [a0, a1, a2, a3])
	return r != null and bool(r)

func can_knock_off_item(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"can_knock_off_item", [a0])
	return r != null and bool(r)

func can_knock_out_without_move(a0: Variant = null, a1: Variant = null, a2: Variant = null, a3: Variant = null) -> bool:
	var r: Variant = _hook(&"can_knock_out_without_move", [a0, a1, a2, a3])
	return r != null and bool(r)

func can_last_move_not_be_encored(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"can_last_move_not_be_encored", [a0])
	return r != null and bool(r)

func can_rest(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"can_rest", [a0])
	return r != null and bool(r)

func can_swap_items(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"can_swap_items", [a0, a1])
	return r != null and bool(r)

func can_transfer_item(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"can_transfer_item", [a0, a1])
	return r != null and bool(r)

func can_use_last_resort(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"can_use_last_resort", [a0])
	return r != null and bool(r)

func check_contact(a0: Variant = null, a1: Variant = null, a2: Variant = null) -> bool:
	var r: Variant = _hook(&"check_contact", [a0, a1, a2])
	return r != null and bool(r)

func choiced_move(a0: Variant = null) -> MoveData:
	var r: Variant = _hook(&"choiced_move", [a0])
	return r as MoveData if r is MoveData else null

func count_banks_negative_stat_stages(a0: Variant = null) -> int:
	var r: Variant = _hook(&"count_banks_negative_stat_stages", [a0])
	return int(r) if r != null else 0

func count_banks_positive_stat_stages(a0: Variant = null) -> int:
	var r: Variant = _hook(&"count_banks_positive_stat_stages", [a0])
	return int(r) if r != null else 0

func count_useful_boosts(a0: Variant = null) -> int:
	var r: Variant = _hook(&"count_useful_boosts", [a0])
	return int(r) if r != null else 0

func count_useful_debuffs(a0: Variant = null) -> int:
	var r: Variant = _hook(&"count_useful_debuffs", [a0])
	return int(r) if r != null else 0

func curse_damage(a0: Variant = null) -> int:
	var r: Variant = _hook(&"curse_damage", [a0])
	return int(r) if r != null else 0

func damaging_move_type_in_moveset(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"damaging_move_type_in_moveset", [a0, a1])
	return r != null and bool(r)

func effect_or_hit(a0: Variant = null) -> int:
	var r: Variant = _hook(&"effect_or_hit", [a0])
	return int(r) if r != null else 0

func fling_effect(a0: Variant = null) -> StringName:
	var r: Variant = _hook(&"fling_effect", [a0])
	return StringName(str(r)) if r != null else &""

func get_camouflage_type() -> StringName:
	var r: Variant = _hook(&"get_camouflage_type", [])
	return StringName(str(r)) if r != null else &""

func get_nature_power_move() -> MoveData:
	var r: Variant = _hook(&"get_nature_power_move", [])
	return r as MoveData if r is MoveData else null

func has_consumed_berry(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"has_consumed_berry", [a0])
	return r != null and bool(r)

func has_consumed_item(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"has_consumed_item", [a0])
	return r != null and bool(r)

func has_mon_to_switch_to(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"has_mon_to_switch_to", [a0])
	return r != null and bool(r)

func has_other_party_member(bank: int) -> bool:
	return viable_mon_count_from_bank(bank) > 1

func has_protection_move_in_moveset(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"has_protection_move_in_moveset", [a0, a1])
	return r != null and bool(r)

func has_snatchable_move(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"has_snatchable_move", [a0])
	return r != null and bool(r)

func has_used_move_with_effect(bank: int, effect: int) -> bool:
	if bank < 0 or bank >= MAX_BATTLERS:
		return false
	for k: Variant in used_move_keys[bank].keys():
		var mv: MoveData = last_used_moves[bank]
		if mv != null and move_effect(mv) == effect:
			return true
	return false

func hazard_clearing_move_in_moveset_that_affects(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"hazard_clearing_move_in_moveset_that_affects", [a0, a1])
	return r != null and bool(r)

func is_ability_suppressed(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_ability_suppressed", [a0])
	return r != null and bool(r)

func is_affected_by_shadow_shield_battle(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_affected_by_shadow_shield_battle", [a0])
	return r != null and bool(r)

func is_any_max_move(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_any_max_move", [a0])
	return r != null and bool(r)

func is_berry_item(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_berry_item", [a0])
	return r != null and bool(r)

func is_blank_type(t: Variant) -> bool:
	return t == null or StringName(str(t)) == &"" or StringName(str(t)) == TYPE_BLANK

func is_current_weather_partners_weather(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"is_current_weather_partners_weather", [a0, a1])
	return r != null and bool(r)

func is_first_turn(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_first_turn", [a0])
	return r != null and bool(r)

func is_floating_with_magnetism(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_floating_with_magnetism", [a0])
	return r != null and bool(r)

func is_in_air(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_in_air", [a0])
	return r != null and bool(r)

func is_laser_focused(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_laser_focused", [a0])
	return r != null and bool(r)

func is_max_hp(bank: int) -> bool:
	return b_present(bank) and b_hp(bank) >= b_max_hp(bank)

func is_mega_zmove_banned_battle() -> bool:
	var r: Variant = _hook(&"is_mega_zmove_banned_battle", [])
	return r != null and bool(r)

func is_moxie_ability(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_moxie_ability", [a0])
	return r != null and bool(r)

func is_plus_minus_ability(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_plus_minus_ability", [a0])
	return r != null and bool(r)

func is_shadow_shield_battle() -> bool:
	var r: Variant = _hook(&"is_shadow_shield_battle", [])
	return r != null and bool(r)

func is_sucker_punch_okay_to_use_this_round(a0: Variant = null, a1: Variant = null, a2: Variant = null) -> bool:
	var r: Variant = _hook(&"is_sucker_punch_okay_to_use_this_round", [a0, a1, a2])
	return r != null and bool(r)

func is_switching_out(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_switching_out", [a0])
	return r != null and bool(r)

func is_taking_secondary_damage(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"is_taking_secondary_damage", [a0, a1])
	return r != null and bool(r)

func is_taunted(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_taunted", [a0])
	return r != null and bool(r)

func is_trapped_by_no_retreat(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_trapped_by_no_retreat", [a0])
	return r != null and bool(r)

func is_type_z_crystal(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"is_type_z_crystal", [a0, a1])
	return r != null and bool(r)

func is_z_move(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"is_z_move", [a0])
	return r != null and bool(r)

func item_quality_matches_move_type(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"item_quality_matches_move_type", [a0, a1])
	return r != null and bool(r)

func last_printed_move(bank: int, _a1: Variant = null) -> MoveData:
	return last_used_moves[bank] if bank >= 0 and bank < MAX_BATTLERS else null

func last_taken_move_from(a0: Variant = null, a1: Variant = null) -> MoveData:
	var r: Variant = _hook(&"last_taken_move_from", [a0, a1])
	return r as MoveData if r is MoveData else null

func last_used_move(bank: int, _a1: Variant = null) -> MoveData:
	return last_used_moves[bank] if bank >= 0 and bank < MAX_BATTLERS else null

func last_used_type_none(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"last_used_type_none", [a0])
	return r != null and bool(r)

func leech_seed_damage(a0: Variant = null) -> int:
	var r: Variant = _hook(&"leech_seed_damage", [a0])
	return int(r) if r != null else 0

func magic_coatable_moves_in_moveset(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"magic_coatable_moves_in_moveset", [a0])
	return r != null and bool(r)

func main_stats_maxed(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"main_stats_maxed", [a0])
	return r != null and bool(r)

func move_base_type(move: MoveData) -> StringName:
	return move.type if move != null else &""

func move_in_moveset_with_accuracy_less_than(a0: Variant = null, a1: Variant = null, a2: Variant = null, a3: Variant = null) -> bool:
	var r: Variant = _hook(&"move_in_moveset_with_accuracy_less_than", [a0, a1, a2, a3])
	return r != null and bool(r)

func move_type_in_moveset(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"move_type_in_moveset", [a0, a1])
	return r != null and bool(r)

func nightmare_damage(a0: Variant = null) -> int:
	var r: Variant = _hook(&"nightmare_damage", [a0])
	return int(r) if r != null else 0

func party_member_statused(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"party_member_statused", [a0, a1])
	return r != null and bool(r)

func physical_move_in_moveset(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"physical_move_in_moveset", [a0])
	return r != null and bool(r)

func poison_damage(a0: Variant = null, a1: Variant = null) -> int:
	var r: Variant = _hook(&"poison_damage", [a0, a1])
	return int(r) if r != null else 0

func pokemon_on_side_speed_average(a0: Variant = null) -> int:
	var r: Variant = _hook(&"pokemon_on_side_speed_average", [a0])
	return int(r) if r != null else 0

func previous_move_prediction(a0: Variant = null, a1: Variant = null) -> MoveData:
	var r: Variant = _hook(&"previous_move_prediction", [a0, a1])
	return r as MoveData if r is MoveData else null

func protect_uses(a0: Variant = null) -> int:
	var r: Variant = _hook(&"protect_uses", [a0])
	return int(r) if r != null else 0

func should_court_change(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"should_court_change", [a0, a1])
	return r != null and bool(r)

func should_jungle_healing_fail(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"should_jungle_healing_fail", [a0])
	return r != null and bool(r)

func should_lunar_blessing_fail(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"should_lunar_blessing_fail", [a0])
	return r != null and bool(r)

func sound_move_in_moveset(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"sound_move_in_moveset", [a0])
	return r != null and bool(r)

func species_has_tag(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"species_has_tag", [a0, a1])
	return r != null and bool(r)

func stat_stage(bank: int, stat: int) -> int:
	var r: Variant = _hook(&"stat_stage", [bank, stat])
	return int(r) if r != null else STAT_STAGE_NEUTRAL

func stats_maxed(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"stats_maxed", [a0])
	return r != null and bool(r)

func team_fully_healed_minus_bank(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"team_fully_healed_minus_bank", [a0])
	return r != null and bool(r)

func trap_damage(a0: Variant = null) -> int:
	var r: Variant = _hook(&"trap_damage", [a0])
	return int(r) if r != null else 0

func viable_mon_count_from_bank(bank: int) -> int:
	var n: int = 0
	for m: Variant in party_of(bank):
		if m != null and int(m.hp) > 0:
			n += 1
	return n

func will_faint_from_secondary_damage(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"will_faint_from_secondary_damage", [a0])
	return r != null and bool(r)

func will_faint_from_weather_soon(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"will_faint_from_weather_soon", [a0])
	return r != null and bool(r)

func will_poltergeist_fail(a0: Variant = null, a1: Variant = null) -> bool:
	var r: Variant = _hook(&"will_poltergeist_fail", [a0, a1])
	return r != null and bool(r)

func zmove_used(a0: Variant = null) -> bool:
	var r: Variant = _hook(&"zmove_used", [a0])
	return r != null and bool(r)

# ---------------------------------------------------------------- PROJECT BINDINGS
func b_present(bank: int) -> bool:
	return bank >= 0 and bank < MAX_BATTLERS and battlers[bank] != null


func b_hp(bank: int) -> int:
	return battlers[bank].hp if b_present(bank) else 0


func b_max_hp(bank: int) -> int:
	return battlers[bank].max_hp if b_present(bank) else 0


func b_level(bank: int) -> int:
	return battlers[bank].level


func move_at(bank: int, slot: int) -> MoveData:
	if not b_present(bank) or slot < 0 or slot >= MAX_MOVES or slot >= battlers[bank].moves.size():
		return null
	return battlers[bank].moves[slot]


func b_pp(bank: int, slot: int) -> int:
	return battlers[bank].pp[slot]


func b_speed(bank: int) -> int: # SpeedCalc
	return battlers[bank].effective_speed()


func b_species(bank: int) -> int:
	return battlers[bank].species


func b_ability(bank: int) -> int:
	return battlers[bank].ability


func b_item(bank: int) -> int:
	return battlers[bank].held_item


func b_item_effect(bank: int) -> int:
	return battlers[bank].item_effect


func b_item_quality(bank: int) -> int:
	return battlers[bank].item_quality


func b_status1(bank: int) -> int:
	return battlers[bank].status1


func b_status2(bank: int) -> int:
	return battlers[bank].status2


func b_status3(bank: int) -> int:
	return battlers[bank].status3


func b_gender(bank: int) -> int:
	return battlers[bank].gender


func b_stat(bank: int, stat: int) -> int:
	var b: Battler = battlers[bank]
	match stat:
		Stat.ATTACK:
			return b.attack
		Stat.DEFENSE:
			return b.defense
		Stat.SPEED:
			return b.effective_speed()
		Stat.SP_ATTACK:
			return b.sp_attack
		Stat.SP_DEFENSE:
			return b.sp_defense
		_:
			return 0


func b_is_asleep(bank: int) -> bool:
	return battlers[bank].is_asleep()


func b_must_recharge(bank: int) -> bool: # STATUS2_RECHARGE or Truant counter
	return battlers[bank].must_recharge


func b_locked_move(bank: int) -> MoveData: # STATUS2_MULTIPLETURNS lock; null if none
	return battlers[bank].locked_move


func b_semi_invulnerable(bank: int) -> bool:
	return battlers[bank].is_semi_invulnerable


func b_is_mega_or_dynamaxed(bank: int) -> bool:
	return battlers[bank].is_mega or battlers[bank].is_dynamaxed


func b_always_smart_species(bank: int) -> bool: # Mega/Primal/Ultra/Hoopa-Unbound style species
	return battlers[bank].is_always_smart_species


func b_smart_wild_species(bank: int) -> bool: # gSpecialSpeciesFlags[species].smartWild
	return battlers[bank].is_smart_wild_species


func move_split(move: MoveData) -> int:
	return move.category


func move_target(move: MoveData) -> int:
	return move.target


func move_effect(move: MoveData) -> int:
	return move.effect


func move_power(move: MoveData) -> int:
	return move.power


func move_accuracy(move: MoveData) -> int: # 0 = never misses
	return move.accuracy


func move_priority(bank: int, move: MoveData) -> int: # PriorityCalc
	return move.priority


func type_multiplier(move: MoveData, defender_bank: int) -> float:
	return TypeChart.get_multiplier(move.type, battlers[defender_bank].types)


func raw_damage(move: MoveData, atk: int, def: int) -> int: # AI_CalcDmg (non-random / max-roll per your DamageCalc)
	return DamageCalc.calculate(battlers[atk], battlers[def], move, self)


# ---------------------------------------------------------------- bank helpers
func side(bank: int) -> int:
	return bank & BIT_SIDE


func partner(bank: int) -> int:
	return bank ^ BIT_FLANK


func foe(bank: int) -> int:
	return (bank & BIT_SIDE) ^ BIT_SIDE


func is_alive(bank: int) -> bool:
	return b_present(bank) and battlers[bank].hp > 0


func has_battle_type(flag: int) -> bool:
	return (battle_type & flag) != 0


func is_double_battle() -> bool:
	return has_battle_type(BATTLE_DOUBLE)


func is_trainer_battle() -> bool:
	return has_battle_type(BATTLE_TRAINER)


func is_player_in_control(bank: int) -> bool:
	return side(bank) == SIDE_PLAYER and not has_battle_type(BATTLE_MOCK)


func is_status_move(move: MoveData) -> bool:
	return move != null and move_split(move) == MoveSplit.STATUS


func find_move_slot(move: MoveData, bank: int) -> int:
	if move == null:
		return MAX_MOVES
	for i: int in MAX_MOVES:
		if move_at(bank, i) == move:
			return i
	return MAX_MOVES


func moveset_has_effect(effect: int, bank: int) -> bool:
	for i: int in MAX_MOVES:
		var m: MoveData = move_at(bank, i)
		if m != null and move_effect(m) == effect:
			return true
	return false


func moveset_has_move(move: MoveData, bank: int) -> bool:
	return find_move_slot(move, bank) < MAX_MOVES


# ---------------------------------------------------------------- RNG / viability
func seed_ai_rng() -> void:
	rand_seed = randi()


## AIRandom(): 32-bit LCG, returns upper 16 bits (CFRU); plain RNG in mock (AI vs AI) battles.
func ai_random() -> int:
	if has_battle_type(BATTLE_MOCK):
		return randi() & 0xFFFF
	rand_seed = (1103515245 * rand_seed + 24691) & 0xFFFFFFFF
	return (rand_seed >> 16) & 0xFFFF


## IncreaseViability: caps at 255.
func increase_viability(viability: int, amount: int) -> int:
	return mini(viability + amount, AIFlags.MAX_VIABILITY)


## DecreaseViability: amount doubles in doubles; floors at 0.
func decrease_viability(viability: int, amount: int) -> int:
	if is_double_battle():
		amount *= 2
	if amount > viability:
		return 0
	return viability - amount


# ---------------------------------------------------------------- move limitations / gimmicks
func should_ai_dynamax(bank: int) -> bool:
	return hook_should_dynamax.is_valid() and bool(hook_should_dynamax.call(bank))


func adjust_limitation_flags_for_ai(bank: int) -> int:
	if should_ai_dynamax(bank):
		return LIMIT_ZEROMOVE | LIMIT_PP | LIMIT_TAUNT
	return LIMIT_ALL


## CheckMoveLimitations: bit i set => slot i unusable.
func check_move_limitations(bank: int, flags: int) -> int:
	var mask: int = 0
	for i: int in MAX_MOVES:
		if move_at(bank, i) == null:
			mask |= 1 << i
		elif (flags & LIMIT_PP) != 0 and b_pp(bank, i) == 0:
			mask |= 1 << i
	if hook_move_limitations.is_valid():
		mask |= int(hook_move_limitations.call(bank, flags))
	return mask


func try_replace_with_zmove(atk: int, def: int, move: MoveData) -> MoveData:
	if hook_replace_with_zmove.is_valid():
		return hook_replace_with_zmove.call(atk, def, move) as MoveData
	return move


func is_doubles_attacker(bank: int) -> bool:
	return hook_is_doubles_attacker.is_valid() and bool(hook_is_doubles_attacker.call(bank))


# ---------------------------------------------------------------- predictions
func _i2(atk: int, def: int) -> int:
	return atk * MAX_BATTLERS + def


func _i3(atk: int, def: int, slot: int) -> int:
	return (atk * MAX_BATTLERS + def) * MAX_MOVES + slot


func store_move_prediction(atk: int, def: int, move: MoveData) -> void:
	move_predictions[_i2(atk, def)] = move
	switch_predictions[_i2(atk, def)] = 0


func store_switch_prediction(atk: int, def: int) -> void:
	move_predictions[_i2(atk, def)] = null
	switch_predictions[_i2(atk, def)] = 1


## IsValidMovePrediction: null when no move predicted or switch predicted.
func valid_move_prediction(atk: int, def: int) -> MoveData:
	if switch_predictions[_i2(atk, def)] == 1:
		return null
	return move_predictions[_i2(atk, def)]


func is_predicted_to_switch(atk: int, def: int) -> bool:
	return switch_predictions[_i2(atk, def)] == 1


func clear_move_predictions() -> void:
	for i: int in MAX_BATTLERS * MAX_BATTLERS:
		previous_move_predictions[i] = move_predictions[i]
		move_predictions[i] = null
		switch_predictions[i] = 0


func get_ai_chosen_move(atk: int, def: int) -> MoveData:
	var move: MoveData = chosen_moves[atk]
	if move == null:
		return valid_move_prediction(atk, def)
	if hook_adjust_chosen_move.is_valid():
		return hook_adjust_chosen_move.call(atk, move) as MoveData
	return move


# ---------------------------------------------------------------- ordering
func move_would_hit_before_other_move(move_atk: MoveData, atk: int, move_def: MoveData, def: int) -> bool:
	if move_def == null:
		if move_atk != null and move_priority(atk, move_atk) > 0:
			return true
	else:
		var atk_pr: int = move_priority(atk, move_atk) if move_atk != null else 0
		var def_pr: int = move_priority(def, move_def)
		if atk_pr > def_pr:
			return true
		if def_pr > atk_pr:
			return false
	var atk_speed: int = b_speed(atk)
	var def_speed: int = b_speed(def)
	if trick_room:
		var tmp: int = def_speed
		def_speed = atk_speed
		atk_speed = tmp
	return atk_speed > def_speed


func move_would_hit_first(move: MoveData, atk: int, def: int) -> bool:
	return move_would_hit_before_other_move(move, atk, valid_move_prediction(def, atk), def)


func move_will_hit(move: MoveData, atk: int, def: int) -> bool:
	if hook_move_will_hit.is_valid():
		return bool(hook_move_will_hit.call(move, atk, def))
	return move_accuracy(move) == 0


func calc_ai_accuracy(move: MoveData, _atk: int, _def: int) -> int:
	var acc: int = move_accuracy(move)
	return 100 if acc == 0 else acc


func is_incapacitated(bank: int) -> bool: # IsBankIncapacitated (asleep and cannot act, recharging)
	return b_is_asleep(bank) or b_must_recharge(bank)


func high_chance_of_being_immobilized(bank: int) -> bool:
	return hook_high_chance_immobilized.is_valid() and bool(hook_high_chance_immobilized.call(bank))


func range_move_can_hurt_partner(move: MoveData, atk: int, partner_bank: int) -> bool:
	return hook_range_move_can_hurt_partner.is_valid() and bool(hook_range_move_can_hurt_partner.call(move, atk, partner_bank))


# ---------------------------------------------------------------- damage / KO helpers
func _damage_unusable(move: MoveData, atk: int, def: int) -> bool:
	if hook_damaging_move_unusable.is_valid():
		return bool(hook_damaging_move_unusable.call(move, atk, def))
	return type_multiplier(move, def) <= 0.0


func _secondary_damage(bank: int) -> int:
	return int(hook_secondary_effect_damage.call(bank)) if hook_secondary_effect_damage.is_valid() else 0


func _halved_at_full_hp(def: int, move: MoveData, atk: int) -> bool:
	return hook_damage_halved_at_full_hp.is_valid() and bool(hook_damage_halved_at_full_hp.call(def, move, atk))


## AdjustFinalAIDamageForNumHits
func _adjust_damage_for_hits(dmg: int, move: MoveData, atk: int, def: int, num_hits: int) -> int:
	var first_turn: int = dmg
	var end_turn: int = _secondary_damage(def) * (num_hits - 1)
	var extra_hits: int = num_hits - 1
	if _halved_at_full_hp(def, move, atk):
		dmg *= 2
	return first_turn + dmg * extra_hits + end_turn


func _predicted_counter_damage(move: MoveData, atk: int, def: int) -> int:
	var predicted: MoveData = valid_move_prediction(def, atk)
	if predicted == null:
		return 0
	var wanted: int = MoveSplit.PHYSICAL if move_effect(move) == MoveEffect.COUNTER else MoveSplit.SPECIAL
	if move_split(predicted) != wanted:
		return 0
	return get_final_damage(predicted, def, atk, 1) * 2


## CalcFinalAIMoveDamage
func calc_final_damage(move: MoveData, atk: int, def: int, num_hits: int) -> int:
	if move == null or num_hits == 0 or move_power(move) == 0:
		return 0
	if move_split(move) != MoveSplit.STATUS and _damage_unusable(move, atk, def):
		return 0
	match move_effect(move):
		MoveEffect.OHKO:
			if not is_player_in_control(atk) or move_will_hit(move, atk, def):
				return b_hp(def)
			return 1
		MoveEffect.COUNTER, MoveEffect.MIRROR_COAT:
			return mini(_predicted_counter_damage(move, atk, def), b_hp(def))
		_:
			pass
	var dmg: int = raw_damage(move, atk, def)
	if dmg >= b_hp(def):
		return b_hp(def)
	if num_hits >= 2:
		dmg = _adjust_damage_for_hits(dmg, move, atk, def, num_hits)
	else:
		dmg *= num_hits
	return mini(dmg, b_hp(def))


## GetFinalAIMoveDamage: per-slot cached for moves in the attacker's moveset.
func get_final_damage(move: MoveData, atk: int, def: int, num_hits: int = 1) -> int:
	var slot: int = find_move_slot(move, atk)
	if slot < MAX_MOVES:
		var idx: int = _i3(atk, def, slot)
		var dmg: int
		if _damage[idx] != UNCACHED:
			dmg = _damage[idx]
		else:
			dmg = calc_final_damage(move, atk, def, 1)
			_damage[idx] = dmg
		if num_hits >= 2:
			dmg = _adjust_damage_for_hits(dmg, move, atk, def, num_hits)
		else:
			dmg *= num_hits
		return mini(dmg, b_hp(def))
	return calc_final_damage(move, atk, def, num_hits)


func _calc_knocks_out_x_hits(move: MoveData, atk: int, def: int, num_hits: int) -> bool:
	return get_final_damage(move, atk, def, num_hits) >= b_hp(def)


## MoveKnocksOutXHits
func move_knocks_out_x_hits(move: MoveData, atk: int, def: int, num_hits: int) -> bool:
	if move == null:
		return false
	if hook_extra_hit_needed.is_valid() and bool(hook_extra_hit_needed.call(move, atk, def)) and num_hits > 0:
		num_hits -= 1
	if hook_needs_charge_turn.is_valid() and bool(hook_needs_charge_turn.call(move, atk)) and num_hits > 0:
		num_hits -= 1
	var effect: int = move_effect(move)
	if effect == MoveEffect.EXPLOSION:
		if num_hits > 0:
			num_hits = 1
	elif effect == MoveEffect.RECHARGE:
		if num_hits > 0:
			num_hits -= 1
	if num_hits <= 0:
		return false
	if effect == MoveEffect.FUTURE_SIGHT and num_hits < 3:
		return false
	var slot: int = find_move_slot(move, atk)
	if slot < MAX_MOVES and (num_hits == 1 or num_hits == 2):
		var cache: PackedInt32Array = _ko1 if num_hits == 1 else _ko2
		var idx: int = _i3(atk, def, slot)
		if cache[idx] == UNCACHED:
			cache[idx] = 1 if _calc_knocks_out_x_hits(move, atk, def, num_hits) else 0
			if num_hits == 1:
				_ko1[idx] = cache[idx]
			else:
				_ko2[idx] = cache[idx]
		return cache[idx] == 1
	return _calc_knocks_out_x_hits(move, atk, def, num_hits)


func _is_effective_pursuit(move: MoveData, def_cant_switch: bool, player_has_switched: bool) -> bool:
	return move != null and move_effect(move) == MoveEffect.PURSUIT and not def_cant_switch and player_has_switched


## CalcStrongestMoveIgnoringMove (tie-break: Pursuit > Future Sight > priority > accuracy > random).
func calc_strongest_move(atk: int, def: int, only_spread: bool = false, ignore_move: MoveData = null) -> MoveData:
	var def_hp: int = b_hp(def)
	if def_hp == 0:
		return null
	var strongest: MoveData = move_at(atk, 0)
	var highest: int = 0
	var best_acc: int = 0
	var def_cant_switch: bool = false
	var player_has_switched: bool = not is_player_in_control(def) or player_switched_count != 0
	var limits: int = check_move_limitations(atk, adjust_limitation_flags_for_ai(atk))

	for i: int in MAX_MOVES:
		var move: MoveData = move_at(atk, i)
		if move == null:
			break
		if move == ignore_move:
			continue
		move = try_replace_with_zmove(atk, def, move)
		if (limits & (1 << i)) != 0:
			continue
		if move_power(move) == 0 or (only_spread and (move_target(move) & TARGET_SPREAD) == 0):
			continue
		var effect: int = move_effect(move)
		if effect == MoveEffect.OHKO:
			if b_level(atk) < b_level(def) or not move_will_hit(move, atk, def):
				continue
		var predicted: int = calc_final_damage(move, atk, def, 1)

		if predicted > highest:
			strongest = move
			highest = predicted
			best_acc = 0
		elif predicted == highest \
				and effect != MoveEffect.COUNTER \
				and effect != MoveEffect.MIRROR_COAT \
				and effect != MoveEffect.FUTURE_SIGHT \
				and not _is_effective_pursuit(strongest, def_cant_switch, player_has_switched):
			var this_pr: int = move_priority(atk, move)
			var best_pr: int = move_priority(atk, strongest) if strongest != null else 0
			if _is_effective_pursuit(move, def_cant_switch, player_has_switched):
				strongest = move
				best_acc = 0
			elif (strongest != null and move_effect(strongest) == MoveEffect.FUTURE_SIGHT) \
					or (this_pr > best_pr and effect != MoveEffect.FUTURE_SIGHT):
				strongest = move
				best_acc = 0
			elif this_pr == best_pr:
				var cur_acc: int = 100 if move_will_hit(move, atk, def) else calc_ai_accuracy(move, atk, def)
				if best_acc == 0:
					best_acc = 100 if move_will_hit(strongest, atk, def) else calc_ai_accuracy(strongest, atk, def)
				if cur_acc > best_acc and best_acc < 100:
					strongest = move
					best_acc = cur_acc
				elif cur_acc == best_acc or cur_acc >= 100:
					if (ai_random() & 1) == 1:
						strongest = move

		var idx: int = _i3(atk, def, i)
		_damage[idx] = predicted
		_ko1[idx] = 1 if predicted >= def_hp else 0
	return strongest


func get_strongest_move(atk: int, def: int) -> MoveData:
	var k: int = _i2(atk, def)
	if _strongest_cached[k] == 0:
		_strongest[k] = calc_strongest_move(atk, def, false)
		_strongest_cached[k] = 1
	return _strongest[k]


func is_strongest_move(move: MoveData, atk: int, def: int) -> bool:
	return get_strongest_move(atk, def) == move


## CanKnockOut: strongest move KOs in one hit (cached).
func can_knock_out(atk: int, def: int) -> bool:
	if not is_alive(atk) or not is_alive(def) or is_incapacitated(atk):
		return false
	var k: int = _i2(atk, def)
	if _can_ko[k] == UNCACHED:
		_can_ko[k] = 1 if move_knocks_out_x_hits(get_strongest_move(atk, def), atk, def, 1) else 0
		if _can_ko[k] == 1:
			_can_2hko[k] = 1
	return _can_ko[k] == 1


## Can2HKO: strongest move KOs in two hits (cached).
func can_2hko(atk: int, def: int) -> bool:
	var k: int = _i2(atk, def)
	if _can_2hko[k] == UNCACHED:
		_can_2hko[k] = 1 if move_knocks_out_x_hits(get_strongest_move(atk, def), atk, def, 2) else 0
	return _can_2hko[k] == 1


## Seeds the same caches UpdateStrongestMoves() fills for singles.
func precalc_strongest(atk: int, def: int) -> void:
	var k: int = _i2(atk, def)
	_strongest[k] = calc_strongest_move(atk, def, false)
	_strongest_cached[k] = 1
	_can_ko[k] = 1 if move_knocks_out_x_hits(_strongest[k], atk, def, 1) else 0
	_can_2hko[k] = 1 if _can_ko[k] == 1 else (1 if move_knocks_out_x_hits(_strongest[k], atk, def, 2) else 0)


func can_knock_out_with_faster_move(atk: int, def: int, def_move: MoveData) -> bool:
	if not is_alive(atk) or not is_alive(def) or is_incapacitated(atk):
		return false
	var asleep: bool = b_is_asleep(atk)
	var limits: int = check_move_limitations(atk, adjust_limitation_flags_for_ai(atk))
	for i: int in MAX_MOVES:
		var move: MoveData = move_at(atk, i)
		if move == null:
			break
		if asleep and move_effect(move) != MoveEffect.SNORE:
			continue
		if (limits & (1 << i)) == 0:
			if move_knocks_out_x_hits(move, atk, def, 1) and move_would_hit_before_other_move(move, atk, def_move, def):
				return true
	return false


## StrongestMoveGoesFirst: strongest usable move among those that outspeed the foe's predicted move.
func strongest_move_goes_first(move: MoveData, atk: int, def: int) -> bool:
	var k: int = _i2(atk, def)
	if _goes_first_cached[k] == 0:
		var best: MoveData = null
		var best_dmg: int = -1
		var limits: int = check_move_limitations(atk, adjust_limitation_flags_for_ai(atk))
		for i: int in MAX_MOVES:
			var m: MoveData = move_at(atk, i)
			if m == null:
				break
			if (limits & (1 << i)) != 0 or not move_would_hit_first(m, atk, def):
				continue
			var dmg: int = get_final_damage(m, atk, def, 1)
			if dmg > best_dmg:
				best = m
				best_dmg = dmg
		_goes_first[k] = best
		_goes_first_cached[k] = 1
	return _goes_first[k] == move


# ---------------------------------------------------------------- cache management
## ForceCompleteDamageRecalculation-style reset used between turns / after switches (ClearCachedAIData).
func clear_cached_ai_data() -> void:
	reset_all_caches()


func reset_all_caches() -> void:
	var pairs: int = MAX_BATTLERS * MAX_BATTLERS
	var slots: int = pairs * MAX_MOVES
	_damage = PackedInt32Array()
	_damage.resize(slots)
	_damage.fill(UNCACHED)
	_ko1 = PackedInt32Array()
	_ko1.resize(slots)
	_ko1.fill(UNCACHED)
	_ko2 = PackedInt32Array()
	_ko2.resize(slots)
	_ko2.fill(UNCACHED)
	_can_ko = PackedInt32Array()
	_can_ko.resize(pairs)
	_can_ko.fill(UNCACHED)
	_can_2hko = PackedInt32Array()
	_can_2hko.resize(pairs)
	_can_2hko.fill(UNCACHED)
	_strongest.clear()
	_strongest.resize(pairs)
	_strongest_cached = PackedByteArray()
	_strongest_cached.resize(pairs)
	_goes_first.clear()
	_goes_first.resize(pairs)
	_goes_first_cached = PackedByteArray()
	_goes_first_cached.resize(pairs)
	move_predictions.clear()
	move_predictions.resize(pairs)
	switch_predictions = PackedByteArray()
	switch_predictions.resize(pairs)
	previous_move_predictions.clear()
	previous_move_predictions.resize(pairs)
	calculated_predictions = false


## Call at the start of every turn (before any AI decision).
func begin_turn() -> void:
	reset_all_caches()
	seed_ai_rng()


# ================================================================ Phase 2 bindings
func reset_field_state() -> void:
	weather = 0
	terrain = TERRAIN_NONE
	trick_room = false
	trick_room_timer = 0
	gravity_active = false
	mud_sport_active = false
	water_sport_active = false
	magic_room_active = false
	wonder_room_active = false
	ion_deluge_active = false
	fairy_lock_active = false
	side_statuses.fill(0)
	spikes.fill(0)
	toxic_spikes.fill(0)
	stealth_rock.fill(0)
	sticky_web.fill(0)
	aurora_veil_timer.fill(0)
	lucky_chant_timer.fill(0)
	encore_timer.fill(0)
	disable_timer.fill(0)
	embargo_timer.fill(0)
	magnet_rise_timer.fill(0)
	heal_block_timer.fill(0)
	throat_chop_timer.fill(0)
	future_sight_counter.fill(0)
	stockpile_counter.fill(0)
	wish_counter.fill(0)
	destiny_bond_counter.fill(0)
	raid_shields.fill(0)
	sure_hit_bank.fill(NO_BANK)
	power_shifted.fill(false)
	for i: int in MAX_BATTLERS:
		last_used_moves[i] = null
		last_resulting_moves[i] = null
		used_move_keys[i] = {}
	global_last_used_move = null


## Call whenever a battler uses a move (feeds has_used_move / last_resulting_move / global_last_used_move).
func record_used_move(bank: int, move: MoveData) -> void:
	if bank < 0 or bank >= MAX_BATTLERS:
		return
	last_used_moves[bank] = move
	last_resulting_moves[bank] = move
	global_last_used_move = move
	if move != null:
		used_move_keys[bank][move_key(move)] = true


## Call at end of turn to forget this turn's used moves.
func clear_turn_move_history() -> void:
	for i: int in MAX_BATTLERS:
		used_move_keys[i] = {}


# ---------------------------------------------------------------- registries
func _tag_add(store: Dictionary, tag: StringName, ids: Array) -> void:
	var members: Dictionary = store.get(tag, {})
	for id: Variant in ids:
		members[id] = true
	store[tag] = members


func _tag_has(store: Dictionary, tag: StringName, id: Variant) -> bool:
	_ensure_defaults()
	var members: Variant = store.get(tag)
	return members is Dictionary and (members as Dictionary).has(id)


func register_move_tag(tag: StringName, move_keys: Array) -> void:
	_tag_add(_move_tags, tag, move_keys)


func register_ability_tag(tag: StringName, abilities: Array) -> void:
	_tag_add(_ability_tags, tag, abilities)


func register_item_effect_tag(tag: StringName, item_effects: Array) -> void:
	_tag_add(_item_tags, tag, item_effects)


func register_species_tag(tag: StringName, species: Array) -> void:
	_tag_add(_species_tags, tag, species)


func register_effect_table(table: StringName, effects: PackedInt32Array) -> void:
	_ensure_defaults()
	_effect_tables[table] = effects


func _ensure_defaults() -> void:
	if _defaults_built:
		return
	_defaults_built = true
	_tag_add(_ability_tags, &"mold_breaker", [Ability.MOLD_BREAKER, Ability.TERAVOLT, Ability.TURBOBLAZE])
	_tag_add(_ability_tags, &"breakable", [
		Ability.LEVITATE, Ability.VOLT_ABSORB, Ability.WATER_ABSORB, Ability.FLASH_FIRE, Ability.SAP_SIPPER,
		Ability.LIGHTNING_ROD, Ability.STORM_DRAIN, Ability.MOTOR_DRIVE, Ability.DRY_SKIN, Ability.SOUNDPROOF,
		Ability.BULLETPROOF, Ability.DAZZLING, Ability.QUEENLY_MAJESTY, Ability.AROMA_VEIL, Ability.SWEET_VEIL,
		Ability.FLOWER_VEIL, Ability.MAGIC_BOUNCE, Ability.CONTRARY, Ability.CLEAR_BODY, Ability.WHITE_SMOKE,
		Ability.FULL_METAL_BODY, Ability.HYPER_CUTTER, Ability.KEEN_EYE, Ability.BIG_PECKS, Ability.WONDER_SKIN,
		Ability.LEAF_GUARD, Ability.HEATPROOF, Ability.THICK_FAT, Ability.WATER_VEIL, Ability.WATER_BUBBLE,
		Ability.LIMBER, Ability.IMMUNITY, Ability.INSOMNIA, Ability.VITAL_SPIRIT, Ability.OWN_TEMPO,
		Ability.OBLIVIOUS, Ability.INNER_FOCUS, Ability.MAGMA_ARMOR, Ability.SIMPLE, Ability.UNAWARE,
		Ability.STURDY, Ability.SHELL_ARMOR, Ability.BATTLE_ARMOR, Ability.WONDER_GUARD, Ability.MARVEL_SCALE,
		Ability.MULTISCALE, Ability.SHADOW_SHIELD, Ability.FILTER, Ability.SOLID_ROCK, Ability.PRISM_ARMOR,
		Ability.FLUFFY, Ability.ICE_SCALES, Ability.PUNK_ROCK, Ability.PASTEL_VEIL, Ability.MIRROR_ARMOR,
		Ability.FRIEND_GUARD, Ability.FLOWER_GIFT, Ability.SAND_VEIL, Ability.SNOW_CLOAK, Ability.TANGLED_FEET,
		Ability.DISGUISE, Ability.ICE_FACE, Ability.STICKY_HOLD, Ability.SUCTION_CUPS, Ability.OVERCOAT,
	])
	_effect_tables[&"stat_lowering"] = PackedInt32Array([
		MoveEffect.ATTACK_DOWN, MoveEffect.DEFENSE_DOWN, MoveEffect.SPEED_DOWN, MoveEffect.SPECIAL_ATTACK_DOWN,
		MoveEffect.SPECIAL_DEFENSE_DOWN, MoveEffect.ACCURACY_DOWN, MoveEffect.EVASION_DOWN,
		MoveEffect.ATTACK_DOWN_2, MoveEffect.DEFENSE_DOWN_2, MoveEffect.SPEED_DOWN_2,
		MoveEffect.SPECIAL_ATTACK_DOWN_2, MoveEffect.SPECIAL_DEFENSE_DOWN_2, MoveEffect.ACCURACY_DOWN_2,
		MoveEffect.EVASION_DOWN_2, MoveEffect.TICKLE,
	])
	_effect_tables[&"set_status"] = PackedInt32Array([
		MoveEffect.SLEEP, MoveEffect.POISON, MoveEffect.TOXIC, MoveEffect.PARALYZE, MoveEffect.WILL_O_WISP,
		MoveEffect.YAWN,
	])
	_effect_tables[&"confusion"] = PackedInt32Array([
		MoveEffect.CONFUSE, MoveEffect.SWAGGER, MoveEffect.FLATTER, MoveEffect.TEETER_DANCE, MoveEffect.CONFUSE_HIT,
	])


func move_effect_in_table(move: MoveData, table: StringName) -> bool:
	if move == null:
		return false
	_ensure_defaults()
	var t: Variant = _effect_tables.get(table)
	return t is PackedInt32Array and (t as PackedInt32Array).has(move_effect(move))


func ability_has_tag(ability: int, tag: StringName) -> bool:
	return _tag_has(_ability_tags, tag, ability)


func item_effect_is(item_effect: int, tag: StringName) -> bool:
	if hook_item_effect_is.is_valid():
		return bool(hook_item_effect_is.call(item_effect, tag))
	return _tag_has(_item_tags, tag, item_effect)


func species_is(species: int, tag: StringName) -> bool:
	return _tag_has(_species_tags, tag, species)


func item_effect_ignores_sun_and_rain(item_effect: int) -> bool:
	return item_effect_is(item_effect, &"ignores_sun_and_rain")


func is_choice_item_effect_or_ability(item_effect: int, ability: int) -> bool:
	return ability == Ability.GORILLA_TACTICS or item_effect_is(item_effect, &"choice")


# ---------------------------------------------------------------- move metadata
func move_key(move: MoveData) -> StringName:
	if move == null:
		return &""
	if hook_move_key.is_valid():
		return StringName(str(hook_move_key.call(move)).to_lower())
	for prop: Variant in [&"key", &"id", &"internal_name", &"resource_name"]:
		var v: Variant = move.get(prop)
		if (v is String or v is StringName) and str(v) != "":
			return StringName(str(v).to_lower())
	return &""


func move_has_tag(move: MoveData, tag: StringName) -> bool:
	if move == null:
		return false
	if hook_move_has_tag.is_valid():
		return bool(hook_move_has_tag.call(move, tag))
	if _tag_has(_move_tags, tag, move_key(move)):
		return true
	var tags: Variant = move.get(&"tags")
	if tags is Dictionary:
		var d: Dictionary = tags
		return d.has(tag) or d.has(String(tag))
	if tags is Array:
		var a: Array = tags
		for t: Variant in a:
			if str(t) == String(tag):
				return true
	elif tags is PackedStringArray:
		var p: PackedStringArray = tags
		return p.has(String(tag))
	var flag: Variant = move.get(tag)
	return flag is bool and bool(flag)


func _move_int(move: MoveData, prop: StringName, fallback: int) -> int:
	var v: Variant = move.get(prop)
	return int(v) if v is int or v is float else fallback


func type_to_name(t: Variant) -> StringName:
	if hook_type_name.is_valid():
		return StringName(str(hook_type_name.call(t)).to_lower())
	return StringName(str(t).to_lower())


func move_type_special(atk: int, move: MoveData) -> StringName:
	if move == null:
		return TYPE_BLANK
	if hook_move_type.is_valid():
		return StringName(str(hook_move_type.call(atk, move)).to_lower())
	return type_to_name(move.type)


func calc_move_split(move: MoveData, atk: int, def: int) -> int:
	if hook_calc_move_split.is_valid():
		return int(hook_calc_move_split.call(move, atk, def))
	return move_split(move)


func base_move_target(move: MoveData, atk: int) -> int:
	if hook_base_move_target.is_valid():
		return int(hook_base_move_target.call(move, atk))
	var t: int = move_target(move)
	if (t & TARGET_DEPENDS) != 0 and move_effect(move) == MoveEffect.CURSE:
		return TARGET_SELECTED if is_of_type(atk, &"ghost") else TARGET_USER
	return t


func is_of_type(bank: int, type_name: StringName) -> bool:
	if not b_present(bank):
		return false
	if type_name == &"flying" and (b_status3(bank) & STATUS3_ROOSTING) != 0:
		return false
	for t: Variant in battlers[bank].types:
		if type_to_name(t) == type_name:
			return true
	return false


func calc_secondary_effect_chance(bank: int, move: MoveData, ability: int) -> int:
	if hook_calc_secondary_effect_chance.is_valid():
		return int(hook_calc_secondary_effect_chance.call(bank, move, ability))
	if move == null:
		return 0
	var base: int = _move_int(move, &"secondary_effect_chance", _move_int(move, &"effect_chance", 0))
	if ability == Ability.SERENE_GRACE:
		base *= 2
	return mini(base, 100)


# ---------------------------------------------------------------- abilities
func get_ai_ability(bank: int, other: int, move: MoveData) -> int:
	if hook_get_ai_ability.is_valid():
		return int(hook_get_ai_ability.call(bank, other, move))
	if not b_present(bank):
		return Ability.NONE
	if (b_status3(bank) & STATUS3_ABILITY_SUPPRESSED) != 0:
		return Ability.NONE
	return b_ability(bank)


func _ability_of(bank: int) -> int:
	return get_ai_ability(bank, foe(bank), null) if b_present(bank) else Ability.NONE


func _side_has_ability(bank: int, ability: int) -> bool:
	if _ability_of(bank) == ability:
		return true
	var p: int = partner(bank)
	return is_alive(p) and _ability_of(p) == ability


func no_mold_breakers(atk_ability: int, move: MoveData) -> bool:
	return not (ability_has_tag(atk_ability, &"mold_breaker") or move_has_tag(move, &"ignores_ability"))


func is_target_ability_ignored(def_ability: int, atk_ability: int, move: MoveData) -> bool:
	return ability_has_tag(def_ability, &"breakable") and not no_mold_breakers(atk_ability, move)


func is_electric_absorption_ability(ability: int) -> bool:
	return ability == Ability.VOLT_ABSORB or ability == Ability.LIGHTNING_ROD or ability == Ability.MOTOR_DRIVE


func is_move_redirection_prevented(move: MoveData, atk_ability: int) -> bool:
	return atk_ability == Ability.STALWART or atk_ability == Ability.PROPELLER_TAIL \
			or move_has_tag(move, &"ignores_redirection")


# ---------------------------------------------------------------- battler state
func is_dynamaxed(bank: int) -> bool:
	return b_present(bank) and battlers[bank].is_dynamaxed


func is_mon_shiny(bank: int) -> bool:
	if hook_is_mon_shiny.is_valid():
		return bool(hook_is_mon_shiny.call(bank))
	if not b_present(bank):
		return false
	var v: Variant = battlers[bank].get(&"is_shiny")
	if v == null:
		v = battlers[bank].get(&"shiny")
	return v is bool and bool(v)


func b_stat_stage(bank: int, stat: int) -> int:
	if hook_stat_stage.is_valid():
		return int(hook_stat_stage.call(bank, stat))
	if b_present(bank):
		var v: Variant = battlers[bank].get(&"stat_stages")
		if v is PackedInt32Array:
			var p: PackedInt32Array = v
			if stat >= 0 and stat < p.size():
				return p[stat]
		elif v is Array:
			var a: Array = v
			if stat >= 0 and stat < a.size():
				return int(a[stat])
	return STAT_STAGE_NEUTRAL


func ai_stat_can_rise(bank: int, stat: int) -> bool:
	var stage: int = b_stat_stage(bank, stat)
	if _ability_of(bank) == Ability.CONTRARY:
		return stage > STAT_STAGE_MIN
	return stage < STAT_STAGE_MAX


func ai_stat_can_fall(bank: int, stat: int) -> bool:
	var stage: int = b_stat_stage(bank, stat)
	if _ability_of(bank) == Ability.CONTRARY:
		return stage < STAT_STAGE_MAX
	return stage > STAT_STAGE_MIN


@warning_ignore("integer_division")
func get_health_percentage(bank: int) -> int:
	var max_hp: int = b_max_hp(bank)
	return b_hp(bank) * 100 / max_hp if max_hp > 0 else 0


func is_grounded(bank: int, ignore_levitate: bool = false) -> bool:
	if hook_is_grounded.is_valid():
		return bool(hook_is_grounded.call(bank))
	if not b_present(bank):
		return false
	var s3: int = b_status3(bank)
	if gravity_active or (s3 & (STATUS3_ROOTED | STATUS3_SMACKED_DOWN)) != 0:
		return true
	if item_effect_is(b_item_effect(bank), &"iron_ball"):
		return true
	if (s3 & (STATUS3_LEVITATING | STATUS3_TELEKINESIS)) != 0 or magnet_rise_timer[bank] > 0:
		return false
	if is_of_type(bank, &"flying"):
		return false
	if item_effect_is(b_item_effect(bank), &"air_balloon"):
		return false
	if not ignore_levitate and _ability_of(bank) == Ability.LEVITATE:
		return false
	return true


func is_affected_by_electric_terrain(bank: int) -> bool:
	return is_grounded(bank)


func is_affected_by_powder(bank: int) -> bool:
	if not b_present(bank) or is_of_type(bank, &"grass"):
		return false
	if _ability_of(bank) == Ability.OVERCOAT:
		return false
	return not item_effect_is(b_item_effect(bank), &"powder_immune")


func is_trapped(bank: int, _switching: bool) -> bool:
	if hook_is_trapped.is_valid():
		return bool(hook_is_trapped.call(bank, _switching))
	if not b_present(bank) or is_of_type(bank, &"ghost"):
		return false
	if item_effect_is(b_item_effect(bank), &"can_always_switch"):
		return false
	if (b_status2(bank) & (STATUS2_WRAPPED | STATUS2_ESCAPE_PREVENTION)) != 0:
		return true
	if (b_status3(bank) & STATUS3_ROOTED) != 0:
		return true
	for i: int in MAX_BATTLERS:
		if not is_alive(i) or side(i) == side(bank):
			continue
		match _ability_of(i):
			Ability.SHADOW_TAG:
				if _ability_of(bank) != Ability.SHADOW_TAG:
					return true
			Ability.ARENA_TRAP:
				if is_grounded(bank):
					return true
			Ability.MAGNET_PULL:
				if is_of_type(bank, &"steel"):
					return true
			_:
				pass
	return false


func move_blocked_by_substitute(move: MoveData, atk: int, def: int) -> bool:
	if move == null or not b_present(def) or atk == def:
		return false
	if (b_status2(def) & STATUS2_SUBSTITUTE) == 0:
		return false
	if move_has_tag(move, &"sound") or move_has_tag(move, &"ignores_substitute"):
		return false
	return get_ai_ability(atk, def, move) != Ability.INFILTRATOR


func cant_use_sound_moves(bank: int) -> bool:
	return throat_chop_timer[bank] > 0


func is_heal_blocked(bank: int) -> bool:
	return heal_block_timer[bank] > 0


func has_raid_shields(bank: int) -> bool:
	return raid_shields[bank] > 0


# ---------------------------------------------------------------- field / battle
func weather_has_effect() -> bool:
	for i: int in MAX_BATTLERS:
		if is_alive(i):
			var ab: int = _ability_of(i)
			if ab == Ability.CLOUD_NINE or ab == Ability.AIR_LOCK:
				return false
	return true


func side_status(side_idx: int) -> int:
	return side_statuses[side_idx]


func trick_room_on_last_turn() -> bool:
	return trick_room and trick_room_timer <= 1


func is_tag_battle() -> bool:
	return has_battle_type(BATTLE_INGAME_PARTNER)


func is_bag_disabled() -> bool:
	return bag_disabled


func cant_catch_because_flag() -> bool:
	return no_catching_flag or has_battle_type(BATTLE_TUTORIAL)


func count_alive_mons_on_def_side(_atk: int, def: int) -> int:
	var n: int = 0
	for i: int in MAX_BATTLERS:
		if side(i) == side(def) and is_alive(i):
			n += 1
	return n


func has_used_move(bank: int, key: StringName) -> bool:
	return bank >= 0 and bank < MAX_BATTLERS and used_move_keys[bank].has(key)


func last_resulting_move(bank: int) -> MoveData:
	return last_resulting_moves[bank] if bank >= 0 and bank < MAX_BATTLERS else null


# ---------------------------------------------------------------- moveset queries
func damaging_move_in_moveset(bank: int) -> bool:
	for i: int in MAX_MOVES:
		var m: MoveData = move_at(bank, i)
		if m != null and move_split(m) != MoveSplit.STATUS and move_power(m) > 0:
			return true
	return false


func real_physical_move_in_moveset(bank: int) -> bool:
	for i: int in MAX_MOVES:
		var m: MoveData = move_at(bank, i)
		if m != null and move_split(m) == MoveSplit.PHYSICAL and move_power(m) > 0:
			return true
	return false


func special_move_in_moveset(bank: int) -> bool:
	for i: int in MAX_MOVES:
		var m: MoveData = move_at(bank, i)
		if m != null and move_split(m) == MoveSplit.SPECIAL and move_power(m) > 0:
			return true
	return false


func move_knocks_out_possibly_goes_first_with_best_accuracy(move: MoveData, atk: int, def: int, check_goes_first: bool) -> bool:
	if move == null or not move_knocks_out_x_hits(move, atk, def, 1):
		return false
	if check_goes_first and not move_would_hit_first(move, atk, def):
		return false
	var limits: int = check_move_limitations(atk, adjust_limitation_flags_for_ai(atk))
	var acc: int = 100 if move_will_hit(move, atk, def) else calc_ai_accuracy(move, atk, def)
	for i: int in MAX_MOVES:
		var other: MoveData = move_at(atk, i)
		if other == null:
			break
		if other == move or (limits & (1 << i)) != 0:
			continue
		if not move_knocks_out_x_hits(other, atk, def, 1):
			continue
		if check_goes_first and not move_would_hit_first(other, atk, def):
			continue
		var other_acc: int = 100 if move_will_hit(other, atk, def) else calc_ai_accuracy(other, atk, def)
		if other_acc > acc:
			return false
	return true


# ---------------------------------------------------------------- type calc / protect
func ai_special_type_calc(move: MoveData, atk: int, def: int) -> int:
	if hook_ai_special_type_calc.is_valid():
		return int(hook_ai_special_type_calc.call(move, atk, def))
	if move == null or not b_present(def):
		return 0
	var mtype: StringName = move_type_special(atk, move)
	var effect: int = move_effect(move)
	var status: bool = move_split(move) == MoveSplit.STATUS
	var uses_chart: bool = not status or effect == MoveEffect.PARALYZE
	var def_ability: int = get_ai_ability(def, atk, move)
	var atk_ability: int = get_ai_ability(atk, def, move)
	var ignored: bool = is_target_ability_ignored(def_ability, atk_ability, move)
	if ignored:
		def_ability = Ability.NONE
	var mult: float = type_multiplier(move, def) if uses_chart else 1.0
	if uses_chart and mtype == &"ground" and not status and not move_has_tag(move, &"hits_airborne") \
			and not is_grounded(def, ignored):
		mult = 0.0
	match def_ability:
		Ability.VOLT_ABSORB, Ability.LIGHTNING_ROD, Ability.MOTOR_DRIVE:
			if mtype == &"electric":
				mult = 0.0
		Ability.WATER_ABSORB, Ability.DRY_SKIN, Ability.STORM_DRAIN:
			if mtype == &"water":
				mult = 0.0
		Ability.FLASH_FIRE:
			if mtype == &"fire":
				mult = 0.0
		Ability.SAP_SIPPER:
			if mtype == &"grass":
				mult = 0.0
		Ability.WONDER_GUARD:
			if not status and mult <= 1.0:
				mult = 0.0
		_:
			pass
	if mult <= 0.0:
		return RESULT_DOESNT_AFFECT_FOE
	if not uses_chart:
		return 0
	if mult > 1.0:
		return RESULT_SUPER_EFFECTIVE
	if mult < 1.0:
		return RESULT_NOT_VERY_EFFECTIVE
	return 0


func should_protect(atk: int, def: int, move: MoveData) -> int:
	if hook_should_protect.is_valid():
		return int(hook_should_protect.call(atk, def, move))
	return ProtectChoice.DONT_PROTECT


# ---------------------------------------------------------------- Max moves
func max_move_effect(move: MoveData) -> int:
	if move == null:
		return MaxEffect.NONE
	if hook_max_move_effect.is_valid():
		return int(hook_max_move_effect.call(move))
	return _move_int(move, &"max_effect", MaxEffect.NONE)


func is_max_move_with_effect(move: MoveData, effect: int) -> bool:
	return effect != MaxEffect.NONE and max_move_effect(move) == effect


func is_max_move_with_weather_effect(move: MoveData) -> bool:
	match max_move_effect(move):
		MaxEffect.SUN, MaxEffect.RAIN, MaxEffect.SANDSTORM, MaxEffect.HAIL:
			return true
		_:
			return false


func is_max_move_with_terrain_effect(move: MoveData) -> bool:
	match max_move_effect(move):
		MaxEffect.ELECTRIC_TERRAIN, MaxEffect.GRASSY_TERRAIN, MaxEffect.MISTY_TERRAIN, MaxEffect.PSYCHIC_TERRAIN:
			return true
		_:
			return false


func is_max_move_with_misty_terrain_effect(move: MoveData) -> bool:
	return max_move_effect(move) == MaxEffect.MISTY_TERRAIN


func is_max_move_with_electric_terrain_effect(move: MoveData) -> bool:
	return max_move_effect(move) == MaxEffect.ELECTRIC_TERRAIN


func is_max_move_with_confusion_effect(move: MoveData) -> bool:
	var e: int = max_move_effect(move)
	return e == MaxEffect.CONFUSE_FOES or e == MaxEffect.CONFUSE_FOES_PAY_DAY


func is_max_move_with_status_effect(move: MoveData) -> bool:
	match max_move_effect(move):
		MaxEffect.SPORE_FOES, MaxEffect.PARALYZE_FOES, MaxEffect.POISON_FOES, MaxEffect.POISON_PARALYZE_FOES:
			return true
		_:
			return false


# ---------------------------------------------------------------- status susceptibility
func _uproar_active() -> bool:
	for i: int in MAX_BATTLERS:
		if is_alive(i) and (b_status2(i) & STATUS2_UPROAR) != 0:
			return true
	return false


func _major_status_blocked(bank: int, check_flower_veil: bool) -> bool:
	if not is_alive(bank) or b_status1(bank) != 0:
		return true
	var ab: int = _ability_of(bank)
	if ab == Ability.COMATOSE:
		return true
	if ab == Ability.SHIELDS_DOWN and species_is(b_species(bank), &"minior_shield"):
		return true
	if ab == Ability.LEAF_GUARD and (weather & WEATHER_SUN_ANY) != 0 and weather_has_effect():
		return true
	if check_flower_veil and is_of_type(bank, &"grass") and _side_has_ability(bank, Ability.FLOWER_VEIL):
		return true
	if terrain == TERRAIN_MISTY and is_grounded(bank):
		return true
	return (side_status(side(bank)) & SIDE_SAFEGUARD) != 0


func can_be_put_to_sleep(bank: int, check_flower_veil: bool = true,_check_ability: bool = false) -> bool:
	if _major_status_blocked(bank, check_flower_veil):
		return false
	var ab: int = _ability_of(bank)
	if ab == Ability.INSOMNIA or ab == Ability.VITAL_SPIRIT or _side_has_ability(bank, Ability.SWEET_VEIL):
		return false
	if terrain == TERRAIN_ELECTRIC and is_affected_by_electric_terrain(bank):
		return false
	return not _uproar_active()


func can_be_poisoned(bank: int, atk: int = NO_BANK, check_flower_veil: bool = true) -> bool:
	if _major_status_blocked(bank, check_flower_veil):
		return false
	var atk_ab: int = _ability_of(atk) if atk != NO_BANK else Ability.NONE
	if atk_ab != Ability.CORROSION and (is_of_type(bank, &"poison") or is_of_type(bank, &"steel")):
		return false
	return _ability_of(bank) != Ability.IMMUNITY and not _side_has_ability(bank, Ability.PASTEL_VEIL)


func can_be_paralyzed(bank: int, check_flower_veil: bool = true,_check_ability: bool = false) -> bool:
	if _major_status_blocked(bank, check_flower_veil) or is_of_type(bank, &"electric"):
		return false
	return _ability_of(bank) != Ability.LIMBER


func can_be_burned(bank: int, check_flower_veil: bool = true,_check_ability: bool = false) -> bool:
	if _major_status_blocked(bank, check_flower_veil) or is_of_type(bank, &"fire"):
		return false
	var ab: int = _ability_of(bank)
	return ab != Ability.WATER_VEIL and ab != Ability.WATER_BUBBLE


func can_be_frozen(bank: int, check_flower_veil: bool = true,_check_ability: bool = false) -> bool:
	if _major_status_blocked(bank, check_flower_veil) or is_of_type(bank, &"ice"):
		return false
	if (weather & WEATHER_SUN_ANY) != 0 and weather_has_effect():
		return false
	return _ability_of(bank) != Ability.MAGMA_ARMOR


func can_be_confused(bank: int, check_flower_veil: bool = true,_check_ability: bool = false) -> bool:
	if not is_alive(bank) or (b_status2(bank) & STATUS2_CONFUSION) != 0:
		return false
	if check_flower_veil and is_of_type(bank, &"grass") and _side_has_ability(bank, Ability.FLOWER_VEIL):
		return false
	if terrain == TERRAIN_MISTY and is_grounded(bank):
		return false
	if (side_status(side(bank)) & SIDE_SAFEGUARD) != 0:
		return false
	return _ability_of(bank) != Ability.OWN_TEMPO


func can_be_infatuated(bank: int, atk: int) -> bool:
	if not is_alive(bank) or not is_alive(atk) or (b_status2(bank) & STATUS2_INFATUATION) != 0:
		return false
	var g1: int = b_gender(bank)
	var g2: int = b_gender(atk)
	if g1 == GENDERLESS or g2 == GENDERLESS or g1 == g2:
		return false
	return _ability_of(bank) != Ability.OBLIVIOUS and not _side_has_ability(bank, Ability.AROMA_VEIL)


func can_be_tormented(bank: int) -> bool:
	if not is_alive(bank) or (b_status2(bank) & STATUS2_TORMENT) != 0 or is_dynamaxed(bank):
		return false
	return not _side_has_ability(bank, Ability.AROMA_VEIL)
