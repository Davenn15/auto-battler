class_name BookGambit
extends Gambit
## Paralegal's Gambit: throws a book to the ally within Range Cells with the least Charge
## (never itself), granting them Insight for Duration seconds.
## A (Charge Burst above 0): the target also gains that much Charge at once.
## A2 (Heal above 0): the target is also healed for Heal + Heal Scaling x Paralegal's Insight.

@export var range_cells: int = 3
@export var insight: float = 30.0
@export var duration: float = 5.0
@export var charge_burst: float = 0.0
@export var heal: float = 0.0
@export var heal_insight_scaling: float = 0.0

const BOOK_COLOR := Color(0.91, 0.84, 0.66)


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var target := _target(caster)
	if target == null:
		return
	KeepsakeVfx.burst(target, BOOK_COLOR)
	var time := caster.support_duration(target, duration, true)
	target.add_status(TimedStatStatus.new(Stats.Stat.INSIGHT, insight, time))
	if charge_burst > 0.0:
		target.gain_charge(charge_burst)
	if heal > 0.0 or heal_insight_scaling > 0.0:
		var amount := Stats.scaled(heal, heal_insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
		target.heal(amount, caster.get_credit_id(), true, true, self)
		KeepsakeVfx.heal_flash(target)


## The ally within range with the least Charge, or null.
func _target(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally == null or ally == caster or not ally.alive or ally.team != caster.team or not ally.active:
			continue
		if caster.grid.get_distance(caster.cell, ally.cell) > range_cells:
			continue
		if best == null or ally.charge < best.charge:
			best = ally
	return best
