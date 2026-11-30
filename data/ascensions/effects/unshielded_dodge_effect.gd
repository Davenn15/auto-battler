class_name UnshieldedDodgeEffect
extends Passive
## An Ascension effect (Gallavost, Barren): while the unit has no Shield, it has Dodge
## Bonus more dodge chance.

@export_range(0.0, 1.0, 0.01) var dodge_bonus: float = 0.4


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(BarrenStatus.new(self))


class BarrenStatus extends Status:
	var effect: UnshieldedDodgeEffect

	func _init(p_effect: UnshieldedDodgeEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_dodge_chance(unit: BattleUnit, chance: float) -> float:
		return chance + effect.dodge_bonus if unit.get_shield() <= 0.0 else chance
