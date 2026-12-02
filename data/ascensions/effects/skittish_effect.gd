class_name SkittishEffect
extends Passive
## Vestibule's hero Ascension (Skittish): whenever it plays its Gambit, it dashes 1 hex to
## the free neighbouring hex farthest from the enemies (even if that's no farther than where
## it stood) and gains Dodge dodge chance for Duration seconds, flickering half see-through
## while it lasts.

@export_range(0.0, 1.0, 0.01) var dodge: float = 0.5
@export var duration: float = 2.0

const DASH_TIME := 0.15


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(SkittishStatus.new(self))


## The free neighbouring hex whose nearest enemy is farthest away (ties: the most total
## distance from all enemies, then the first found). Its own hex when no neighbour is free.
static func flee_cell(unit: BattleUnit) -> Vector2i:
	var enemies: Array[BattleUnit] = []
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other != null and other.alive and other.team != unit.team:
			enemies.append(other)
	var best := unit.cell
	var best_near := -1
	var best_total := -1
	for cell in unit.grid.free_cells_in_range(unit.cell, 1):
		if cell == unit.cell:
			continue
		var near := 1 << 20
		var total := 0
		for enemy in enemies:
			var d := unit.grid.get_distance(cell, enemy.cell)
			near = mini(near, d)
			total += d
		if near > best_near or (near == best_near and total > best_total):
			best = cell
			best_near = near
			best_total = total
	return best


class SkittishStatus extends Status:
	var effect: SkittishEffect
	var _dodge_left := 0.0

	func _init(p_effect: SkittishEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		if not unit.alive:
			return
		_dodge_left = effect.duration
		var dest := SkittishEffect.flee_cell(unit)
		if dest != unit.cell:
			unit.lock_for(SkittishEffect.DASH_TIME)
			unit.force_move(dest, SkittishEffect.DASH_TIME)

	func tick(unit: BattleUnit, delta: float) -> void:
		if _dodge_left <= 0.0:
			return
		_dodge_left = maxf(_dodge_left - delta, 0.0)
		_flicker(unit)

	## While it can dodge, Vestibule is half see-through and flickers.
	func _flicker(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled() or unit.sprite == null:
			return
		_time += unit.get_physics_process_delta_time()
		var alpha := 1.0 if _dodge_left <= 0.0 else 0.45 + 0.2 * sin(_time * 40.0)
		unit.sprite.self_modulate.a = alpha

	var _time := 0.0

	func on_removed(unit: BattleUnit) -> void:
		if is_instance_valid(unit) and unit.sprite != null:
			unit.sprite.self_modulate.a = 1.0

	func modify_dodge_chance(_unit: BattleUnit, chance: float) -> float:
		return chance + effect.dodge if _dodge_left > 0.0 else chance
