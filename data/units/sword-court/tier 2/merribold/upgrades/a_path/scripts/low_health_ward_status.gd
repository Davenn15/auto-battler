class_name LowHealthWardStatus
extends DeterminationBonus
## Adds Wards that grow as the unit's health drops.
## Determination: none at full health, all of max_bonus at 25% health or below.

const WARDS := [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]

var max_bonus: float


func _init(p_max_bonus: float) -> void:
	max_bonus = p_max_bonus
	for stat in WARDS:
		bonuses[stat] = max_bonus
