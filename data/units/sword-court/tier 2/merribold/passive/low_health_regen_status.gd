class_name LowHealthRegenStatus
extends Status
## Adds health regen that grows as the unit's health drops.

var max_bonus: float   # extra regen per second at (near) zero health


func _init(p_max_bonus: float) -> void:
	max_bonus = p_max_bonus


## Determination: none at full health, all of max_bonus at 25% health or below.
func modify_health_regen(unit: BattleUnit, regen: float) -> float:
	var missing := Determination.share(unit)   # Determination: full at 25% health
	return regen + max_bonus * missing
