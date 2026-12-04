class_name CrommelAttack
extends AttackAnimation
## Crommel's attack: his crossbow looses a slim sword, which rides his real shot (so it
## lands when the damage does) and leaves a thin tracer line back to him. A puff of dust
## bursts where it hits, and he rocks back a little as he looses.

const KICK := 2.5        # pixels he rocks back
const TRACER_FADE := 0.3
const TRACER_LENGTH := 45.0   # pixels of tracer behind the sword


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the sword is the shot now
	var sword := SwordBolt.new()
	sword.shot = projectile
	sword.start = projectile.global_position
	sword.heading = (target.global_position - projectile.global_position).angle()
	sword.z_index = 10
	unit.get_tree().current_scene.add_child(sword)
	sword.global_position = projectile.global_position
	_kick(unit, target, interval)


## A quick rock back away from his target, settling slower.
func _kick(unit: BattleUnit, target: BattleUnit, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := minf(1.0, interval * 0.4 / 0.35)
	var away := (unit.global_position - target.global_position).normalized().rotated(-unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", away * KICK, 0.05 * k).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The slim sword in flight, its tracer line, and the dust puff where it lands.
class SwordBolt extends Node2D:
	const STEEL := Color(0.85, 0.87, 0.9)
	const EDGE := Color(1, 1, 1)
	const HILT := Color(0.55, 0.42, 0.25)
	const GUARD := Color(0.78, 0.66, 0.36)
	const TRACER := Color(1, 1, 0.9, 0.7)
	const DUST := Color(0.86, 0.82, 0.75)
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var heading := 0.0
	var _landed := false
	var _age := 0.0   # since it landed

	func _process(delta: float) -> void:
		if not _landed:
			if is_instance_valid(shot) and shot.is_inside_tree():
				var to: Vector2 = shot.global_position
				if to.distance_squared_to(global_position) > 0.01:
					heading = (to - global_position).angle()
				global_position = to
			else:
				_landed = true   # it hit (or its target died)
		else:
			_age += delta
			if _age >= CrommelAttack.TRACER_FADE:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _age / CrommelAttack.TRACER_FADE if _landed else 1.0
		# The tracer: only the last stretch of its path, not all the way back to him.
		var tail := to_local(start).limit_length(CrommelAttack.TRACER_LENGTH)
		draw_line(tail, Vector2.ZERO, Color(TRACER, TRACER.a * fade), 1.2, true)
		if not _landed:
			# Point first along its heading: blade, crossguard, grip, pommel.
			draw_set_transform(Vector2.ZERO, heading)
			draw_line(Vector2(-2, 0), Vector2(12, 0), STEEL, 2.0, true)
			draw_line(Vector2(-2, -0.5), Vector2(11, -0.5), EDGE, 0.6, true)
			draw_colored_polygon(PackedVector2Array([Vector2(12, -1), Vector2(15, 0), Vector2(12, 1)]), STEEL)
			draw_line(Vector2(-2, -3.5), Vector2(-2, 3.5), GUARD, 2.0, true)
			draw_line(Vector2(-8, 0), Vector2(-3, 0), HILT, 2.0, true)
			draw_circle(Vector2(-9, 0), 1.5, GUARD)
			return
		# Dust puffing out around the hit.
		var g := _age / CrommelAttack.TRACER_FADE
		for i in 5:
			var a := TAU * i / 5.0
			draw_circle(Vector2(cos(a) * 10.0 * g, sin(a) * 6.0 * g), 2.0 + 3.0 * g, Color(DUST, 0.7 * (1.0 - g)))
