class_name FranticSequencingEffect
extends Passive
## Injector's hero Ascension (Frantic Sequencing): it gains Insight the lower its health gets,
## from none at full health up to Max Insight at no health (in a straight line: at half
## health, half of it).

@export var max_insight: float = 100.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	var status := FranticStatus.new()
	status.max_insight = max_insight
	unit.add_status(status)


class FranticStatus extends Status:
	var max_insight: float

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		if which != Stats.Stat.INSIGHT or unit.max_health <= 0.0:
			return value
		var missing := clampf(1.0 - unit.health / unit.max_health, 0.0, 1.0)
		return value + max_insight * missing
