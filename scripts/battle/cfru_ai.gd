class_name CFRUAI
extends RefCounted

var ctx: BattleContext
var master: AIMaster


func _init(battle_context: BattleContext) -> void:
	ctx = battle_context
	master = AIMaster.new(ctx)
	AISwitching.register(ctx)

	# 1. Register scoring scripts (Phases 2 & 3)
	AINegatives.register_all(master)
	master.register_script(AIFlags.SCRIPT_POSITIVES, AIPositives.evaluate)


func choose_action(bank: int) -> AIMaster.Decision:
	return master.decide(bank)


func pick_replacement_after_faint(bank: int) -> int:
	if ctx.hook_pick_switch_target.is_valid():
		return int(ctx.hook_pick_switch_target.call(bank))
	return -1
