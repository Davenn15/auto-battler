class_name InjectorAttack
extends AttackAnimation
## Injector's attack: it kicks back as it fires, and two violet dots corkscrew round each
## other on their way in (riding its real shot, so they land when the damage does). On the
## hit a drop splashes down and a ring spreads out.

const KICK := 5.0
const SWING := 6.0      # pixels each dot swings off the line
const TWISTS := 3.5     # full turns of the helix over the flight
const TAIL := 8         # samples in each dot's tail
const SPLASH_TIME := 0.4


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the helix is the shot now
	var helix := TwinHelix.new()
	helix.shot = projectile
	helix.start = projectile.global_position
	helix.length = maxf(projectile.global_position.distance_to(target.global_position), 1.0) if is_instance_valid(target) else 100.0
	helix.z_index = 10
	unit.get_tree().current_scene.add_child(helix)
	helix.global_position = Vector2.ZERO   # draws in global space
	_kick(unit, target, interval)


## A small recoil away from the target.
func _kick(unit: BattleUnit, target: BattleUnit, interval: float) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null or not is_instance_valid(target):
		return
	var k := minf(1.0, interval * 0.45 / 0.25)
	var dir := (target.global_position - unit.global_position).normalized().rotated(-unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * KICK, 0.05 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.2 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The two dots in flight, then the splash.
class TwinHelix extends Node2D:
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var length := 100.0
	var _trails: Array = [[], []]   # each dot's drawn positions, newest last
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				var at: Vector2 = shot.global_position
				var dir := (at - start).normalized() if at != start else Vector2.RIGHT
				var f := clampf(start.distance_to(at) / length, 0.0, 1.0)
				var swing := InjectorAttack.SWING * sin(f * TAU * InjectorAttack.TWISTS) * minf(f * 6.0, 1.0)
				for i in 2:
					var trail: Array = _trails[i]
					trail.append(at + dir.orthogonal() * (swing if i == 0 else -swing))
					if trail.size() > InjectorAttack.TAIL:
						trail.pop_front()
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + InjectorAttack.SPLASH_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var first: Array = _trails[0]
		if first.is_empty():
			return
		if _landed_at < 0.0:
			for d in 2:
				var trail: Array = _trails[d]
				var color: Color = VirusDosePassive.COLOR if d == 0 else VirusDosePassive.LIGHT
				var n := trail.size()
				for i in n:
					var k := float(i + 1) / n
					draw_circle(trail[i], 0.8 + 2.2 * k, Color(color, 0.9 * k))
			return
		# The splash: a drop falling from where they met and a ring spreading out.
		var second: Array = _trails[1]
		var hit: Vector2 = (first[-1] + second[-1]) * 0.5
		var p := (_time - _landed_at) / InjectorAttack.SPLASH_TIME
		var ease_out := 1.0 - pow(1.0 - p, 2.0)
		var fade := 1.0 - p
		draw_set_transform(hit + Vector2(0, 14.0 * ease_out), 0.0, Vector2(0.6, 1.0))
		draw_circle(Vector2.ZERO, 4.0, Color(VirusDosePassive.COLOR, fade))
		draw_set_transform(Vector2.ZERO)
		draw_arc(hit, 5.0 + 12.0 * ease_out, 0.0, TAU, 24, Color(VirusDosePassive.COLOR, 0.9 * fade), 2.0, true)
