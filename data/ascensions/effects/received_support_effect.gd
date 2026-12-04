class_name ReceivedSupportEffect
extends Passive
## An Ascension effect (Neutral Protector): healing and shielding the unit receives is Share
## more effective (0.2 = 20% more), from any source.

@export_range(0.0, 2.0, 0.05) var share: float = 0.2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(SupportBoostStatus.new(self))


class SupportBoostStatus extends Status:
	var effect: ReceivedSupportEffect

	func _init(p_effect: ReceivedSupportEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_healing_received(_unit: BattleUnit, amount: float) -> float:
		return amount * (1.0 + effect.share)

	func modify_shield_received(_unit: BattleUnit, amount: float) -> float:
		return amount * (1.0 + effect.share)
