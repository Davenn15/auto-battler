class_name PentUpGambit
extends Gambit
## Fydd's Gambit after The Feud: stuns his target for Stun Time seconds. B1 (Radius Cells
## above 0): stuns every enemy within that many cells of him instead.

@export var stun_time: float = 1.5
@export var radius_cells: int = 0


func can_use(caster: BattleUnit) -> bool:
	return not _victims(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	for enemy in _victims(caster):
		enemy.stun(stun_time, caster)


func _victims(caster: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	if radius_cells <= 0:
		var target := caster.target
		if caster._is_valid_target(target) and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range:
			found.append(target)
		return found
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and caster._is_valid_target(unit) \
				and caster.grid.get_distance(caster.cell, unit.cell) <= radius_cells:
			found.append(unit)
	return found
