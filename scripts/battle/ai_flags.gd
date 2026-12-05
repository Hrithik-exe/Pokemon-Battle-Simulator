class_name AIFlags
extends Resource
## CFRU AI_SCRIPT_* bits (include/battle.h). Bit index == AI script table index.

const CHECK_BAD_MOVE: int = 1 << 0
const SEMI_SMART: int = 1 << 1
const CHECK_GOOD_MOVE: int = 1 << 2
const ROAMING: int = 1 << 29
const SAFARI: int = 1 << 30
const FIRST_BATTLE: int = 1 << 31

## Script table indices (== bit positions).
const SCRIPT_NEGATIVES: int = 0
const SCRIPT_SEMI_SMART: int = 1
const SCRIPT_POSITIVES: int = 2
const SCRIPT_ROAMING: int = 29
const SCRIPT_SAFARI: int = 30
const SCRIPT_FIRST_BATTLE: int = 31

## ai_master.h AI_ACTION_*
const ACTION_DONE: int = 0x0001
const ACTION_FLEE: int = 0x0002
const ACTION_WATCH: int = 0x0004
const ACTION_DO_NOT_ATTACK: int = 0x0008

## battle_controller_opponent.h AI_CHOICE_*
const CHOICE_FLEE: int = 4
const CHOICE_WATCH: int = 5
const CHOICE_NONE: int = 0xFF

const BASE_VIABILITY: int = 100
const MAX_VIABILITY: int = 255

enum Difficulty { EASY, NORMAL, HARD, EXPERT }

@export_flags("CHECK_BAD_MOVE:1", "SEMI_SMART:2", "CHECK_GOOD_MOVE:4", "ROAMING:536870912", "SAFARI:1073741824", "FIRST_BATTLE:2147483648") var flags: int = 0


static func has_flag(value: int, flag: int) -> bool:
	return (value & flag) != 0


## C: `aiFlags <= AI_SCRIPT_CHECK_BAD_MOVE` ("dumb" AI).
static func is_dumb(value: int) -> bool:
	return value <= CHECK_BAD_MOVE


## C: `aiFlags <= AI_SCRIPT_SEMI_SMART`.
static func is_semi_smart_or_lower(value: int) -> bool:
	return value <= SEMI_SMART


## C: `aiFlags > AI_SCRIPT_CHECK_BAD_MOVE`.
static func is_smart(value: int) -> bool:
	return value > CHECK_BAD_MOVE
