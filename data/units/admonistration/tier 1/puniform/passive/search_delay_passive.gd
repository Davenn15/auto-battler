class_name SearchDelayPassive
extends Passive
## Puniform's passive: whenever it needs a new target (as combat starts, or once its target
## is gone), it stands still for Delay seconds before choosing one. Switching from one
## target to another it still has doesn't wait. Its high Health and Might are its own stats.

## Seconds it stands still before choosing a new target.
@export var delay: float = 1.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(SearchStatus.new(delay))


class SearchStatus extends Status:
	var delay: float
	var _left := -1.0   # seconds still to wait; below 0 when it isn't searching

	func _init(p_delay: float) -> void:
		delay = p_delay

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_target_choice(unit: BattleUnit, choice: BattleUnit, _exclude: BattleUnit) -> BattleUnit:
		if unit._is_valid_target(unit.target):
			return choice   # trading one target for another: no search
		if choice == null:
			_left = -1.0
			return null
		if _left < 0.0:
			_left = delay
		if _left > 0.0:
			return null   # still looking
		_left = -1.0
		return choice

	func tick(_unit: BattleUnit, delta: float) -> void:
		if _left > 0.0:
			_left = maxf(_left - delta, 0.0)
