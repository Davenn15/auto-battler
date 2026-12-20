class_name SelfLovePassive
extends Passive
## Matrimite A2: Matrimite also gains every bonus granted by being a Lovebug.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Lovebugs.SelfLoveStatus.new())
