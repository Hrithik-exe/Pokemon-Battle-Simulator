class_name MoveData
extends Resource

@export var key: StringName = &""
@export var move_name: String = ""
@export var type: StringName = &"normal"
@export var category: int = BattleContext.MoveSplit.PHYSICAL
@export var effect: int = BattleContext.MoveEffect.HIT
@export var power: int = 0
@export var accuracy: int = 100
@export var priority: int = 0
@export var target: int = BattleContext.TARGET_SELECTED
@export var max_pp: int = 15
@export var tags: Array[StringName] = []
