class_name MPathAttack
extends AttackAnimation
## M-Path's attack: a cable lash from the light in his core. A pink cable whips out on a
## curve (its tip riding his real shot, so it lands when the damage does), cracks on the
## target with a spray of sparks, then pulls back into his core.

const CORE_LIFT := 0.13      # the core light sits this share of his height above his centre
const SAG := 16.0            # how far the cable bows out on the way, at most
const RETRACT_TIME := 0.18
const CRACK_TIME := 0.2
const LIGHT := Color(1.0, 0.76, 0.89)


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the cable is the shot now
	var lash := CableLash.new()
	lash.unit = unit
	lash.shot = projectile
	lash.core = Vector2(0, -KeepsakeVfx._sprite_size(unit).y * CORE_LIFT)
	lash.length = maxf(projectile.global_position.distance_to(target.global_position), 1.0)
	lash.side = 1.0 if randf() < 0.5 else -1.0
	lash.z_index = 10
	unit.get_tree().current_scene.add_child(lash)
	lash.global_position = Vector2.ZERO   # draws in global space


## The cable going out, cracking and coming back.
class CableLash extends Node2D:
	var unit   # untyped: may be freed; the cable comes from his core while he lives
	var shot   # the real projectile; untyped: freed when it hits
	var core := Vector2.ZERO   # the core light, from his centre
	var length := 100.0
	var side := 1.0            # which way the cable bows
	var _root := Vector2.ZERO  # the core's last known spot (global)
	var _tip := Vector2.ZERO
	var _reach := 0.0          # 0 to 1: how far out it is
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(unit) and unit.is_inside_tree():
			var body: Node2D = unit.melee_motion if unit.melee_motion != null else unit
			_root = body.global_position + core
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				_tip = shot.global_position
				_reach = clampf(_root.distance_to(_tip) / length, 0.0, 1.0)
			else:
				_landed_at = _time   # it hit (or its target died)
				_reach = 1.0
		else:
			var back := (_time - _landed_at) / MPathAttack.RETRACT_TIME
			if back >= 1.0 and _time - _landed_at >= MPathAttack.CRACK_TIME:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		if _tip == Vector2.ZERO:
			return
		var out := 1.0
		if _landed_at >= 0.0:
			out = 1.0 - clampf((_time - _landed_at) / MPathAttack.RETRACT_TIME, 0.0, 1.0)
		if out > 0.0:
			var end := _root.lerp(_tip, out)
			var across := (end - _root).orthogonal().normalized()
			# Bows one way going out, whips the other way coming back.
			var bow := MPathAttack.SAG * sin(PI * _reach) * side if _landed_at < 0.0 else -MPathAttack.SAG * 0.8 * sin(PI * out) * side
			var mid := (_root + end) * 0.5 + across * bow
			var points := PackedVector2Array()
			for i in 13:
				var u := i / 12.0
				points.append(_root.lerp(mid, u).lerp(mid.lerp(end, u), u))
			draw_polyline(points, PathLink.COLOR, 3.5, true)
			draw_polyline(points, MPathAttack.LIGHT, 1.2, true)
			draw_circle(end, 3.0, MPathAttack.LIGHT)
		draw_circle(_root, 3.5, Color(MPathAttack.LIGHT, 0.6 * out))   # the core glowing while it's out
		# The crack: sparks spraying from where it struck.
		if _landed_at >= 0.0:
			var p := clampf((_time - _landed_at) / MPathAttack.CRACK_TIME, 0.0, 1.0)
			if p < 1.0:
				var facing := (_tip - _root).angle()
				for i in 7:
					var a := facing + PI + (i - 3) * 0.4
					var d := 6.0 + 14.0 * (1.0 - pow(1.0 - p, 2.0))
					var dir := Vector2.from_angle(a)
					var color := PathLink.COLOR if i % 2 == 0 else Color.WHITE
					draw_line(_tip + dir * d * 0.4, _tip + dir * d, Color(color, 1.0 - p), 2.0, true)
