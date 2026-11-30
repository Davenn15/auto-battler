class_name GritAuraEffect
extends Passive
## An Ascension effect (Cerceval, Crimson Host): the unit and every ally within Radius
## Cells have Grit Bonus more Grit, for as long as they stay that close (and it's alive).

@export var radius_cells: int = 2
@export var grit_bonus: float = 30.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(HostStatus.new(self))


## On the unit: hands its allies in range the Grit buff each step.
class HostStatus extends Status:
	var effect: GritAuraEffect

	func _init(p_effect: GritAuraEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not unit.alive or not unit.is_inside_tree():
			return
		var id := unit.get_instance_id()
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or not ally.alive or ally.team != unit.team \
					or unit.grid.get_distance(unit.cell, ally.cell) > effect.radius_cells:
				continue
			if not ally.statuses.any(func(s): return s is HostGrit and s.source_id == id):
				ally.add_status(HostGrit.new(id, effect))


## On each unit in range: the Grit, gone once it leaves range or the giver dies.
class HostGrit extends Status:
	var source_id: int
	var effect: GritAuraEffect

	func _init(p_source_id: int, p_effect: GritAuraEffect) -> void:
		source_id = p_source_id
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + effect.grit_bonus if stat == Stats.Stat.GRIT else value

	func tick(unit: BattleUnit, _delta: float) -> void:
		var source := instance_from_id(source_id) as BattleUnit
		if source == null or not source.alive or unit.grid.get_distance(unit.cell, source.cell) > effect.radius_cells:
			unit.remove_status(self)
