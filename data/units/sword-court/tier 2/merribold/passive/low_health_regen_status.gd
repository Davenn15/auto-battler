class_name LowHealthRegenStatus
extends DeterminationBonus
## Adds health regen that grows as the unit's health drops.
## Determination: none at full health, all of max_bonus at 25% health or below.

var max_bonus: float   # extra regen per second at full Determination (Bellow reads it)


func _init(p_max_bonus: float) -> void:
	max_bonus = p_max_bonus
	bonuses = {DeterminationBonus.REGEN: max_bonus}
