class_name DeathHealPassive
extends Passive
## Puniform A2: when it dies, its lowest-health ally within Range Cells is healed for Heal
## Share of Puniform's own max health.

@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.2
@export var range_cells: int = 2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(DeathHealStatus.new(self))


class DeathHealStatus extends Status:
	var passive: DeathHealPassive

	func _init(p_passive: DeathHealPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_death(unit: BattleUnit) -> void:
		var best: BattleUnit = null
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if unit.grid.get_distance(unit.cell, ally.cell) > passive.range_cells:
				continue
			if best == null or ally.health / ally.max_health < best.health / best.max_health:
				best = ally
		if best == null:
			return
		best.heal(unit.max_health * passive.heal_share, unit.get_credit_id(), true, false, self)
		KeepsakeVfx.heal_flash(best)
