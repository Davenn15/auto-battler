class_name LowHealthFrenzyEffect
extends Passive
## An Ascension effect (Bescard, Thirsting): the unit gains up to Max Might and Max
## Vampirism as Determination: nothing at full health, all of it at 25% health or below.

@export var max_might: float = 40.0
@export_range(0.0, 1.0, 0.01) var max_vampirism: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ThirstingStatus.new(self))


class ThirstingStatus extends DeterminationBonus:
	var effect: LowHealthFrenzyEffect

	func _init(p_effect: LowHealthFrenzyEffect) -> void:
		effect = p_effect
		bonuses = {Stats.Stat.MIGHT: effect.max_might, Stats.Stat.VAMPIRISM: effect.max_vampirism}
