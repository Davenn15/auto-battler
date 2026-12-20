class_name ChargeSapPassive
extends Passive
## Contemptress's passive: her attacks gain Hit Effect: Sap Charge from the target (it loses
## up to that much Charge and she gains what it lost).

@export var charge: float = 5.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ChargeSapStatus.new(charge))


class ChargeSapStatus extends Status:
	var charge: float

	func _init(p_charge: float) -> void:
		charge = p_charge

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return ChargeSapHit.new(unit, charge)


class ChargeSapHit extends HitEffect:
	var thief   # untyped: may be freed
	var charge: float

	func _init(p_thief: BattleUnit, p_charge: float) -> void:
		thief = p_thief
		charge = p_charge

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(thief) or not thief.alive or not is_instance_valid(target):
			return
		var taken := minf(charge, target.charge)
		if taken <= 0.0:
			return
		target.charge -= taken
		target._update_charge_bar()
		thief.gain_charge(taken)
