class_name MerriboldPassive
extends Passive
## The lower the unit's health, the faster it regenerates.

## Extra regen per second at full Determination (25% health or below), rising evenly
## from nothing at full health.
@export var max_bonus_regen: float = 30.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LowHealthRegenStatus.new(max_bonus_regen))
