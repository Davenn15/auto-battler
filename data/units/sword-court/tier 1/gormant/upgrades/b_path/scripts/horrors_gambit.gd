class_name HorrorsGambit
extends Gambit
## Path B: Gormant unleashes the horrors beneath his cloak in a cone toward his target (or,
## if it's out of reach, wherever the cone catches the most enemies), Hindering every enemy
## in it. B1 also makes them Bleed; B2 makes the cone reach farther.

## How far the cone reaches, in hex cells.
@export var range_cells: int = 2
## Total width of the cone in degrees.
@export_range(10.0, 360.0, 1.0) var cone_angle: float = 100.0
@export_range(0.0, 1.0, 0.05) var hinder_share: float = 0.3
@export var hinder_time: float = 4.0
## Bleed added to every enemy in the cone (B1). 0 = none.
@export var bleed: float = 0.0


## Only casts with an enemy in reach, so Charge isn't wasted.
func can_use(caster: BattleUnit) -> bool:
	return not _enemies_in_range(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var enemies := _enemies_in_range(caster)
	if enemies.is_empty():
		return
	var aim := _aim(caster, enemies)
	GormantFx.tendrils(caster, aim, range_cells * caster.grid.cell_spacing(), deg_to_rad(cone_angle / 2.0))
	for enemy in _enemies_in_cone(caster, enemies, aim):
		if not enemy.alive:
			continue
		var power := caster.wrack_effect_multiplier(Stats.EffectKind.CONTROL, false, enemy)
		HinderStatus.hinder(enemy, hinder_share, hinder_time * power)
		if bleed > 0.0:
			Bleed.apply(enemy, bleed, caster)


func _enemies_in_range(caster: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		if caster.grid.get_distance(caster.cell, unit.cell) <= range_cells:
			result.append(unit)
	return result


## His target if it's in reach; otherwise the aim (at each enemy in turn, nearest first)
## that catches the most.
func _aim(caster: BattleUnit, enemies: Array[BattleUnit]) -> Vector2:
	var origin := caster.global_position
	var t := caster.target
	if caster._is_valid_target(t) and enemies.has(t):
		var dir := (t.global_position - origin).normalized()
		if dir != Vector2.ZERO:
			return dir
	var sorted := enemies.duplicate()
	sorted.sort_custom(func(a, b): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	var best_dir := Vector2.RIGHT
	var best_count := -1
	for enemy in sorted:
		var dir: Vector2 = (enemy.global_position - origin).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		var count := _enemies_in_cone(caster, enemies, dir).size()
		if count > best_count:
			best_count = count
			best_dir = dir
	return best_dir


func _enemies_in_cone(caster: BattleUnit, enemies: Array[BattleUnit], dir: Vector2) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	var half := deg_to_rad(cone_angle / 2.0)
	for enemy in enemies:
		var to_enemy := enemy.global_position - caster.global_position
		if to_enemy.length() < 1.0 or absf(dir.angle_to(to_enemy)) <= half:
			result.append(enemy)
	return result
