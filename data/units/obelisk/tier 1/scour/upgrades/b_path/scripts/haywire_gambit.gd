class_name HaywireGambit
extends Gambit
## Scour goes haywire: dashes up to Dash Cells hexes to the spot where his blast would catch
## the most enemies, then detonates, dealing Pure Damage to every enemy within Radius Cells
## (and with B2 Coiling them) and dying
## (unless something saves him from death, like his hero Ascension).
## He's dead afterwards, so he doesn't count toward the surviving Aura that damages the
## losing player. Damage per enemy = Damage + Might Scaling x Might.

@export var dash_cells: int = 3
@export var dash_time: float = 0.3
@export var radius_cells: int = 1
@export var damage: float = 250.0
@export var might_scaling: float = 1.5
## B2: every enemy the blast hits is Coiled for this many seconds (0: none).
@export var coil_time: float = 0.0


## Only goes off if some spot in reach would catch an enemy, so he doesn't blow up for nothing.
func can_use(caster: BattleUnit) -> bool:
	return _best_spot(caster)["count"] > 0


func execute(caster: BattleUnit) -> void:
	if not _alive(caster):
		return
	var spot: Dictionary = _best_spot(caster)
	if spot["count"] <= 0:
		return
	if spot["cell"] != caster.cell:
		caster.lock_for(dash_time)
		await caster.dash_to(spot["cell"], dash_time)
	if not _alive(caster):
		return
	var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT))
	KeepsakeVfx.haywire_blast(caster, radius_cells)
	caster.show_float_text("BOOM", HAYWIRE_COLOR)
	for enemy in _enemies_near(caster, caster.cell):
		BattleUnit.gambit_hit_next(caster, enemy)   # can be Parried (Counterspell)
		var dealt := enemy.take_damage(hit, 0, Stats.DamageType.PURE, true, caster)   # always Pure Damage
		BattleUnit.gambit_damage_dealt(caster, enemy, dealt)   # Gambit damage (see BattleUnit)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
		if coil_time > 0.0 and enemy.alive:
			Coil.apply(enemy, coil_time, caster)
	# The blast kills him, unless something saves him from death (his hero Ascension).
	caster.health = 0.0
	if not caster._escapes_death():
		caster.kill()


## {"cell": where to blow up, "count": enemies the blast would catch there}. His own cell
## or any free cell within dash range; ties go to the nearest.
func _best_spot(caster: BattleUnit) -> Dictionary:
	var best := {"cell": caster.cell, "count": _enemies_near(caster, caster.cell).size()}
	var cells := caster.grid.free_cells_in_range(caster.cell, dash_cells)
	cells.sort_custom(func(a, b): return caster.grid.get_distance(caster.cell, a) < caster.grid.get_distance(caster.cell, b))
	for cell in cells:
		var count := _enemies_near(caster, cell).size()
		if count > best["count"]:
			best = {"cell": cell, "count": count}
	return best


func _enemies_near(caster: BattleUnit, center: Vector2i) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(center, unit.cell) <= radius_cells:
			result.append(unit)
	return result


## Untyped on purpose: the unit may have been freed by the time this is called.
func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive


const HAYWIRE_COLOR := Color(1.0, 0.55, 0.15)
