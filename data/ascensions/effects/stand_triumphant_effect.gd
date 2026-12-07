class_name StandTriumphantEffect
extends Passive
## An Ascension effect (Stand Triumphant): when Overtime starts, each of your units still
## alive gains Glory. Units that join the fight after it starts (summons) don't.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(StandTriumphantStatus.new())


class StandTriumphantStatus extends Status:
	var _unit: BattleUnit
	var _manager: BattleManager

	func blocks_charge_gain(_unit_: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_unit = unit
		_manager = unit.get_tree().get_first_node_in_group("battle_manager") as BattleManager
		if _manager == null or _manager.in_overtime:
			return   # Overtime has already started: too late for this unit
		_manager.overtime_started.connect(_on_overtime_started)

	func on_removed(_unit_: BattleUnit) -> void:
		if is_instance_valid(_manager) and _manager.overtime_started.is_connected(_on_overtime_started):
			_manager.overtime_started.disconnect(_on_overtime_started)

	func _on_overtime_started() -> void:
		if is_instance_valid(_unit) and _unit.alive and _unit.active:
			_unit.gain_glory()
