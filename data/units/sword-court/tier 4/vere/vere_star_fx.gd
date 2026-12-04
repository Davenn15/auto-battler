class_name VereStarFx
extends RefCounted
## Vere's falling stars (Starfall, Astral Barrier): a small pale four-point star hanging over
## an enemy's head, which later falls onto it as a white streak; Starfall's constellation
## lines joining the hanging stars, and the glow round Vere while she channels.

const COLOR := Color(0.7, 0.85, 1.0)   # Starburn's starlight
const HANG_HEIGHT := 30.0   # above the unit's centre, at the least
## Gap between the star's centre and the top of the unit's bar plate (or its Keepsake icons).
const PLATE_CLEARANCE := 9.0
const FALL_TIME := 0.12


## How far above `target`'s centre its stars hang: clear of its bar plate and the Keepsake
## icons on it, which draw over effects, so the stars stay visible.
static func hang_height(target: BattleUnit) -> float:
	var height := HANG_HEIGHT
	var bar = target.health_bar
	if bar != null and is_instance_valid(bar):
		var top: float = -bar.position.y + BattleUnit.PLATE_PAD
		var icons = target._keepsake_icons
		if icons != null and is_instance_valid(icons) and icons.get_child_count() > 0:
			top += target._keepsake_icon_size() + 1.0
		height = maxf(height, top + PLATE_CLEARANCE)
	return height


## A star hanging over `target` (it follows the unit). Null when headless.
static func hang(target: BattleUnit) -> Node2D:
	if not KeepsakeVfx.enabled() or not is_instance_valid(target) or not target.is_inside_tree():
		return null
	# Stars already over this enemy: fan the new one out beside and above them.
	var stacked := 0
	for node in target.get_parent().get_children():
		if node is HangingStar and node.target == target and not node.falling:
			stacked += 1
	var star := HangingStar.new()
	star.target = target
	var side := 1.0 if stacked % 2 == 1 else -1.0
	star.offset = Vector2(side * 9.0 * ceili(stacked / 2.0), -6.0 * ceili(stacked / 2.0))
	star.z_index = 16
	target.get_parent().add_child(star)
	star.global_position = target.global_position + Vector2(0, -hang_height(target)) + star.offset
	return star


## Drops `star` onto `target` as a streak, then removes it (and flashes on landing).
static func fall(star: Node2D, target: BattleUnit) -> void:
	if not is_instance_valid(star):
		return
	(star as HangingStar).falling = true
	var from := star.global_position
	var to := target.global_position if is_instance_valid(target) else from + Vector2(0, HANG_HEIGHT)
	(star as HangingStar).streak_from = from + Vector2(0, -12)
	var tween := star.create_tween()
	tween.tween_property(star, "global_position", to, FALL_TIME)
	tween.tween_callback(func():
		if is_instance_valid(target) and target.alive:
			KeepsakeVfx.burst(target, COLOR)
		star.queue_free())


## Removes a star that won't fall (its enemy and every other one are gone).
static func fizzle(star: Node2D) -> void:
	if not is_instance_valid(star):
		return
	var tween := star.create_tween()
	tween.tween_property(star, "modulate:a", 0.0, 0.2)
	tween.tween_callback(star.queue_free)


## Lines joining `stars` in order (Starfall's constellation), following them as they move.
static func constellation(parent: Node, stars: Array) -> Node2D:
	if not KeepsakeVfx.enabled() or parent == null:
		return null
	var lines := Constellation.new()
	lines.stars = stars
	lines.z_index = 15
	parent.add_child(lines)
	return lines


## A soft starlight glow round `unit` (while Vere channels). Remove it with queue_free.
static func glow(unit: BattleUnit) -> Node2D:
	if not KeepsakeVfx.enabled() or not is_instance_valid(unit):
		return null
	var node := Glow.new()
	node.z_index = -1
	unit.add_child(node)
	return node


class HangingStar extends Node2D:
	var target   # untyped: may be freed
	var falling := false
	var offset := Vector2.ZERO   # fanned out from other stars over the same enemy
	var streak_from := Vector2.ZERO
	var _spin := 0.0

	func _process(delta: float) -> void:
		_spin += delta * 2.0
		if not falling and is_instance_valid(target) and target.alive:
			global_position = target.global_position + Vector2(0, -VereStarFx.hang_height(target)) + offset
		queue_redraw()

	func _draw() -> void:
		if falling:   # the streak behind it
			draw_line(to_local(streak_from), Vector2.ZERO, Color(1, 1, 1, 0.85), 3.0, true)
		var points := PackedVector2Array()
		for i in 8:
			var reach := 6.0 if i % 2 == 0 else 1.8
			points.append(Vector2.from_angle(_spin * 0.3 + TAU * i / 8.0) * reach)
		draw_colored_polygon(points, Color(VereStarFx.COLOR, 0.55))
		points.append(points[0])
		draw_polyline(points, Color.WHITE, 1.5, true)


class Constellation extends Node2D:
	var stars: Array = []

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var last = null
		for star in stars:
			if not is_instance_valid(star) or star.falling:
				continue
			var at := to_local(star.global_position)
			if last != null:
				draw_line(last, at, Color(VereStarFx.COLOR, 0.5), 1.0, true)
			last = at


class Glow extends Node2D:
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 22.0 + 3.0 * sin(_time * 5.0), Color(VereStarFx.COLOR, 0.25))
