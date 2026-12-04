class_name CircleSlashGambit
extends Gambit
## Ravall's Gambit: swings his sword in a circle, making a normal attack (with his Hit
## Effects) on every enemy within Radius Cells of him.

@export var radius_cells: int = 1


func can_use(caster: BattleUnit) -> bool:
	return not enemies_around(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	RavallFx.sweep(caster)
	for enemy in enemies_around(caster):
		if not caster.alive:
			return
		if enemy.alive:
			caster.bonus_attack(enemy)


func enemies_around(caster: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and caster._is_valid_target(unit) \
				and caster.grid.get_distance(caster.cell, unit.cell) <= radius_cells:
			found.append(unit)
	return found
