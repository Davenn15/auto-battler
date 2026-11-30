class_name WrapGambit
extends Gambit
## Furnace's base Gambit: wraps its cables around its target for Duration seconds,
## Hindering it by Hinder Share for as long. Its attacks on the wrapped enemy are compacting
## bites, dealing Bite Share of that enemy's max health as extra Might damage
## (FurnacePassive.FurnaceBite).
##   A1: as it wraps, Furnace Saps Sap Wards of each Ward from the target.
##   A2: the wrapped target is Silenced for as long (Silence Wrapped on).

@export var duration: float = 5.0
@export_range(0.0, 1.0, 0.05) var hinder_share: float = 0.4
@export_range(0.0, 1.0, 0.01) var bite_share: float = 0.08
@export var sap_wards: float = 0.0
@export var silence_wrapped: bool = false


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var target := _target(caster)
	if target == null:
		return
	var time := duration * target.debuff_multiplier()
	for status in target.statuses.duplicate():
		if status is Wrapped and status.furnace_id == caster.get_instance_id():
			target.remove_status(status)   # a fresh wrap replaces the old one
	target.add_status(Wrapped.new(caster, time, bite_share))
	HinderStatus.hinder(target, hinder_share, duration)
	if sap_wards > 0.0:
		for ward in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			Sap.stat(caster, target, ward, sap_wards)
	if silence_wrapped:
		Silence.apply(target, duration, caster)
	for status in caster.statuses.duplicate():
		status.on_control_applied(caster, target)
	caster.show_float_text("Cable Wrap", FurnacePassive.LIGHT)


func _target(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if is_instance_valid(target) and target.alive and target.team != caster.team and target.is_targetable() \
			and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range + 1:
		return target
	return null


## On the wrapped enemy: who wrapped it and how hard its bites are, with the cables drawn
## from Furnace to it.
class Wrapped extends Status:
	var furnace   # untyped: may be freed
	var furnace_id: int
	var time_left: float
	var bite_share: float
	var _cables: Cables

	func _init(p_furnace: BattleUnit, p_time: float, p_bite: float) -> void:
		furnace = p_furnace
		furnace_id = p_furnace.get_instance_id()
		time_left = p_time
		bite_share = p_bite

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled():
			return
		_cables = Cables.new()
		_cables.furnace = furnace
		_cables.target = unit
		_cables.z_index = 11
		unit.get_parent().add_child(_cables)
		_cables.global_position = Vector2.ZERO

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_cables):
			_cables.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0 or not is_instance_valid(furnace) or not furnace.alive:
			unit.remove_status(self)


## Wavy steel cables from Furnace to its target, coiled around the target.
class Cables extends Node2D:
	var furnace   # untyped
	var target    # untyped
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(furnace) or not is_instance_valid(target):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var from: Vector2 = furnace.global_position
		var to: Vector2 = target.global_position
		var length := from.distance_to(to)
		var dir := (to - from) / maxf(length, 1.0)
		var side := dir.orthogonal()
		for k in 2:
			var points := PackedVector2Array()
			var offset := side * (4.0 if k == 0 else -4.0)
			for i in 13:
				var q := i / 12.0
				points.append(from + offset * (1.0 - q) + dir * (length - 10.0) * q + side * sin(q * 9.0 + _time * 4.0 + k) * 3.0)
			draw_polyline(points, FurnacePassive.CABLE, 2.0, true)
		for i in 3:
			var center := to + Vector2(0, -10 + i * 8)
			var ring := PackedVector2Array()
			for j in 17:
				var a := TAU * j / 16.0
				ring.append(center + Vector2(cos(a) * 12.0, sin(a) * 3.0))
			draw_polyline(ring, FurnacePassive.CABLE, 2.0, true)
