class_name DamageCalc
extends RefCounted

static func calculate(atk: Battler, def: Battler, move: MoveData, ctx: BattleContext) -> int:
	if move == null or move.power <= 0 or move.category == BattleContext.MoveSplit.STATUS:
		return 0
	var a_stat: float = float(atk.attack if move.category == BattleContext.MoveSplit.PHYSICAL else atk.sp_attack)
	var d_stat: float = float(def.defense if move.category == BattleContext.MoveSplit.PHYSICAL else def.sp_defense)
	var base: float = (((2.0 * float(atk.level) / 5.0 + 2.0) * float(move.power) * (a_stat / maxf(1.0, d_stat))) / 50.0) + 2.0
	if move.type in atk.types:
		base *= 1.5 # STAB
	var eff: float = TypeChart.get_effectiveness(move.type, def.types)
	if eff == 0.0:
		return 0
	return maxi(1, int(base * eff * 0.925))
