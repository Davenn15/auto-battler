class_name BatteryAttack
extends AttackAnimation
## Battery's attack: an arc jolt. The purple node on top of it glows, then a crackling bolt
## snaps from the node to the target, riding its real shot (the bolt's end follows the shot,
## so it reaches the target when the damage lands) and holding there for a moment. Battery
## shudders as it fires, and sparks pop on the target.

const NODE_RISE := 0.36   # the node sits this share of its height above its centre
const GLOW_TIME := 0.12
const HOLD_TIME := 0.1    # the bolt stays on the target this long after it lands
const POP_TIME := 0.3
const SHAKE := 1.5        # how far it shudders, in pixels


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the bolt is the shot now
	var size := KeepsakeVfx._sprite_size(unit)
	if unit.melee_motion != null:
		var tween := KeepsakeVfx.attack_tween(unit)
		for i in 4:
			var side := SHAKE if i % 2 == 0 else -SHAKE
			tween.tween_property(unit.melee_motion, "position", Vector2(side, 0), 0.025)
		tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.025)
	var jolt := ArcJolt.new()
	jolt.unit = unit
	jolt.shot = projectile
	jolt.rise = size.y * NODE_RISE
	jolt.tip = projectile.global_position
	jolt.target_at = target.global_position
	jolt._launch = projectile.global_position
	jolt._aim = projectile.global_position.distance_to(target.global_position)
	jolt.node_at = (unit.sprite.global_position if unit.sprite != null else unit.global_position) + Vector2(0, -jolt.rise)
	jolt.z_index = 10
	unit.get_tree().current_scene.add_child(jolt)
	jolt.global_position = Vector2.ZERO   # draws in global space


## The node's glow, the bolt (re-jagged every frame so it crackles), then the sparks.
class ArcJolt extends Node2D:
	const SEGMENTS := 8
	var unit   # untyped: may be freed
	var shot   # the real projectile; freed when it hits
	var rise := 20.0
	var tip := Vector2.ZERO        # where the bolt ends: the shot, then where it landed
	var node_at := Vector2.ZERO
	var target_at := Vector2.ZERO   # where the target stood as it fired
	var _launch := Vector2.ZERO
	var _aim := 1.0
	var _landed_at := -1.0
	var _time := 0.0
	var _rng := RandomNumberGenerator.new()   # never CombatRng: looks only

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(unit) and unit.is_inside_tree() and unit.sprite != null:
			node_at = unit.sprite.global_position + Vector2(0, -rise)
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				# Leaves from the node, closing onto the real shot's path as it flies, so
				# the end is exactly on the shot when it lands.
				var at: Vector2 = shot.global_position
				var gone := clampf(at.distance_to(_launch) / maxf(_aim, 1.0), 0.0, 1.0)
				tip = at + (node_at - _launch) * (1.0 - gone)
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + BatteryAttack.POP_TIME:
			queue_free()
			return
		queue_redraw()

	## One jagged line from `a` to `b`, wandering up to `jitter` pixels to either side.
	func _bolt(a: Vector2, b: Vector2, jitter: float, color: Color, width: float) -> void:
		var points := PackedVector2Array([a])
		var normal := (b - a).normalized().orthogonal()
		for i in range(1, SEGMENTS):
			var f := float(i) / SEGMENTS
			points.append(a.lerp(b, f) + normal * _rng.randf_range(-jitter, jitter) * sin(PI * f))
		points.append(b)
		draw_polyline(points, color, width, true)

	func _draw() -> void:
		var deep: Color = RailgunGambit.COLOR
		var light: Color = RailgunGambit.CORE
		# The node glowing as it fires.
		if _time < BatteryAttack.GLOW_TIME:
			var g := 1.0 - _time / BatteryAttack.GLOW_TIME
			draw_circle(node_at, 3.0 + 4.0 * g, Color(light, 0.6 * g))
		# The bolt: deep purple, light purple, then a white core, until it's held long enough.
		var since := _time - _landed_at if _landed_at >= 0.0 else 0.0
		if _landed_at < 0.0 or since < BatteryAttack.HOLD_TIME:
			var fade := 1.0 - since / BatteryAttack.HOLD_TIME if _landed_at >= 0.0 else 1.0
			_bolt(node_at, tip, 9.0, Color(deep, fade), 4.0)
			_bolt(node_at, tip, 6.0, Color(light, fade), 2.0)
			_bolt(node_at, tip, 3.0, Color(1, 1, 1, fade), 1.0)
		if _landed_at < 0.0:
			return
		# The sparks on the target: a flash, a ring and a few flecks flying out.
		var p := since / BatteryAttack.POP_TIME
		draw_circle(tip, 5.0 * (1.0 - p) + 1.0, Color(1, 1, 1, 1.0 - p))
		draw_arc(tip, 4.0 + 16.0 * p, 0.0, TAU, 20, Color(light, 1.0 - p), 2.0, true)
		for k in 6:
			var angle := k * 1.05 + 0.3
			var at := tip + Vector2.from_angle(angle) * (6.0 + 14.0 * p)
			draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color(light, 1.0 - p))
