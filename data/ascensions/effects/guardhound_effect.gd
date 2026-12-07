class_name GuardhoundEffect
extends Passive
## Ravall's hero Ascension (Guardhound): every attribute (Might, Insight, Celerity) he gains
## in combat goes to its Ward instead: Might to Might Ward, Insight to Insight Ward,
## Celerity to Celerity Ward. Losses still count as losses.

const WARD_OF := {
	Stats.Stat.MIGHT: Stats.Stat.MIGHT_WARD,
	Stats.Stat.INSIGHT: Stats.Stat.INSIGHT_WARD,
	Stats.Stat.CELERITY: Stats.Stat.CELERITY_WARD,
}


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(GuardhoundStatus.new())


class GuardhoundStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## Not a Bolster of its own: it only moves gains from one stat to another.
	func counts_as_bolster() -> bool:
		return false

	func modify_final_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if GuardhoundEffect.WARD_OF.has(stat):
			return value - _gained(unit, stat)
		for attribute in GuardhoundEffect.WARD_OF:
			if GuardhoundEffect.WARD_OF[attribute] == stat:
				return value + _gained(unit, attribute)
		return value

	## How much of `attribute` he has gained this combat (0 if it has only gone down).
	static func _gained(unit: BattleUnit, attribute: Stats.Stat) -> float:
		return maxf(unit.get_stat_before_final(attribute) - _before_combat(unit, attribute), 0.0)

	## `attribute` from his base and everything from outside combat (Keepsakes, Ascensions,
	## Shards) only.
	static func _before_combat(unit: BattleUnit, attribute: Stats.Stat) -> float:
		var value: float = unit.base_stats.get(attribute, 0.0)
		for status in unit.statuses:
			if not status.is_combat_stat_change():
				value = status.modify_stat(unit, attribute, value)
		return value
