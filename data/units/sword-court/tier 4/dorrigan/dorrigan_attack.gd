class_name DorriganAttack
extends AttackAnimation
## Dorrigan's attack: a soul wisp. A turquoise wisp curls out on a wavy path (riding her real
## shot, so it lands when the damage does), its tail fading behind it, and pops into sparkles
## on the hit. (Her soul blades and pureblade keep their own looks.)

const WAVE := 10.0       # pixels the wisp swings off the straight line
const WAVES := 1.25      # full swings over the flight
const TAIL := 10         # samples in its tail
const POP_TIME := 0.3


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	projectile.visible = false   # the wisp is the shot now
	var wisp := SoulWisp.new()
	wisp.shot = projectile
	wisp.start = projectile.global_position
	wisp.length = maxf(projectile.global_position.distance_to(target.global_position), 1.0) if is_instance_valid(target) else 100.0
	wisp.z_index = 10
	unit.get_tree().current_scene.add_child(wisp)
	wisp.global_position = Vector2.ZERO   # draws in global space


## The wisp in flight, then its sparkle pop.
class SoulWisp extends Node2D:
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var length := 100.0
	var _trail: Array = []   # drawn positions, newest last
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				var at: Vector2 = shot.global_position
				var dir := (at - start).normalized() if at != start else Vector2.RIGHT
				var f := clampf(start.distance_to(at) / length, 0.0, 1.0)
				var swing := DorriganAttack.WAVE * sin(f * TAU * DorriganAttack.WAVES) * (1.0 - f)
				_trail.append(at + dir.orthogonal() * swing)
				if _trail.size() > DorriganAttack.TAIL:
					_trail.pop_front()
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + DorriganAttack.POP_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _trail.is_empty():
			return
		var head: Vector2 = _trail[-1]
		if _landed_at < 0.0:
			var n := _trail.size()
			for i in n:
				var k := float(i + 1) / n
				draw_circle(_trail[i], 1.0 + 2.5 * k, Color(DorriganFx.COLOR, 0.8 * k))
			draw_circle(head, 8.0, DorriganFx.GLOW)
			draw_circle(head, 4.0, Color(DorriganFx.COLOR, 0.9))
			draw_circle(head, 2.0, DorriganFx.LIGHT)
			return
		# The pop: sparkles flying out, flickering between turquoise and pale.
		var p := (_time - _landed_at) / DorriganAttack.POP_TIME
		var flick := int(p * 10.0)
		for i in 10:
			var a := i * TAU / 10.0 + 0.3
			var at := head + Vector2.from_angle(a) * (4.0 + 16.0 * p)
			var color := DorriganFx.LIGHT if (flick + i) % 2 == 0 else DorriganFx.COLOR
			draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color(color, 1.0 - p))
