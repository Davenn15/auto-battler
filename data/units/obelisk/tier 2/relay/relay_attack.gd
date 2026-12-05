class_name RelayAttack
extends AttackAnimation
## Relay's attack: a relay hop. A jagged orange spark jumps up to a relay point above the
## gap, which flashes, then jumps down onto the target (riding Relay's real shot, so it lands
## when the damage does). Each leg fades once the spark has passed on.

const RISE := 36.0        # how high above the line the relay point sits
const JAGS := 5           # zigzag points per leg
const JAG := 4.0          # pixels each zigzag point sits off the line
const FADE := 0.15        # seconds a finished leg takes to fade
const FLASH_TIME := 0.25  # the relay point's flash, and the hit's


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the spark is the shot now
	var hop := RelayHop.new()
	hop.shot = projectile
	hop.target = target
	hop.start = projectile.global_position + Vector2(0, -8)
	hop.length = maxf(projectile.global_position.distance_to(target.global_position), 1.0)
	hop.z_index = 10
	unit.get_tree().current_scene.add_child(hop)
	hop.global_position = Vector2.ZERO   # draws in global space


## The two legs of the hop, the relay point's flash and the hit.
class RelayHop extends Node2D:
	var shot     # the real projectile; untyped: freed when it hits
	var target   # untyped: may be freed
	var start := Vector2.ZERO
	var length := 100.0
	var _end := Vector2.ZERO      # the target's spot, kept up to date while it lives
	var _relay := Vector2.ZERO    # the relay point (fixed once set)
	var _f := 0.0                 # the shot's progress, 0 to 1
	var _at_relay := -1.0         # when the spark reached the relay point
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(target) and target.is_inside_tree():
			_end = target.global_position + Vector2(0, -10)
		if _relay == Vector2.ZERO:
			_relay = (start + _end) * 0.5 + Vector2(0, -RelayAttack.RISE)
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				_f = clampf(start.distance_to(shot.global_position) / length, 0.0, 1.0)
			else:
				_landed_at = _time   # it hit (or its target died)
				_f = 1.0
			if _f >= 0.5 and _at_relay < 0.0:
				_at_relay = _time
		elif _time >= _landed_at + RelayAttack.FLASH_TIME:
			queue_free()
			return
		queue_redraw()

	## A zigzag from a to b, `share` (0 to 1) of the way. The zigzag flips each frame-ish, so it crackles.
	func _leg(a: Vector2, b: Vector2, share: float, alpha: float) -> void:
		if share <= 0.0 or alpha <= 0.0:
			return
		var normal := (b - a).normalized().orthogonal()
		var flip := 1.0 if int(_time * 30.0) % 2 == 0 else -1.0
		var points := PackedVector2Array([a])
		for i in range(1, RelayAttack.JAGS + 1):
			var u := float(i) / RelayAttack.JAGS
			if u > share:
				points.append(a.lerp(b, share))
				break
			var off := 0.0 if i == RelayAttack.JAGS else RelayAttack.JAG * (1.0 if i % 2 == 0 else -1.0) * flip
			points.append(a.lerp(b, u) + normal * off)
		var color: Color = RelayCopyPassive.COLOR
		draw_polyline(points, Color(color, alpha), 3.5, true)
		draw_polyline(points, Color(RelayCopyPassive.LIGHT, alpha), 1.3, true)

	func _draw() -> void:
		# Up to the relay point, then fading once the spark has jumped on.
		var up_fade := 1.0 if _at_relay < 0.0 else 1.0 - clampf((_time - _at_relay) / RelayAttack.FADE, 0.0, 1.0)
		_leg(start, _relay, minf(_f / 0.5, 1.0), up_fade)
		# Down onto the target.
		var down_fade := 1.0 if _landed_at < 0.0 else 1.0 - clampf((_time - _landed_at) / RelayAttack.FADE, 0.0, 1.0)
		_leg(_relay, _end, clampf((_f - 0.5) / 0.5, 0.0, 1.0), down_fade)
		# The relay point flashing as the spark passes through.
		if _at_relay >= 0.0:
			var p := (_time - _at_relay) / RelayAttack.FLASH_TIME
			if p < 1.0:
				draw_circle(_relay, 4.5, Color(RelayCopyPassive.LIGHT, 1.0 - p))
				draw_arc(_relay, 5.0 + 8.0 * p, 0.0, TAU, 16, Color(RelayCopyPassive.COLOR, 1.0 - p), 1.5, true)
		# The hit.
		if _landed_at >= 0.0:
			var q := (_time - _landed_at) / RelayAttack.FLASH_TIME
			draw_circle(_end, 9.0 * (1.0 - q) + 2.0, Color(RelayCopyPassive.LIGHT, 1.0 - q))
