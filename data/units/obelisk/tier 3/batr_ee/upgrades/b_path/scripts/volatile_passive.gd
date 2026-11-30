class_name VolatilePassive
extends Passive
## Battery B (Volatile) and B1:
##   B: whenever Battery expends Voltage (its stacks clearing after a Gambit counts), it
##   gains a Shield of (Shield + Shield Insight Scaling x Insight) per Voltage expended, for
##   Shield Duration seconds.
##   B1 (Wards Per Voltage): +that much to each Ward per Voltage it has.

@export var shield: float = 0.0
@export var shield_insight_scaling: float = 0.0
@export var shield_duration: float = 4.0
@export var wards_per_voltage: float = 0.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Volatile.new(self))


class Volatile extends Status:
	var passive: VolatilePassive

	func _init(p_passive: VolatilePassive) -> void:
		passive = p_passive

	func on_voltage_spent(unit: BattleUnit, amount: float) -> void:
		var per := Stats.scaled(passive.shield, passive.shield_insight_scaling, unit.get_stat(Stats.Stat.INSIGHT))
		if per > 0.0 and amount > 0.0 and unit.alive:
			unit.add_shield(per * amount, passive.shield_duration, unit.get_instance_id(), false, false, self)

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if passive.wards_per_voltage <= 0.0 or not stat in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			return value
		var voltage := VoltageStatus.of(unit)
		return value + passive.wards_per_voltage * floorf(voltage.stacks) if voltage != null else value
