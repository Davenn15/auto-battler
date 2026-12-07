class_name DoorWardenEffect
extends Passive
## Dorrigan's hero Ascension (The Door Warden): Determination: up to Max Insight Insight and
## Max Parry Chance chance to Parry every attack (melee and projectile alike), from nothing
## at full health to all of it at 25% health or below.

@export var max_insight: float = 50.0
@export var max_parry_chance: float = 0.5


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(DoorWardenStatus.new(self))


class DoorWardenStatus extends DeterminationBonus:
	func _init(effect: DoorWardenEffect) -> void:
		bonuses = {Stats.Stat.INSIGHT: effect.max_insight, DeterminationBonus.PARRY: effect.max_parry_chance}
