class_name VfxMarkers
extends RefCounted
## Small code-drawn markers picked by the user from mockups (2026-12-18):
##   Tether      Lovebugs: a faint dotted pink curve between the pair, a small heart midway.
##   WatchingEye Exposed: an eye above the health bar.
##   DashedOutline  Detractive B: a dashed magenta outline traced around a unit's sprite.


## A dotted tether between `a` and `b`, drawn on `parent` (the board). Frees itself once
## either is gone or dead.
static func tether(parent: Node, a: BattleUnit, b: BattleUnit, color: Color) -> Tether:
	var line := Tether.new()
	line.a = a
	line.b = b
	line.color = color
	parent.add_child(line)
	return line


## Puts a watching eye over `unit`; free the returned node to take it off.
static func watching_eye(unit: BattleUnit, color: Color) -> Node2D:
	var eye := WatchingEye.new()
	eye.color = color
	eye.position = Vector2(0, -50)
	eye.z_index = 15
	unit.add_child(eye)
	return eye


## Fades `unit`'s sprite and traces a dashed outline around it.
static func dashed_outline(unit: BattleUnit, color: Color) -> void:
	if unit.sprite == null or unit.sprite.texture == null:
		return
	unit.sprite.self_modulate.a = 0.55
	var outline := DashedOutline.new()
	outline.color = color
	unit.sprite.add_child(outline)


class Tether extends Node2D:
	const DOT := 4.0
	const GAP := 4.0
	var a   # untyped: may be freed
	var b
	var color: Color

	func _ready() -> void:
		z_index = 5

	func _process(_delta: float) -> void:
		if not is_instance_valid(a) or not is_instance_valid(b) or not a.alive or not b.alive:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var from := to_local(a.global_position + Vector2(0, -10))
		var to := to_local(b.global_position + Vector2(0, -10))
		var mid := (from + to) * 0.5 + Vector2(0, -minf(from.distance_to(to) * 0.25, 30.0))
		var points := PackedVector2Array()
		for i in 33:
			var t := i / 32.0
			points.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
		var dash := true
		var left := DOT
		for i in points.size() - 1:
			var p := points[i]
			var q := points[i + 1]
			while p.distance_to(q) > 0.01:
				var step := minf(left, p.distance_to(q))
				var r := p.move_toward(q, step)
				if dash:
					draw_line(p, r, Color(color, 0.55), 2.0)
				left -= step
				p = r
				if left <= 0.0:
					dash = not dash
					left = DOT if dash else GAP
		var heart_at := points[16] + Vector2(-5, 5)
		draw_string(ThemeDB.fallback_font, heart_at, "♥", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(color, 0.85))


class WatchingEye extends Node2D:
	var color: Color

	func _draw() -> void:
		var lid := PackedVector2Array()
		for i in 17:
			var t := i / 16.0 * TAU
			lid.append(Vector2(cos(t) * 8.0, sin(t) * 4.5))
		draw_colored_polygon(lid, Color(0, 0, 0, 0.55))
		lid.append(lid[0])
		draw_polyline(lid, color, 1.5, true)
		draw_circle(Vector2.ZERO, 2.6, color)


class DashedOutline extends Node2D:
	var color: Color
	var _loops: Array = []

	func _ready() -> void:
		var sprite := get_parent() as Sprite2D
		var bitmap := SpriteEdge.mask(sprite.texture)
		if bitmap == null:
			return
		var size := bitmap.get_size()
		var shift := -Vector2(size) * 0.5 if sprite.centered else Vector2.ZERO
		shift += sprite.offset
		for polygon in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, size), 1.5):
			var loop := PackedVector2Array()
			for p in polygon:
				loop.append(p + shift)
			if loop.size() > 2:
				loop.append(loop[0])
				_loops.append(loop)
		queue_redraw()

	func _draw() -> void:
		var width := 1.5 / maxf(absf(get_parent().scale.x), 0.01)
		var dash := 3.0 / maxf(absf(get_parent().scale.x), 0.01)
		for loop in _loops:
			var on := true
			var left := dash
			for i in loop.size() - 1:
				var p: Vector2 = loop[i]
				var q: Vector2 = loop[i + 1]
				while p.distance_to(q) > 0.001:
					var step := minf(left, p.distance_to(q))
					var r := p.move_toward(q, step)
					if on:
						draw_line(p, r, color, width)
					left -= step
					p = r
					if left <= 0.0:
						on = not on
						left = dash
