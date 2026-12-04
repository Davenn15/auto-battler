class_name LowHealthWardPassive
extends Passive
## Determination: the lower the unit's health, the higher its wards (full at 25% health).

## Added to all three wards at full Determination (25% health or below).
@export var max_ward_bonus: float = 60.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LowHealthWardStatus.new(max_ward_bonus))
