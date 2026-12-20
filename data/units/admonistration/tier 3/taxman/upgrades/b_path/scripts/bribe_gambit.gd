class_name BribeGambit
extends Gambit
## Taxman B's Gambit: Bribes the enemy in his attack range with the highest share of its
## Charge filled. Its next Gambit does nothing else: instead it deals Damage + Might Scaling x
## Taxman's Might (as he Bribed it) to itself as Might damage and Stuns itself for Stun Time.

@export var damage: float = 100.0
@export var might_scaling: float = 0.8
@export var stun_time: float = 2.0


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var best: Array = []
	var best_share := -1.0
	for unit in _targets(caster):
		var share: float = unit.charge / maxf(unit.max_charge, 1.0)
		if share > best_share + 0.0001:
			best = [unit]
			best_share = share
		elif absf(share - best_share) <= 0.0001:
			best.append(unit)
	if best.is_empty():
		return
	var target: BattleUnit = CombatRng.pick(best)
	for status in target.statuses.duplicate():
		if status is BribedStatus:
			target.remove_status(status)   # a fresh Bribe replaces the old one
	target.add_status(BribedStatus.new(caster,
			Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT)), stun_time))


## Enemies within his attack range that can be targeted.
func _targets(caster: BattleUnit) -> Array:
	var found: Array = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= caster.attack_range:
			found.append(unit)
	return found
