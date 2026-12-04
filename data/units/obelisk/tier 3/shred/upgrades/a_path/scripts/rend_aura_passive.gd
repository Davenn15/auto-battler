class_name ShredRendAuraPassive
extends Passive
## Shred A1 (Rend): enemies within Radius cells of Shred are Reaved by Cut, lingering a
## moment after they leave (ReaveStatus.LINGER). A timed debuff, so Immovability shortens it
## and 100 blocks it.

@export_range(0.0, 1.0, 0.05) var cut: float = 0.3
@export var radius: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(AuraStatus.new(self))


## On Shred: keeps Reaving the enemies within reach.
class AuraStatus extends Status:
	var passive: ShredRendAuraPassive

	func _init(p_passive: ShredRendAuraPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not unit.active or not unit.alive:
			return
		var key := "rend_%d" % unit.get_instance_id()
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or not enemy.alive or enemy.team == unit.team:
				continue
			if unit.grid.get_distance(unit.cell, enemy.cell) <= passive.radius:
				ReaveStatus.apply(enemy, key, passive.cut, ReaveStatus.LINGER)
