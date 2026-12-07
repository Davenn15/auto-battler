class_name WindingWiresEffect
extends Passive
## An Ascension effect (Obelisk, Winding Wires; the whole army): when a Coil the army put on
## an enemy runs out, Share of its length (as it landed) spreads to the nearest enemy that
## isn't Coiled, with a wire snapping across. That Coil spreads again when it runs out, and so
## on. Every Coil spreads at least once: a spread that would last under Min Duration seconds
## lasts Min Duration instead, and is the last (it spreads no further). Coils from Ascensions (The
## Great Coiling) count too. A Coil that ends early (its unit dies) doesn't spread.

## 0.3 = 30% of the Coil's length.
@export var share: float = 0.3
## A spread shorter than this is lengthened to it, and ends the chain.
@export var min_duration: float = 1.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(WindingWiresStatus.new(self))


## Marks a unit's army as having Winding Wires (see spread).
class WindingWiresStatus extends Status:
	var effect: WindingWiresEffect

	func _init(p_effect: WindingWiresEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false


## Called as `coil` runs out on `unit`: spreads it on if its army has Winding Wires.
static func spread(coil: Coil, unit: BattleUnit) -> void:
	if coil.team == 0 or not unit.is_inside_tree():
		return
	var wires: WindingWiresEffect = null
	for node in unit.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally == null or not ally.alive or ally.team != coil.team:
			continue
		for status in ally.statuses:
			if status is WindingWiresStatus and (wires == null or status.effect.share > wires.share):
				wires = status.effect
	if wires == null:
		return
	if not coil.spreads:
		return   # it was a last, lengthened spread
	var duration := coil.applied * wires.share
	var last := duration < wires.min_duration   # lengthened to the minimum, and spreads no further
	var next := _nearest_free(unit, coil.team)
	if next == null:
		return
	if KeepsakeVfx.enabled():
		var wire := WireSnap.new()
		wire.from_unit = unit
		wire.to_unit = next
		wire.z_index = 11
		unit.get_parent().add_child(wire)
	var spread := Coil.apply(next, maxf(duration, wires.min_duration), null, Coil.HINDER_SHARE, coil.team)
	if spread != null and last:
		spread.spreads = false


## The enemy of `team` nearest `from` (not `from`) that isn't Coiled, or null.
static func _nearest_free(from: BattleUnit, team: int) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := 0
	for node in from.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or enemy == from or not enemy.alive or not enemy.active or enemy.team == team \
				or not enemy.is_targetable() or Coil.on(enemy) != null:
			continue
		var distance := from.grid.get_distance(from.cell, enemy.cell)
		if best == null or distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## The spread's look: a thin cable whips from the freed unit to the next one (its head racing
## ahead with a slack, swinging curve behind), pulls taut, then fades.
class WireSnap extends Node2D:
	const LASH := 0.18   # seconds for the head to reach the target
	const LINGER := 0.3  # then taut, fading
	const SLACK := 26.0  # how far the cable bows out while it flies
	const POINTS := 18
	var from_unit   # untyped: may be freed
	var to_unit
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _time >= LASH + LINGER:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(from_unit) or not is_instance_valid(to_unit):
			return
		var a := to_local(from_unit.global_position + Vector2(0, -12))
		var b := to_local(to_unit.global_position + Vector2(0, -12))
		var length := a.distance_to(b)
		if length < 1.0:
			return
		var reach := clampf(_time / LASH, 0.0, 1.0)
		var taut := clampf((_time - LASH) / 0.08, 0.0, 1.0)   # the slack goes as it lands
		var fade := 1.0 - clampf((_time - LASH) / LINGER, 0.0, 1.0)
		var normal := (b - a).orthogonal() / length
		var line := PackedVector2Array()
		for i in POINTS + 1:
			var t := reach * i / POINTS
			var bow := sin(t * PI) * SLACK * (1.0 - taut) * sin(_time * 40.0 + t * 6.0) * (1.0 - t * 0.5)
			line.append(a.lerp(b, t) + normal * bow)
		draw_polyline(line, Color(Coil.Bands.DARK, 0.9 * fade), 4.0, true)
		draw_polyline(line, Color(Coil.COLOR, fade), 1.6, true)
		draw_circle(line[line.size() - 1], 3.0 * fade + 0.5, Color(Coil.COLOR, fade))
