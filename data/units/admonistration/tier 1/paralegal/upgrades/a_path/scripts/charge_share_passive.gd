class_name ChargeSharePassive
extends Passive
## Paralegal A1: whenever an ally within Range Cells casts its Gambit, Paralegal gains
## Share of the Charge it spent.

@export_range(0.0, 1.0, 0.01) var share: float = 0.25
@export var range_cells: int = 3


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ChargeShareStatus.new(self))


class ChargeShareStatus extends Status:
	const RECHECK := 0.5   # seconds between looks for allies to listen to (summons appear later)
	var passive: ChargeSharePassive
	var _holder: BattleUnit
	var _listening := {}
	var _timer := 0.0

	func _init(p_passive: ChargeSharePassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, delta: float) -> void:
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if not _listening.has(ally.get_instance_id()):
				_listening[ally.get_instance_id()] = true
				ally.gambit_cast.connect(_on_ally_cast)

	## Fires as the ally starts its cast, before its Charge is emptied.
	func _on_ally_cast(ally: BattleUnit) -> void:
		if not is_instance_valid(_holder) or not _holder.alive or not _holder.active:
			return
		if _holder.grid.get_distance(_holder.cell, ally.cell) > passive.range_cells:
			return
		_holder.gain_charge(ally.charge * passive.share)
