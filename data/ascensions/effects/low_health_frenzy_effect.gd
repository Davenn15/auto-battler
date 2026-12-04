class_name LowHealthFrenzyEffect
extends Passive
## An Ascension effect (Bescard, Thirsting): the unit gains up to Max Might and Max
## Vampirism as Determination: nothing at full health, all of it at 25% health or below.

@export var max_might: float = 40.0
@export_range(0.0, 1.0, 0.01) var max_vampirism: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ThirstingStatus.new(self))


class ThirstingStatus extends Status:
	var effect: LowHealthFrenzyEffect

	func _init(p_effect: LowHealthFrenzyEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat != Stats.Stat.MIGHT and stat != Stats.Stat.VAMPIRISM:
			return value
		var missing := Determination.share(unit)   # Determination: full at 25% health
		if stat == Stats.Stat.MIGHT:
			return value + effect.max_might * missing
		return value + effect.max_vampirism * missing
