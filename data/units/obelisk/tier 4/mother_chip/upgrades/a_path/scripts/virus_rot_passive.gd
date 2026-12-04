class_name VirusRotPassive
extends Passive
## Mother-Chip's A (Monocratic): enemies are Reaved by a share for each Mono-Virus stack on
## them, up to a cap. Rechecked a few times a second, lingering a moment after the stacks go
## (ReaveStatus.LINGER).

## Reave per stack (0.05 = 5%), and the most it can reach.
@export_range(0.0, 1.0, 0.01) var rot_per_stack: float = 0.05
@export_range(0.0, 1.0, 0.05) var rot_cap: float = 0.4


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(RotSource.new(self))


class RotSource extends Status:
	const RECHECK := 0.25
	var passive: VirusRotPassive
	var _timer := 0.0

	func _init(p_passive: VirusRotPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive or passive.rot_per_stack <= 0.0:
			return
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		var key := "monocratic_%d" % unit.get_instance_id()
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or not enemy.alive or enemy.team == unit.team:
				continue
			var stacks := MonoVirusStatus.stacks_on(enemy)
			if stacks > 0:
				ReaveStatus.apply(enemy, key, minf(passive.rot_per_stack * stacks, passive.rot_cap), ReaveStatus.LINGER)
