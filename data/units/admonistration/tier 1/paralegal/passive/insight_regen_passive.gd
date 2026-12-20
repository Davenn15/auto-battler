class_name InsightRegenPassive
extends Passive
## Paralegal's passive: its Insight adds Bonus percent more Charge Regen than it normally
## would (Stats.INSIGHT_CHARGE_REGEN per point).

@export var bonus: float = 50.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(InsightRegenStatus.new(bonus))


class InsightRegenStatus extends Status:
	var bonus: float

	func _init(p_bonus: float) -> void:
		bonus = p_bonus

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_charge_regen(unit: BattleUnit, regen: float) -> float:
		if not Stats.insight_charge_regen:
			return regen
		var insight := maxf(unit.get_stat(Stats.Stat.INSIGHT), 0.0)
		return regen + Stats.INSIGHT_CHARGE_REGEN * insight * bonus / 100.0
