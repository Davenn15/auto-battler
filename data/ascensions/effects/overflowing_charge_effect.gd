class_name OverflowingChargeEffect
extends Passive
## An Ascension effect (Obelisk, Overflowing Charge; a chosen unit): it gains Regen Health
## Regeneration, and any of its Regeneration (from every source) that would heal past its
## max health becomes Charge instead, Charge Per Health for each point.

@export var regen: float = 15.0
@export var charge_per_health: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(OverflowingChargeStatus.new(self))


class OverflowingChargeStatus extends Status:
	var effect: OverflowingChargeEffect

	func _init(p_effect: OverflowingChargeEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_health_regen(_unit: BattleUnit, value: float) -> float:
		return value + effect.regen

	## Runs just before the unit's Regeneration heals it this frame (BattleUnit's physics
	## step ticks statuses first): whatever won't fit under max health turns into Charge.
	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive or unit.gambit == null:
			return
		var healing := unit.get_health_regen() * delta
		var overflow := healing - maxf(unit.max_health - unit.health, 0.0)
		if overflow > 0.0:
			unit.gain_charge(overflow * effect.charge_per_health)
