class_name RelayCopyPassive
extends Passive
## Relay's passive: as combat starts, Relay gains the passive(s) of the ally it starts
## nearest to: that ally's own base passive(s), not ones from its upgrades. Constructs and
## other Relays don't count. Ties go to the one on the lower board row, then the left.

## Relay's reddish orange, from its sprite, and a pale peach for the bright parts. All its
## effects (and its Nodes') use these.
const COLOR := Color("ff6a2a")
const LIGHT := Color("ffc29a")


func on_battle_start(unit: BattleUnit) -> void:
	if not unit.is_inside_tree():
		return
	var source := nearest_ally(unit)
	if source == null:
		return
	var names: PackedStringArray = []
	var own_origin := BattleUnit.origin
	for passive in source.data.passives:
		if passive == null or passive is RelayCopyPassive:
			continue
		# What the copy does shows on the meters as "Handshake (Recycling)".
		BattleUnit.origin = "%s (%s)" % [own_origin if own_origin != "" else passive_name, passive.passive_name]
		passive.on_battle_start(unit)
		names.append(passive.passive_name)
	BattleUnit.origin = own_origin
	if names.is_empty() or unit.previewing:
		return
	unit.add_status(CopyLinkStatus.new(source, ", ".join(names)))


## The ally Relay starts nearest to (not a Construct, not another Relay), or null.
static func nearest_ally(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := 999999
	for node in unit.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally == null or ally == unit or not ally.alive or ally.team != unit.team or ally.is_summon or ally.data == null:
			continue
		if ally.data.passives.any(func(p): return p is RelayCopyPassive):
			continue
		var distance := unit.grid.get_distance(unit.cell, ally.cell)
		if best == null or distance < best_distance or (distance == best_distance and _lower(ally.cell, best.cell, unit.team)):
			best = ally
			best_distance = distance
	return best


## True if `a` is lower on its own side of the board than `b` (then further left).
static func _lower(a: Vector2i, b: Vector2i, team: int) -> bool:
	if a.y != b.y:
		return a.y > b.y if team == 1 else a.y < b.y
	return a.x < b.x


## Shows the copy as combat starts: a dashed orange link to the ally, and its name.
class CopyLinkStatus extends Status:
	const TIME := 1.6
	var source   # untyped: may be freed
	var label: String
	var _left := TIME
	var _line: CopyLine

	func _init(p_source: BattleUnit, p_label: String) -> void:
		source = p_source
		label = p_label

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled():
			return
		unit.show_float_text("Copied: " + label, RelayCopyPassive.LIGHT)
		_line = CopyLine.new()
		_line.from_unit = unit
		_line.to_unit = source
		_line.z_index = 11
		unit.get_parent().add_child(_line)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_line):
			_line.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		_left -= delta
		if is_instance_valid(_line):
			_line.alpha = clampf(_left / TIME, 0.0, 1.0)
		if _left <= 0.0:
			unit.remove_status(self)


class CopyLine extends Node2D:
	var from_unit   # untyped: may be freed
	var to_unit
	var alpha := 1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(from_unit) or not is_instance_valid(to_unit):
			return
		var a := to_local(from_unit.global_position)
		var b := to_local(to_unit.global_position)
		var length := a.distance_to(b)
		if length < 1.0:
			return
		var dir := (b - a) / length
		var offset := fposmod(_time * 30.0, 7.0)
		var d := -offset
		while d < length:
			var s := maxf(d, 0.0)
			var e := minf(d + 4.0, length)
			if e > s:
				draw_line(a + dir * s, a + dir * e, Color(RelayCopyPassive.COLOR, alpha), 2.0, true)
			d += 7.0
