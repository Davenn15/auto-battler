class_name OrderlyPassive
extends Passive
## Puniform A (Orderly): gains Might, plus Ordered Might more for Ordered Duration seconds
## each time it receives Orders (see Orders). Receiving Orders again restarts the time.

@export var might: float = 15.0
@export var ordered_might: float = 30.0
@export var ordered_duration: float = 4.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(OrderlyStatus.new(self))


class OrderlyStatus extends Status:
	var passive: OrderlyPassive
	var _ordered_left := 0.0

	func _init(p_passive: OrderlyPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func is_combat_stat_change() -> bool:
		return false   # its own Might, not a buff in combat

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat != Stats.Stat.MIGHT:
			return value
		return value + passive.might + (passive.ordered_might if _ordered_left > 0.0 else 0.0)

	func on_ordered(unit: BattleUnit, _by) -> void:
		_ordered_left = passive.ordered_duration
		unit.show_float_text("Orderly", Color(0.91, 0.84, 0.66))

	func tick(_unit: BattleUnit, delta: float) -> void:
		if _ordered_left > 0.0:
			_ordered_left = maxf(_ordered_left - delta, 0.0)
