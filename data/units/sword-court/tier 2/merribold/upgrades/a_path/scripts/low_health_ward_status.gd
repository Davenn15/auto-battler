class_name LowHealthWardStatus
extends Status
## Adds wards that grow as the unit's health drops.

const WARDS := [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]

var max_bonus: float


func _init(p_max_bonus: float) -> void:
	max_bonus = p_max_bonus


## Determination: none at full health, all of max_bonus at 25% health or below.
func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
	if stat not in WARDS:
		return value
	var missing := Determination.share(unit)   # Determination: full at 25% health
	return value + max_bonus * missing
