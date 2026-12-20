class_name CastOverhealthPassive
extends Passive
## Matrimite A1: the Lovebugs both gain Amount Overhealth whenever either casts its Gambit.

@export var amount: float = 40.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Lovebugs.CastOverhealthStatus.new(amount))
