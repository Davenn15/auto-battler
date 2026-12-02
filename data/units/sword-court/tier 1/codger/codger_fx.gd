class_name CodgerFx
extends RefCounted
## Codger's look, shared by his Gambits and Hero Ascensions: a radioactive greenish yellow,
## and his crookblade on its chain.

const COLOR := Color(0.78, 0.95, 0.15)
const LIGHT := Color(0.92, 1.0, 0.55)


## The crookblade flying from `caster` to `target_pos` over `time`, on a slight arc that
## leaves a fading green trail. Returns the hook (it keeps its chain drawn back to Codger)
## so the Gambit can reel it in; null when headless.
static func throw_hook(caster: BattleUnit, target_pos: Vector2, time: float) -> Hook:
	if not KeepsakeVfx.enabled() or not caster.is_inside_tree():
		return null
	var hook := Hook.new()
	hook.caster = caster
	hook.z_index = 14
	caster.get_parent().add_child(hook)
	var start := caster.global_position
	hook.global_position = start
	hook.rotation = (target_pos - start).angle()
	var bend := (target_pos - start).orthogonal().normalized() * minf(start.distance_to(target_pos) * 0.18, 40.0)
	var control := (start + target_pos) / 2.0 + bend
	var trail := Line2D.new()
	trail.width = 6.0
	trail.default_color = Color(COLOR, 0.5)
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.z_index = 13
	caster.get_parent().add_child(trail)
	var fly := func(k: float):
		var p := start.lerp(control, k).lerp(control.lerp(target_pos, k), k)
		if is_instance_valid(hook):
			hook.global_position = p
		if is_instance_valid(trail):
			trail.add_point(p)
	var tween := trail.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(fly, 0.0, 1.0, time)
	tween.tween_property(trail, "modulate:a", 0.0, 0.25)
	tween.tween_callback(trail.queue_free)
	return hook


## The yank's rip: a pale ring bursting out from the hooked enemy.
static func rip(at_unit: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(at_unit) or not at_unit.is_inside_tree():
		return
	var ring := Ring.new()
	ring.z_index = 14
	at_unit.get_parent().add_child(ring)
	ring.global_position = at_unit.global_position
	var tween := ring.create_tween()
	tween.tween_property(ring, "progress", 1.0, 0.25)
	tween.tween_callback(ring.queue_free)


## A2: a ring round the enemy that drains away over `time`, the crookblade's time embedded.
## Returns it so the Gambit can take it off early; null when headless.
static func embed_ring(target: BattleUnit, time: float) -> Node2D:
	if not KeepsakeVfx.enabled() or not is_instance_valid(target):
		return null
	var ring := DrainRing.new()
	ring.z_index = 14
	target.add_child(ring)
	var tween := ring.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(ring, "left", 0.0, time)
	tween.tween_callback(ring.queue_free)
	return ring


## Crook Thrash: the crook swung down onto `target` with a burst of impact stars (`big` for
## the last whack, which also sends out a shockwave ring).
static func bonk(target: BattleUnit, big: bool) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var parent := target.get_parent()
	var at := target.global_position
	var swing := Crook.new()
	swing.z_index = 14
	swing.scale = Vector2.ONE * (1.4 if big else 1.0)
	parent.add_child(swing)
	swing.global_position = at + Vector2(-6, -30)
	swing.rotation = PI * 0.5
	var tween := swing.create_tween()
	tween.tween_property(swing, "global_position", at + Vector2(-6, -10), 0.08)
	tween.tween_property(swing, "modulate:a", 0.0, 0.15)
	tween.tween_callback(swing.queue_free)
	var burst := Stars.new()
	burst.z_index = 15
	burst.big = big
	parent.add_child(burst)
	burst.global_position = at + Vector2(0, 4)
	var stars_tween := burst.create_tween()
	stars_tween.tween_interval(0.06)
	stars_tween.tween_property(burst, "progress", 1.0, 0.3)
	stars_tween.tween_callback(burst.queue_free)
	if big:
		rip(target)


## Exploit: a quick green lunge line from Codger to the enemy he attacks.
static func lunge(caster: BattleUnit, target: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(caster) or not is_instance_valid(target) or not caster.is_inside_tree():
		return
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = COLOR
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_index = 13
	caster.get_parent().add_child(line)
	var from := caster.global_position
	var to := target.global_position
	var cut := (to - from).normalized() * 12.0
	line.add_point(from + cut)
	line.add_point(from + cut)
	var grow := func(k: float):
		if is_instance_valid(line):
			line.set_point_position(1, (from + cut).lerp(to - cut, k))
	var tween := line.create_tween()
	tween.tween_method(grow, 0.0, 1.0, 0.12)
	tween.tween_property(line, "modulate:a", 0.0, 0.25)
	tween.tween_callback(line.queue_free)


## Reels the hook in over `time`, riding on `follow` (the hooked enemy, while it's valid),
## then removes it.
static func reel_in(hook, follow, time: float) -> void:   # untyped: the hook may be freed
	if hook == null or not is_instance_valid(hook):
		return
	hook.follow = follow
	var tween: Tween = hook.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(time)
	tween.tween_callback(hook.queue_free)


## An expanding pale ring (the yank's rip, the last whack's shockwave).
class Ring extends Node2D:
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()

	func _draw() -> void:
		draw_arc(Vector2.ZERO, 12.0 + 18.0 * progress, 0.0, TAU, 32, Color(CodgerFx.LIGHT, 1.0 - progress), 3.0, true)


## A2's draining ring: the share of the embed time left, as an arc round the enemy.
class DrainRing extends Node2D:
	var left := 1.0:
		set(v):
			left = v
			queue_redraw()

	func _draw() -> void:
		if left > 0.0:
			draw_arc(Vector2.ZERO, 18.0, -PI / 2.0, -PI / 2.0 + TAU * left, 40, CodgerFx.COLOR, 3.0, true)


## The crook: a staff with a hooked end, swung down in Crook Thrash.
class Crook extends Node2D:
	func _draw() -> void:
		var dark := Color(0.1, 0.12, 0.05)
		for pass_i in 2:
			var width := 5.0 if pass_i == 0 else 3.0
			var ink := dark if pass_i == 0 else CodgerFx.COLOR
			draw_line(Vector2(-12, 0), Vector2(6, 0), ink, width, true)
			draw_arc(Vector2(6, -5), 5.0, PI / 2.0, -PI / 2.0, 12, ink, width, true)


## Impact stars bursting out from a whack, fading as they spread.
class Stars extends Node2D:
	var big := false
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()

	func _draw() -> void:
		var count := 5 if big else 3
		var ink := Color(1.0, 0.94, 0.55, 1.0 - progress)
		for i in count:
			var a := -PI / 2.0 + (float(i) - (count - 1) / 2.0) * 0.7
			var c := Vector2.from_angle(a) * (6.0 + 16.0 * progress) * (1.3 if big else 1.0)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 5.0 if k % 2 == 0 else 2.0
				pts.append(c + Vector2.from_angle(k * PI / 5.0 - PI / 2.0) * r)
			draw_colored_polygon(pts, ink)


## The crookblade: a curved blade at the end of a chain running back to Codger.
class Hook extends Node2D:
	var caster   # untyped: may be freed
	var follow = null   # while reeling in, the enemy it drags (untyped: may be freed)

	func _process(_delta: float) -> void:
		if not is_instance_valid(caster):
			queue_free()
			return
		if follow != null and is_instance_valid(follow):
			global_position = follow.global_position
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(caster):
			return
		var back := to_local(caster.global_position)
		draw_line(Vector2.ZERO, back, Color(0.3, 0.32, 0.26), 3.0, true)   # the chain
		draw_dashed_line(Vector2.ZERO, back, CodgerFx.COLOR, 1.5, 4.0)
		# The blade: a hooked crescent.
		var blade := PackedVector2Array([Vector2(-2, -3), Vector2(7, -9), Vector2(12, -4),
				Vector2(9, 1), Vector2(3, -2), Vector2(2, 3)])
		draw_colored_polygon(blade, CodgerFx.COLOR)
		var outline := blade.duplicate()
		outline.append(blade[0])
		draw_polyline(outline, Color(0.1, 0.12, 0.05), 1.0, true)
