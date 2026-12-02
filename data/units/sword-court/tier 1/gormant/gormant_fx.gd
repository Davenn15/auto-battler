class_name GormantFx
extends RefCounted
## Gormant's look: ruddy brown.

const COLOR := Color(0.55, 0.29, 0.17)    # ruddy brown
const LIGHT := Color(0.84, 0.6, 0.42)     # the pale flow along his tendrils
const DEEP := Color(0.36, 0.18, 0.1)


## Bloodfeed: a thin brown tendril briefly linking a Bleeding enemy to him, with pale
## dashes flowing along it toward him.
static func siphon(from: BattleUnit, to: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(from) or not is_instance_valid(to) or not to.is_inside_tree():
		return
	var line := Siphon.new()
	line.from_unit = from
	line.to_unit = to
	line.start = from.global_position
	line.end = to.global_position
	line.phase = randf() * TAU
	line.z_index = 11
	to.get_parent().add_child(line)


## Gorge: a brown pool under his feet while it lasts. Call pool_off when it ends.
static func pool_on(unit: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(unit) or not unit.is_inside_tree():
		return
	var key := KeepsakeVfx._ground_key(unit, "GormantPool")
	var layer := KeepsakeVfx._ground(unit)
	if layer.has_node(key):
		return
	var pool := Pool.new()
	pool.name = key
	pool.unit = unit
	layer.add_child(pool)
	pool.global_position = unit.global_position


static func pool_off(unit: BattleUnit) -> void:
	if not is_instance_valid(unit) or not unit.is_inside_tree() or unit.grid == null:
		return
	var pool := KeepsakeVfx._ground(unit).get_node_or_null(KeepsakeVfx._ground_key(unit, "GormantPool")) as Pool
	if pool != null:
		pool.fade_out()


## Horrors Beneath: wavy tendrils lashing out across the cone and drawing back.
## `aim` is the direction on screen, `reach` the length in pixels.
static func tendrils(caster: BattleUnit, aim: Vector2, reach: float, half_angle: float) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(caster) or not caster.is_inside_tree():
		return
	var lash := Tendrils.new()
	lash.aim = (caster.get_parent().get_global_transform().basis_xform_inv(aim)).angle()   # in the units' own space
	lash.reach = reach
	lash.half_angle = half_angle
	lash.z_index = 9
	var layer := caster.get_parent()
	layer.add_child(lash)
	lash.global_position = caster.global_position


class Siphon extends Node2D:
	const TIME := 0.5
	const WAVE := 4.0          # pixels the tendril sways
	const STEPS := 18
	var from_unit   # untyped: may be freed; the ends follow the units while they live
	var to_unit
	var start: Vector2
	var end: Vector2
	var phase := 0.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(from_unit):
			start = from_unit.global_position
		if is_instance_valid(to_unit):
			end = to_unit.global_position
		if _time >= TIME:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := _time / TIME
		var fade := sin(clampf(t, 0.0, 1.0) * PI)
		var a := to_local(start)
		var b := to_local(end)
		var side := (b - a).orthogonal().normalized()
		var points := PackedVector2Array()
		for i in STEPS + 1:
			var s := float(i) / STEPS
			var sway := sin(s * PI) * sin(s * TAU * 1.5 + phase + _time * 9.0) * WAVE
			points.append(a.lerp(b, s) + side * sway)
		draw_polyline(points, Color(GormantFx.COLOR, 0.85 * fade), 2.5, true)
		# Pale dashes flowing toward him.
		for i in STEPS:
			var s := float(i) / STEPS
			if fmod(s * 6.0 - _time * 5.0 + 10.0, 1.0) < 0.4:
				draw_line(points[i], points[i + 1], Color(GormantFx.LIGHT, 0.8 * fade), 1.0, true)


class Pool extends Node2D:
	const FADE := 0.25
	const SQUASH := 0.3
	var unit   # untyped: may be freed
	var _alpha := 0.0
	var _going := false

	func fade_out() -> void:
		_going = true

	func _process(delta: float) -> void:
		if not is_instance_valid(unit) or not unit.alive:
			_going = true
		else:
			global_position = unit.to_global(Vector2(0.0, unit.sprite_foot().y))
		_alpha = move_toward(_alpha, 0.0 if _going else 1.0, delta / FADE)
		if _going and _alpha <= 0.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var width := 26.0
		if is_instance_valid(unit):
			width = maxf(unit.sprite_foot().x * 0.6, 18.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, SQUASH))
		draw_circle(Vector2.ZERO, width, Color(GormantFx.COLOR, 0.5 * _alpha))
		draw_arc(Vector2.ZERO, width, 0.0, TAU, 40, Color(GormantFx.LIGHT, 0.55 * _alpha), 1.5, true)


class Tendrils extends Node2D:
	const OUT := 0.16     # seconds to lash out
	const HOLD := 0.12
	const BACK := 0.22    # seconds to draw back
	const COUNT := 5
	const STEPS := 16
	var aim := 0.0
	var reach := 80.0
	var half_angle := 0.8
	var _time := 0.0
	var _phases: Array[float] = []

	func _ready() -> void:
		for i in COUNT:
			_phases.append(randf() * TAU)

	func _process(delta: float) -> void:
		_time += delta
		if _time >= OUT + HOLD + BACK:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var length: float
		if _time < OUT:
			length = ease(_time / OUT, 0.4)
		elif _time < OUT + HOLD:
			length = 1.0
		else:
			length = 1.0 - ease((_time - OUT - HOLD) / BACK, 2.0)
		var fan := Vector2(reach, 0.0).rotated(aim)
		# A faint wedge shows the area.
		var wedge := PackedVector2Array([Vector2.ZERO])
		for i in 13:
			wedge.append(fan.rotated(-half_angle + half_angle * 2.0 * i / 12.0))
		draw_colored_polygon(wedge, Color(GormantFx.COLOR, 0.15 * length))
		for n in COUNT:
			var angle := aim - half_angle * 0.85 + half_angle * 1.7 * float(n) / (COUNT - 1)
			var dir := Vector2.RIGHT.rotated(angle)
			var side := dir.orthogonal()
			var points := PackedVector2Array()
			for i in STEPS + 1:
				var s := float(i) / STEPS * length
				var sway := sin(s * 9.0 + _phases[n] + _time * 14.0) * 5.0 * s
				points.append(dir * reach * s + side * sway)
			draw_polyline(points, Color(GormantFx.COLOR, 0.95), 3.0, true)
			draw_polyline(points, Color(GormantFx.LIGHT, 0.5), 1.0, true)
