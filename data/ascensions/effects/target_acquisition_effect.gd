class_name TargetAcquisitionEffect
extends Passive
## An Ascension effect (Obelisk, Target Acquisition; the whole army): when one of your
## damaging Beams reaches its Max Ramp on a target, every enemy it's hitting then (its
## target, its ricochets and its extra Beams) is Coiled for Duration seconds and given
## Stacks of Mono-Virus. Once per lock-on: the Beam has to switch targets (and ramp up again)
## to do it again. Shield Beam doesn't count: it shields allies. See Beam.reached_max_ramp.

@export var duration: float = 2.0
@export var stacks: int = 2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(TargetAcquisitionStatus.new(self))


class TargetAcquisitionStatus extends Status:
	var effect: TargetAcquisitionEffect

	func _init(p_effect: TargetAcquisitionEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_beam_max_ramp(unit: BattleUnit, enemies: Array) -> void:
		var credit := unit.get_credit_id()
		for enemy in enemies:
			if not is_instance_valid(enemy) or not enemy.alive or enemy.team == unit.team:
				continue
			Coil.apply(enemy, effect.duration, unit)
			MonoVirusStatus.infect(enemy, effect.stacks, credit)
