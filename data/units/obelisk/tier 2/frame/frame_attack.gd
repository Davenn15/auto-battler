class_name FrameAttack
extends AttackAnimation
## Frame's attack: a stomp wave. It bobs up and stomps down as it fires, a ring spreads on the
## ground round its feet, and a teal shockwave runs along the ground to the target (riding
## its real shot, so it lands when the damage does), kicking up dust. On the hit a ring
## bursts round the target's feet and a few pebbles jump.

const BOB := 6.0
const RING_TIME := 0.25
const HIT_TIME := 0.4


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	if not is_instance_valid(target) or unit.grid == null:
		return
	projectile.visible = false   # the wave is the shot now
	var wave := StompWave.new()
	wave.shot = projectile
	wave.start = projectile.global_position
	wave.length = maxf(projectile.global_position.distance_to(target.global_position), 1.0)
	wave.from_foot = unit.global_position + Vector2(0, unit.sprite_foot().y)
	wave.foot_drop = target.sprite_foot().y
	KeepsakeVfx._ground(unit).add_child(wave)   # on the ground: under the units
	_stomp(unit, interval)


## A quick bob up and a stomp down.
func _stomp(unit: BattleUnit, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := minf(1.0, interval * 0.45 / 0.2)
	var tween := KeepsakeVfx.attack_tween(unit)
	unit.melee_motion.position = Vector2(0, -BOB)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.06 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The ring at its feet, the wave running along the ground, then the burst at the target.
class StompWave extends Node2D:
	const ARCS := 2
	const DUST := 4
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var length := 100.0
	var from_foot := Vector2.ZERO   # the ground under Frame, in global space
	var foot_drop := 0.0            # how far below the target's centre its feet are
	var _trail: Array = []   # the wave's ground positions (global), newest last
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				var at: Vector2 = shot.global_position
				var f := clampf(start.distance_to(at) / length, 0.0, 1.0)
				# From under Frame's feet to under the target's: the shot's line, dropped to the ground.
				var drop := lerpf(from_foot.y - start.y, foot_drop, f)
				_trail.append(at + Vector2(0, drop))
				if _trail.size() > 12:
					_trail.pop_front()
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + FrameAttack.HIT_TIME:
			queue_free()
			return
		queue_redraw()

	## An ellipse arc on the ground (squashed to half height), in global space.
	func _ground_arc(center: Vector2, radius: float, from_angle: float, to_angle: float, color: Color, width: float) -> void:
		var points := PackedVector2Array()
		for i in 13:
			var a := lerpf(from_angle, to_angle, i / 12.0)
			points.append(to_local(center + Vector2(cos(a) * radius, sin(a) * radius * 0.5)))
		draw_polyline(points, color, width, true)

	func _draw() -> void:
		# The ring round Frame's feet as it stomps.
		if _time < FrameAttack.RING_TIME:
			var r := _time / FrameAttack.RING_TIME
			_ground_arc(from_foot, 12.0 + 18.0 * r, 0.0, TAU, Color(FrameFx.LIGHT, 1.0 - r), 2.0)
		if _trail.is_empty():
			return
		var head: Vector2 = _trail[-1]
		if _landed_at < 0.0:
			var tail: Vector2 = _trail[0]
			var dir := (head - tail).normalized() if head != tail else Vector2.RIGHT
			var facing := atan2(dir.y * 2.0, dir.x)   # in the squashed ground circle
			for i in ARCS:
				var at := head - dir * i * 6.0
				var color := FrameFx.LIGHT if i == 0 else FrameFx.COLOR
				_ground_arc(at, 8.0 - i * 1.5, facing - 1.3, facing + 1.3, Color(color, 1.0 - i * 0.3), 3.0 - i)
			# Dust kicked up behind it.
			for i in DUST:
				var back := _trail.size() - 1 - (i + 1) * 2
				if back < 0:
					break
				var puff: Vector2 = _trail[back]
				draw_circle(to_local(puff + Vector2(0, -2.0 - i)), 1.5 + i * 0.8, Color(0.6, 0.64, 0.68, 0.45 - i * 0.09))
			return
		# The burst round the target's feet, and pebbles jumping.
		var p := (_time - _landed_at) / FrameAttack.HIT_TIME
		var ease_out := 1.0 - pow(1.0 - p, 2.0)
		_ground_arc(head, 8.0 + 20.0 * ease_out, 0.0, TAU, Color(FrameFx.LIGHT, 1.0 - p), 3.0)
		for i in 5:
			var x := (i - 2) * 6.0
			var hop := 16.0 * sin(PI * p) * (1.0 + (i % 2) * 0.5)
			draw_circle(to_local(head + Vector2(x, -4.0 - hop)), 2.0, Color(FrameFx.COLOR, 1.0 - p))
