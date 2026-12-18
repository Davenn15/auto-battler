class_name LineShotGambit
extends Gambit
## The Node's Gambit: fires a line of data packets from the Node through its target,
## Length Cells long, dealing Damage + Insight Scaling x Insight Insight damage (Gambit
## damage) to every enemy on the line.

@export var damage: float = 40.0
@export var insight_scaling: float = 0.6
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 1
@export var length_cells: int = 4


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var target := _target(caster)
	if target == null:
		return
	var spacing := caster.grid.cell_spacing()
	var from := caster.global_position
	var dir := (target.global_position - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	var to := from + dir * (length_cells + 0.5) * spacing
	var hit := Stats.scaled(damage, insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		var closest := Geometry2D.get_closest_point_to_segment(unit.global_position, from, to)
		if closest.distance_to(unit.global_position) > spacing * 0.45:
			continue
		var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
		BattleUnit.gambit_hit_next(caster, unit)   # can be Parried (Counterspell)
		var dealt := unit.take_damage(hit * caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE),
				level, damage_type, false, caster)
		BattleUnit.gambit_damage_dealt(caster, unit, dealt)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	if KeepsakeVfx.enabled():
		var packets := PacketLine.new()
		packets.start = from
		packets.end = to
		packets.z_index = 12
		caster.get_parent().add_child(packets)
		packets.global_position = Vector2.ZERO


func _target(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if is_instance_valid(target) and target.alive and target.team != caster.team and target.is_targetable() \
			and caster.grid.get_distance(caster.cell, target.cell) <= length_cells:
		return target
	return null


## Data packets racing along the line, reddish orange.
class PacketLine extends Node2D:
	const TIME := 0.45
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME + 0.2:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var length := start.distance_to(end)
		var dir := (end - start) / maxf(length, 1.0)
		var side := dir.orthogonal()
		var head := _age / TIME * (length + 70.0)
		for i in 6:
			var d := head - i * 13.0
			if d < 0.0 or d > length:
				continue
			var at := start + dir * d
			var color := RelayCopyPassive.LIGHT if i % 2 == 0 else RelayCopyPassive.COLOR
			draw_colored_polygon(PackedVector2Array([at + dir * 4.0 + side * 2.5, at + dir * 4.0 - side * 2.5,
					at - dir * 4.0 - side * 2.5, at - dir * 4.0 + side * 2.5]), color)
		var fade := clampf(1.0 - _age / (TIME + 0.2), 0.0, 1.0)
		draw_line(start, end, Color(RelayCopyPassive.COLOR, 0.25 * fade), 1.0, true)
