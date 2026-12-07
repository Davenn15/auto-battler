class_name MagesBestFriendEffect
extends Passive
## Ravall's hero Ascension (Mage's Best Friend): Companion's Hit Effect also gives Insight
## Insight, to him and his Companion alike (with Feral, by the same shares as its Might).

@export var insight: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	CompanionPassive.CompanionLink.of(unit).insight_per_hit += insight
