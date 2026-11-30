class_name DazingPassive
extends Passive
## Codger: every hit of his Gambit damage stuns the enemy for Stun Duration seconds.

@export var stun_duration: float = 1.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(DazingStatus.new(self))


class DazingStatus extends Status:
	var passive: DazingPassive

	func _init(p_passive: DazingPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_u: BattleUnit) -> bool:
		return false

	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, _amount: float) -> void:
		if not is_instance_valid(target) or not target.alive:
			return
		target.stun(passive.stun_duration, unit)
		CodgerMark.note(target, unit, target._stunned_time)
