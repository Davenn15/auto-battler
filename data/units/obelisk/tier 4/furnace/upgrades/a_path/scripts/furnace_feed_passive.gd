class_name FurnaceFeedPassive
extends Passive
## Furnace A2: whenever an enemy dies within Range Cells of Furnace, Furnace heals for Heal
## Share of that enemy's max health.

@export var range_cells: int = 2
@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Feeder.new(self))


class Feeder extends Status:
	const RECHECK := 0.25
	var passive: FurnaceFeedPassive
	var _holder   # untyped
	var _watching := {}
	var _recheck := 0.0

	func _init(p_passive: FurnaceFeedPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active:
			return
		_recheck -= delta
		if _recheck > 0.0:
			return
		_recheck = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other == null or other.team == unit.team or not other.alive:
				continue
			if not _watching.has(other.get_instance_id()):
				_watching[other.get_instance_id()] = true
				other.died.connect(_on_died)

	func _on_died(dead: BattleUnit) -> void:
		if not is_instance_valid(_holder) or not _holder.alive or not _holder.active:
			return
		var furnace: BattleUnit = _holder
		if furnace.grid.get_distance(furnace.cell, dead.cell) > passive.range_cells:
			return
		furnace.heal(dead.max_health * passive.heal_share, furnace.get_instance_id(), true, false, self)
		if KeepsakeVfx.enabled():
			KeepsakeVfx.recycle_orb(dead.global_position, furnace)
