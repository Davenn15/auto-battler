class_name SwiftnessEffect
extends Passive
## Grants one instance of the Swiftness keyword (see Swiftness).


func on_battle_start(unit: BattleUnit) -> void:
	Swiftness.grant(unit)
