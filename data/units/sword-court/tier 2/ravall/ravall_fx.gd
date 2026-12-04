class_name RavallFx
extends RefCounted
## Ravall's look, in his pale coral red:
##   - CircleSweep: Circle Slash's crescent trail sweeping once around him
##   - slash / hop / chop: Feral Slash's first cut, his hop, and the straight-down chop
##   - Tether: a faint dotted line between him and his Companion

const COLOR := Color(0.96, 0.62, 0.55)
const LIGHT := Color(1.0, 0.85, 0.81)


## Circle Slash: one coral crescent sweeping round him.
static func sweep(caster: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not caster.is_inside_tree():
		return
	var node := CircleSweep.new()
	node.radius = caster.grid.cell_spacing() * 0.85
	node.z_index = 12
	caster.add_child(node)
	node.position = Vector2(0, -12)


## Feral Slash's first cut: a short coral arc across `enemy`.
static func slash(enemy: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not enemy.is_inside_tree():
		return
	var node := SlashArc.new()
	node.z_index = 12
	enemy.add_child(node)
	node.position = Vector2(-4, -18)


## Feral Slash's hop: his sprite arcs up and toward `enemy`, then back down, over `time`.
## Picture only: he doesn't move.
static func hop(caster: BattleUnit, enemy: BattleUnit, time: float) -> void:
	if not KeepsakeVfx.enabled() or caster.melee_motion == null:
		return
	var toward := (enemy.global_position - caster.global_position) * 0.35
	var motion := caster.melee_motion
	var tween := motion.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(motion, "position", Vector2(toward.x, toward.y - 36.0), time * 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(motion, "position", Vector2.ZERO, time * 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Feral Slash's chop: a coral streak straight down through `enemy`, and a drop of blood.
static func chop(enemy: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not enemy.is_inside_tree():
		return
	var node := ChopStreak.new()
	node.z_index = 12
	enemy.add_child(node)


## The Tether between Ravall and his Companion, while both live.
static func tether(ravall: BattleUnit, companion: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not ravall.is_inside_tree():
		return
	var node := Tether.new()
	node.a = ravall
	node.b = companion
	# On the ground: just before the units, so over the board but under them.
	var parent := ravall.get_parent()
	parent.add_child(node)
	var first := parent.get_child_count() - 1
	for child in parent.get_children():
		if child is BattleUnit:
			first = mini(first, child.get_index())
	parent.move_child(node, first)


class CircleSweep extends Node2D:
	const TIME := 0.32
	const TAIL := 1.6   # radians of trail behind the leading edge
	var radius := 40.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME + 0.15:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var lead := minf(_age / TIME, 1.0) * TAU * 1.1
		var fade := 1.0 - clampf((_age - TIME) / 0.15, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))   # flattened: a circle on the ground
		draw_arc(Vector2.ZERO, radius, lead - TAIL, lead, 24, Color(RavallFx.COLOR, 0.85 * fade), 6.0, true)
		draw_arc(Vector2.ZERO, radius, lead - TAIL * 0.4, lead, 12, Color(RavallFx.LIGHT, fade), 2.0, true)


class SlashArc extends Node2D:
	const TIME := 0.22
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME + 0.12:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var grow := minf(_age / TIME, 1.0)
		var fade := 1.0 - clampf((_age - TIME) / 0.12, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 16.0, -1.2, -1.2 + 2.2 * grow, 14, Color(RavallFx.COLOR, 0.9 * fade), 4.0, true)


class ChopStreak extends Node2D:
	const TIME := 0.45
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _age / TIME
		draw_line(Vector2(0, -58), Vector2(0, -2), Color(RavallFx.COLOR, fade), 5.0, true)
		draw_line(Vector2(0, -54), Vector2(0, -6), Color(RavallFx.LIGHT, fade), 1.5, true)
		draw_circle(Vector2(11, -6 + _age * 30.0), 2.6, Color(Bleed.COLOR, fade))   # a drop of blood


class Tether extends Node2D:
	const DASH := 3.0
	const GAP := 5.0
	var a   # untyped: may be freed
	var b
	var _time := 0.0
	var _fighting := false   # seen them in combat; once it ends, the Tether goes

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(a) or not is_instance_valid(b) or not a.alive or not b.alive:
			queue_free()
			return
		if a.active and b.active:
			_fighting = true
		elif _fighting:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var from: Vector2 = to_local(a.global_position + Vector2(0, -6))
		var to: Vector2 = to_local(b.global_position + Vector2(0, -6))
		var length := from.distance_to(to)
		if length < 1.0:
			return
		var dir := (to - from) / length
		var alpha := 0.35 + 0.1 * sin(_time * 3.0)
		var pos := fmod(_time * 12.0, DASH + GAP)   # the dashes creep toward the Companion
		while pos < length:
			var end := minf(pos + DASH, length)
			draw_line(from + dir * pos, from + dir * end, Color(RavallFx.COLOR, alpha), 2.0, true)
			pos += DASH + GAP
