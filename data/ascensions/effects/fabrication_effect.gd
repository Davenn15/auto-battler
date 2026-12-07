class_name FabricationEffect
extends Passive
## An Ascension effect (Obelisk, Fabrication; the whole army): each unit gains Regeneration
## and Insight for every Keepsake it has equipped (Shards don't count).

@export var regeneration: float = 2.0
@export var insight: float = 5.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(FabricationStatus.new(self))


class FabricationStatus extends Status:
	var effect: FabricationEffect

	func _init(p_effect: FabricationEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.INSIGHT:
			return value + effect.insight * held(unit)
		return value

	func modify_health_regen(unit: BattleUnit, regen: float) -> float:
		return regen + effect.regeneration * held(unit)

	## Keepsakes the unit has equipped, not counting Shards.
	static func held(unit: BattleUnit) -> int:
		return unit.keepsakes.reduce(func(n, k): return n + (0 if k.is_shard else 1), 0)
