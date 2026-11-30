class_name FastestTargetEffect
extends Passive
## An Ascension effect (Crommel, Moving Targets): the unit gains Range Bonus attack range
## and always targets the enemy within its attack range with the most Celerity (the nearest
## of them on a tie; its current target if that's one of them). With nobody in range it
## picks as usual (the nearest enemy).

@export var range_bonus: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	unit.attack_range += range_bonus
	unit.add_status(FastestTargetStatus.new())


class FastestTargetStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## Checked every step, so a faster enemy stepping into range takes over at once.
	func tick(unit: BattleUnit, _delta: float) -> void:
		var best := _fastest_in_range(unit, null)
		if best != null and best != unit.target:
			unit.target = best

	func modify_target_choice(unit: BattleUnit, choice: BattleUnit, exclude: BattleUnit) -> BattleUnit:
		var best := _fastest_in_range(unit, exclude)
		return best if best != null else choice

	func _fastest_in_range(unit: BattleUnit, exclude: BattleUnit) -> BattleUnit:
		if not unit.alive or not unit.is_inside_tree():
			return null
		var best: BattleUnit = null
		var best_celerity := -INF
		var best_dist := 0
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or enemy == exclude or enemy.team == unit.team or not unit._is_valid_target(enemy):
				continue
			var dist := unit.grid.get_distance(unit.cell, enemy.cell)
			if dist > unit.attack_range:
				continue
			var celerity := enemy.get_stat(Stats.Stat.CELERITY)
			var better := celerity > best_celerity + 0.001
			var tied := absf(celerity - best_celerity) <= 0.001
			if better or (tied and (enemy == unit.target or (best != unit.target and dist < best_dist))):
				best = enemy
				best_celerity = celerity
				best_dist = dist
		return best
