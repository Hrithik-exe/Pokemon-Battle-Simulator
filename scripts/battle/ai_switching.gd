class_name AISwitching
extends RefCounted
## Matchup-based switching. Not a port of CFRU's ai_switching.c: it plays out each one-on-one
## with the engine's damage formula and speed order.

const SWITCH_MARGIN := 60.0 # how much better a reserve must score to be worth a free hit
const COOLDOWN_TURNS := 2 # stops two AIs swapping back and forth forever


static func register(ctx: BattleContext) -> void:
	var last_switch: Array[int] = [-99, -99]
	ctx.hook_pick_switch_target = func(bank: int) -> int:
		return best_replacement(ctx, bank)
	ctx.hook_should_switch = func(bank: int) -> bool:
		var turn: int = ctx.random_turn_number
		if turn < last_switch[bank]: # new battle
			last_switch[bank] = -99
		if turn - last_switch[bank] <= COOLDOWN_TURNS or not wants_switch(ctx, bank):
			return false
		last_switch[bank] = turn
		return true


## Voluntary switch: only out of a losing matchup, into a reserve that resists the foe and still wins after a hit.
static func wants_switch(ctx: BattleContext, bank: int) -> bool:
	var foe: int = ctx.foe(bank)
	if not ctx.is_alive(bank) or not ctx.is_alive(foe) or ctx.is_trapped(bank, true):
		return false
	var current: Battler = ctx.battlers[bank]
	var enemy: Battler = ctx.battlers[foe]
	var now: Dictionary = matchup(ctx, current, enemy, current.hp)
	if now.wins:
		return false
	var best: int = best_replacement(ctx, bank, true)
	if best < 0:
		return false
	var mon: Battler = ctx.party_of(bank)[best]
	var then: Dictionary = matchup(ctx, mon, enemy, _hp_after_entry(ctx, bank, mon, true))
	return then.wins and _best_hit(ctx, enemy, mon).damage < mon.max_hp * 0.25 and then.score - now.score >= SWITCH_MARGIN


## Party index of the best living reserve, or -1. `takes_hit` = it enters while the foe attacks.
static func best_replacement(ctx: BattleContext, bank: int, takes_hit: bool = false) -> int:
	var party: Array = ctx.party_of(bank)
	var enemy: Battler = ctx.battlers[ctx.foe(bank)]
	var best: int = -1
	var best_score: float = -INF
	for i: int in party.size():
		var mon: Battler = party[i]
		if mon == null or mon.hp <= 0 or mon == ctx.battlers[bank]:
			continue
		var score: float = matchup(ctx, mon, enemy, _hp_after_entry(ctx, bank, mon, takes_hit)).score
		if score > best_score:
			best = i
			best_score = score
	return best


static func _hp_after_entry(ctx: BattleContext, bank: int, mon: Battler, takes_hit: bool) -> int:
	var hp: int = mon.hp
	if ctx.stealth_rock[ctx.side(bank)] > 0:
		hp -= maxi(1, int(mon.max_hp * 0.125))
	if takes_hit:
		hp -= _best_hit(ctx, ctx.battlers[ctx.foe(bank)], mon).damage
	return maxi(0, hp)


static func _best_hit(ctx: BattleContext, atk: Battler, def: Battler) -> Dictionary:
	var best := {"damage": 0, "priority": 0}
	for move: MoveData in atk.moves:
		var damage: int = DamageCalc.calculate(atk, def, move, ctx)
		if damage > best.damage:
			best = {"damage": damage, "priority": move.priority}
	return best


## One-on-one result for `mon` (starting at `hp`) against `enemy`.
static func matchup(ctx: BattleContext, mon: Battler, enemy: Battler, hp: int) -> Dictionary:
	if hp <= 0:
		return {"wins": false, "score": -1000.0}
	var mine: Dictionary = _best_hit(ctx, mon, enemy)
	var theirs: Dictionary = _best_hit(ctx, enemy, mon)
	var to_ko: int = ceili(float(enemy.hp) / mine.damage) if mine.damage > 0 else 99
	var to_die: int = ceili(float(hp) / theirs.damage) if theirs.damage > 0 else 99
	var faster: bool = mine.priority > theirs.priority if mine.priority != theirs.priority \
			else (mon.effective_speed() < enemy.effective_speed() if ctx.trick_room
			else mon.effective_speed() > enemy.effective_speed())
	var wins: bool = to_ko < 99 and (to_ko < to_die or (to_ko == to_die and faster))
	var dealt: float = minf(1.0, float(mine.damage) / maxi(1, enemy.hp))
	var taken: float = minf(1.0, float(theirs.damage) / mon.max_hp)
	var score: float = (100.0 if wins else 0.0) + 60.0 * dealt - 60.0 * taken \
			+ 20.0 * float(hp) / mon.max_hp + (10.0 if faster else 0.0)
	return {"wins": wins, "score": score}
