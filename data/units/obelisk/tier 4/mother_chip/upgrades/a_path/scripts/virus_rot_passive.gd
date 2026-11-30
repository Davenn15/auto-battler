class_name VirusRotPassive
extends Passive
## Mother-Chip's A (Monocratic): enemies lose a share of the healing and shielding they get
## for each Mono-Virus stack on them, up to a cap.

## Share lost per stack (0.05 = 5%), and the most that can be lost.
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

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive or passive.rot_per_stack <= 0.0:
			return
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy != null and enemy.alive and enemy.team != unit.team and MonoVirusStatus.stacks_on(enemy) > 0:
				RotStatus.refresh_on(enemy, unit.get_instance_id(), passive.rot_per_stack, passive.rot_cap)


## On an enemy with Mono-Virus while a Mother-Chip with A is alive: less healing and shielding
## for each stack (read live). Lasts a moment after its last refresh.
class RotStatus extends Status:
	const LINGER := 0.4
	var source_id: int
	var per_stack: float
	var cap: float
	var _left := LINGER
	var _unit   # untyped: may be freed

	static func refresh_on(enemy: BattleUnit, p_source_id: int, p_per_stack: float, p_cap: float) -> void:
		for status in enemy.statuses:
			if status is RotStatus and status.source_id == p_source_id:
				status._left = LINGER
				return
		var rot := RotStatus.new()
		rot.source_id = p_source_id
		rot.per_stack = p_per_stack
		rot.cap = p_cap
		enemy.add_status(rot)

	func blocks_charge_gain(_who: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_unit = unit

	func _keep() -> float:
		if not is_instance_valid(_unit):
			return 1.0
		return 1.0 - minf(per_stack * MonoVirusStatus.stacks_on(_unit), cap)

	func modify_healing_received(_target: BattleUnit, amount: float) -> float:
		return amount * _keep()

	func modify_shield_received(_target: BattleUnit, amount: float) -> float:
		return amount * _keep()

	func tick(unit: BattleUnit, delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			unit.remove_status(self)
