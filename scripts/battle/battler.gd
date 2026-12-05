class_name Battler
extends Resource

@export var species_name: String = ""
@export var species: int = 0
@export var level: int = 50
@export var types: Array[StringName] = [&"normal", &"", &""]
@export var ability: int = BattleContext.Ability.NONE
@export var held_item: int = BattleContext.ITEM_NONE
@export var item_effect: int = 0
@export var item_quality: int = 0
@export var gender: int = 0

@export var max_hp: int = 150
@export var hp: int = 150
@export var attack: int = 100
@export var defense: int = 100
@export var sp_attack: int = 100
@export var sp_defense: int = 100
@export var speed: int = 100
@export var stat_stages: Array[int] = [6, 6, 6, 6, 6, 6, 6]

@export var moves: Array[MoveData] = []
@export var pp: Array[int] = [15, 15, 15, 15]

var status1: int = 0
var status2: int = 0
var status3: int = 0
var is_mega: bool = false
var is_dynamaxed: bool = false
var is_semi_invulnerable: bool = false
var must_recharge: bool = false
var locked_move: MoveData = null
var is_always_smart_species: bool = false
var is_smart_wild_species: bool = false

func effective_speed() -> int:
	var stage_mult: float = maxf(2.0, 2.0 + stat_stages[2] - 6) / maxf(2.0, 2.0 + 6 - stat_stages[2])
	var spd: int = int(speed * stage_mult)
	if (status1 & BattleContext.STATUS1_PARALYSIS) != 0:
		spd = int(spd * 0.5)
	return maxi(1, spd)

func is_asleep() -> bool:
	return (status1 & BattleContext.STATUS1_SLEEP) != 0
