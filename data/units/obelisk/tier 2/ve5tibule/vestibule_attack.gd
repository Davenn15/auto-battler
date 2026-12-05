class_name VestibuleAttack
extends AttackAnimation
## Vestibule's attack: a portal shot. The ring in his body flares, and a pale blue disc fires
## out of it with faint afterimages (riding his real shot, so it lands when the damage does).
## On the hit, two rings ripple out round the target.

const PORTAL_DROP := 0.2   # the ring sits this share of his height below his centre
const FLARE_TIME := 0.15
const RIPPLE_TIME := 0.35
const LIGHT := Color(0.84, 0.93, 1.0)


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the disc is the shot now
	var size := KeepsakeVfx._sprite_size(unit)
	var shot := PortalShot.new()
	shot.shot = projectile
	shot.portal = unit.global_position + Vector2(0, size.y * PORTAL_DROP)
	shot.portal_radius = size.x * 0.3
	shot.z_index = 10
	unit.get_tree().current_scene.add_child(shot)
	shot.global_position = Vector2.ZERO   # draws in global space


## The portal's flare, the disc in flight, then the ripple.
class PortalShot extends Node2D:
	const AFTERIMAGES := 3
	var shot   # the real projectile; untyped: freed when it hits
	var portal := Vector2.ZERO
	var portal_radius := 10.0
	var _trail: Array = []   # flight positions, newest last
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				# Leaves from the portal, easing onto the real shot's path.
				var at: Vector2 = shot.global_position
				var settle := minf(_time / 0.08, 1.0)
				_trail.append(portal.lerp(at, settle) if settle < 1.0 else at)
				if _trail.size() > AFTERIMAGES * 3 + 1:
					_trail.pop_front()
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + VestibuleAttack.RIPPLE_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var blue: Color = StunBoltGambit.COLOR
		# The portal flaring as he fires.
		if _time < VestibuleAttack.FLARE_TIME:
			var p := _time / VestibuleAttack.FLARE_TIME
			draw_arc(portal, portal_radius * (1.0 + 0.2 * p), 0.0, TAU, 24, Color(VestibuleAttack.LIGHT, 1.0 - p), 3.0, true)
		if _trail.is_empty():
			return
		var head: Vector2 = _trail[-1]
		if _landed_at < 0.0:
			var first: Vector2 = _trail[0]
			var dir: Vector2 = (head - first).normalized() if _trail.size() > 1 else Vector2.RIGHT
			# Faint afterimages behind it, then the disc itself: an upright oval facing its way.
			for i in range(AFTERIMAGES, -1, -1):
				var at := _trail.size() - 1 - i * 3
				if at < 0:
					continue
				var color: Color = blue if i > 0 else VestibuleAttack.LIGHT
				var alpha := 1.0 if i == 0 else 0.3 - i * 0.07
				draw_set_transform(_trail[at], dir.angle(), Vector2(0.45, 1.0))
				draw_circle(Vector2.ZERO, 7.0 - i, Color(color, alpha))
			draw_set_transform(head, dir.angle(), Vector2(0.5, 1.0))
			draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 20, blue, 1.5, true)
			draw_set_transform(Vector2.ZERO)
			return
		# The ripple: two upright rings spreading round the target.
		var q := (_time - _landed_at) / VestibuleAttack.RIPPLE_TIME
		var grow := 1.0 - pow(1.0 - q, 2.0)
		for i in 2:
			var scale_by := 1.0 - i * 0.4
			draw_set_transform(head, 0.0, Vector2(0.6, 1.0))
			draw_arc(Vector2.ZERO, (10.0 + 20.0 * grow) * scale_by, 0.0, TAU, 24, Color(blue, 1.0 - q), 2.5, true)
		draw_set_transform(Vector2.ZERO)
