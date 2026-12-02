class_name WrapGambit
extends Gambit
## Furnace's base Gambit: Furnace gains Ward Bonus of each Ward for Ward Duration seconds,
## then extends its tangling wires and Coils every enemy within Range Cells for Duration
## seconds (Hindered by Hinder Share, no moving or casting; see Coil).
##   A (Pull Cells): each enemy it Coils is pulled that many hexes closer.
##   A1: while an enemy is Coiled by Furnace, Furnace Saps Sap Wards of each Ward and Sap
##       Health Share of its max health from it every second.

@export var ward_bonus: float = 50.0
@export var ward_duration: float = 3.0
@export var range_cells: int = 2
@export var duration: float = 3.0
@export_range(0.0, 1.0, 0.05) var hinder_share: float = 0.4
@export var pull_cells: int = 0
@export var sap_wards: float = 0.0
@export_range(0.0, 1.0, 0.01) var sap_health_share: float = 0.0

const PULL_TIME := 0.2


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	for status in caster.statuses.duplicate():
		if status is Warded:
			caster.remove_status(status)   # a fresh boost replaces the old one
	caster.add_status(Warded.new(ward_bonus, ward_duration))
	caster.show_float_text("Tangling Wires", FurnacePassive.LIGHT)
	for target in _targets(caster):
		var coil := Coil.apply(target, duration, caster, hinder_share)
		if coil == null:
			continue
		for status in target.statuses.duplicate():
			if status is Tangled and status.furnace_id == caster.get_instance_id():
				target.remove_status(status)
		target.add_status(Tangled.new(caster, self))
		if pull_cells > 0:
			_pull(caster, target)


## Every targetable enemy within range_cells.
func _targets(caster: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or not enemy.alive or enemy.team == caster.team or not enemy.is_targetable():
			continue
		if caster.grid.get_distance(caster.cell, enemy.cell) <= range_cells:
			found.append(enemy)
	return found


func _pull(caster: BattleUnit, target: BattleUnit) -> void:
	var dest := pull_destination(caster, target, pull_cells)
	if dest != target.cell:
		target.lock_for(PULL_TIME)
		await target.force_move(dest, PULL_TIME)


## Where a pull leaves `target`: up to `cells` steps toward `caster`, each into the free
## neighbouring cell nearest it, never its own cell. Stops when the way is blocked. Units
## immune to crowd control stay put (Coil itself stops walking, not being dragged).
static func pull_destination(caster: BattleUnit, target: BattleUnit, cells: int) -> Vector2i:
	if target.is_cc_immune():
		return target.cell
	var grid := caster.grid
	var at := target.cell
	for i in cells:
		var best := at
		var best_distance := grid.get_distance(at, caster.cell)
		for offset in BladehookGambit.HEX_NEIGHBOURS:
			var next: Vector2i = at + offset
			if not grid.can_place(next) or next == caster.cell:
				continue
			var distance := grid.get_distance(next, caster.cell)
			if distance < best_distance:
				best = next
				best_distance = distance
		if best == at:
			break
		at = best
	return at


## On Furnace: its extra Wards for a few seconds.
class Warded extends Status:
	var bonus: float
	var time_left: float

	func _init(p_bonus: float, p_time: float) -> void:
		bonus = p_bonus
		time_left = p_time

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.MIGHT_WARD or stat == Stats.Stat.INSIGHT_WARD or stat == Stats.Stat.CELERITY_WARD:
			return value + bonus
		return value

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)


## On an enemy Furnace has Coiled: the cables from Furnace to it, and (A1) the Sap every
## second. Ends with the Coil, or when Furnace dies.
class Tangled extends Status:
	var furnace   # untyped: may be freed
	var furnace_id: int
	var gambit: WrapGambit
	var _sap_timer := 0.0
	var _cables: Cables

	func _init(p_furnace: BattleUnit, p_gambit: WrapGambit) -> void:
		furnace = p_furnace
		furnace_id = p_furnace.get_instance_id()
		gambit = p_gambit

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled():
			return
		_cables = Cables.new()
		_cables.furnace = furnace
		_cables.target = unit
		_cables.glowing = gambit.sap_wards > 0.0 or gambit.sap_health_share > 0.0   # A1
		_cables.z_index = 11
		unit.get_parent().add_child(_cables)
		_cables.global_position = Vector2.ZERO

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_cables):
			_cables.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		if not is_instance_valid(furnace) or not furnace.alive or Coil.on(unit, furnace) == null:
			unit.remove_status(self)
			return
		if gambit.sap_wards <= 0.0 and gambit.sap_health_share <= 0.0:
			return
		_sap_timer += delta
		if _sap_timer < 1.0:
			return
		_sap_timer -= 1.0
		if gambit.sap_wards > 0.0:
			for ward in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
				Sap.stat(furnace, unit, ward, gambit.sap_wards)
		if gambit.sap_health_share > 0.0:
			var amount := unit.max_health * gambit.sap_health_share * unit.debuff_strength()
			if amount > 0.0:
				unit.resize_health(unit.max_health - amount, unit.health - amount)
				furnace.resize_health(furnace.max_health + amount, furnace.health + amount)


## Furnace's tether to an enemy it has Coiled, in the Coil's dark cable. It lashes out from
## Furnace over Reach Time, wavy, and stays as a wavy tether. Glowing (A1, while it Saps):
## a taut tether with pink heat pulsing along it back into Furnace.
class Cables extends Node2D:
	const REACH_TIME := 0.25
	const MOTES := 3
	var furnace   # untyped
	var target    # untyped
	var glowing := false
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(furnace) or not is_instance_valid(target):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var from: Vector2 = furnace.global_position + Vector2(0, -10)
		var to: Vector2 = target.global_position + Vector2(0, -12)
		var length := from.distance_to(to)
		var dir := (to - from) / maxf(length, 1.0)
		var side := dir.orthogonal()
		var reach := clampf(_time / REACH_TIME, 0.0, 1.0)
		var end := length * reach - 14.0 * reach   # stops at the target's Coil bands
		var points := PackedVector2Array()
		for i in 17:
			var q := i / 16.0
			var wave := 0.0 if glowing else sin(q * 9.0 + _time * 4.0) * 3.5 * (1.0 - q * 0.6)
			points.append(from + dir * end * q + side * wave)
		draw_polyline(points, Coil.Bands.DARK, 5.0, true)
		draw_polyline(points, Coil.Bands.CABLE, 3.0, true)
		if glowing and reach >= 1.0:
			for k in MOTES:
				var q := 1.0 - fmod(_time * 0.8 + float(k) / MOTES, 1.0)   # target to Furnace
				draw_circle(from + dir * end * q, 3.0, Color(FurnacePassive.COLOR, 0.9 * (1.0 - q * 0.5)))
