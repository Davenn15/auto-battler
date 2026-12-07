class_name LaserOpticsEffect
extends Passive
## An Ascension effect (Obelisk, Laser Optics; a chosen unit): its attack becomes a Beam,
## given by BeamStatus.grant (the unit's accent colour, a free note). A unit that already has a
## Beam instead gets Ramp Speed
## and Max Ramp more on every Beam it has.

## 0.05 = +5% Ramp Speed (a second); 0.5 = +50% Max Ramp.
@export var ramp_speed: float = 0.05
@export var max_ramp: float = 0.5


func on_battle_start(unit: BattleUnit) -> void:
	# Read from its abilities, not its statuses, so the order passives start in can't matter.
	var already := Beam.has_beam_of_its_own(unit)
	unit.add_status(LaserOpticsStatus.new(self, already))
	if not already:
		BeamStatus.grant(unit)   # in the unit's accent colour, on a free note


class LaserOpticsStatus extends Status:
	var effect: LaserOpticsEffect
	var boosts := false   # true: the unit had a Beam of its own, so its Beams ramp faster

	func _init(p_effect: LaserOpticsEffect, p_boosts: bool) -> void:
		effect = p_effect
		boosts = p_boosts

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_beam(_unit: BattleUnit, settings: Beam.Settings) -> void:
		if boosts:
			settings.ramp_speed += effect.ramp_speed
			settings.max_ramp += effect.max_ramp
