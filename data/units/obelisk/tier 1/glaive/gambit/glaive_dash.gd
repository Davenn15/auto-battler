class_name GlaiveDash
extends RefCounted
## Glaive's dash (his Whirl In Ascension): to the free hex within reach that's next to the
## most enemies, sliding there quickly and leaving teal see-through afterimages.

const DASH_TIME := 0.2
const AFTERIMAGES := 4
const AFTERIMAGE_FADE := 0.35
const AFTERIMAGE_TINT := Color(0.2, 0.85, 0.8, 0.5)   # Glaive's teal, see-through


## Dashes `unit` to the best hex within `range_cells`. Returns false if it stayed put (no hex
## in reach is next to an enemy, or its own already is the best).
static func dash(unit: BattleUnit, range_cells: int) -> bool:
	var dest := best_cell(unit, range_cells)
	if dest == unit.cell:
		return false
	unit.lock_for(DASH_TIME)
	_afterimages(unit)
	unit.dash_to(dest, DASH_TIME)
	return true


## The free hex within `range_cells` (or its own) next to the most enemies; ties go to the
## nearest. Its own hex when no hex in reach is next to any enemy.
static func best_cell(unit: BattleUnit, range_cells: int) -> Vector2i:
	var enemies: Array[BattleUnit] = []
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other != null and other.alive and other.team != unit.team and other.is_targetable():
			enemies.append(other)
	var best := unit.cell
	var best_count := adjacent(unit, unit.cell, enemies)
	var best_distance := 0
	for cell in unit.grid.free_cells_in_range(unit.cell, range_cells):
		var count := adjacent(unit, cell, enemies)
		var distance := unit.grid.get_distance(unit.cell, cell)
		if count > best_count or (count == best_count and count > 0 and distance < best_distance):
			best = cell
			best_count = count
			best_distance = distance
	return best


static func adjacent(unit: BattleUnit, cell: Vector2i, enemies: Array[BattleUnit]) -> int:
	var count := 0
	for enemy in enemies:
		if unit.grid.get_distance(cell, enemy.cell) <= 1:
			count += 1
	return count


## Teal see-through copies of the unit dropped along the dash, each fading out.
static func _afterimages(unit: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or unit.sprite == null:
		return
	for i in AFTERIMAGES:
		if not is_instance_valid(unit) or not unit.is_inside_tree():
			return
		var ghost := Sprite2D.new()
		ghost.texture = unit.sprite.texture
		ghost.scale = unit.sprite.scale
		ghost.offset = unit.sprite.offset
		ghost.flip_h = unit.sprite.flip_h
		var material := ShaderMaterial.new()
		material.shader = KeepsakeVfx._shader("silhouette")
		material.set_shader_parameter("tint", AFTERIMAGE_TINT)
		ghost.material = material
		ghost.z_index = 4
		unit.get_tree().current_scene.add_child(ghost)
		ghost.global_position = unit.sprite.global_position
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "modulate:a", 0.0, AFTERIMAGE_FADE)
		tween.tween_callback(ghost.queue_free)
		await unit.get_tree().create_timer(DASH_TIME / AFTERIMAGES, true, true).timeout
