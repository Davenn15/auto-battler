class_name PrancelotAttack
extends AttackAnimation
## Prancelot's attack: a short ribbon of three wavy lines, like a stretch of music staff,
## rides his real shot (so it lands when the damage does) and frays apart on the hit.

const COLOR := Color(0.73, 0.47, 0.92)
const LENGTH := 36.0    # pixels of ribbon
const GAP := 3.5        # pixels between its lines
const FRAY_TIME := 0.25


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	projectile.visible = false   # the ribbon is the shot now
	var ribbon := StaffRibbon.new()
	ribbon.shot = projectile
	ribbon.start = projectile.global_position
	ribbon.heading = (target.global_position - projectile.global_position).angle()
	ribbon.z_index = 10
	unit.get_tree().current_scene.add_child(ribbon)
	ribbon.global_position = projectile.global_position


class StaffRibbon extends Node2D:
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var heading := 0.0
	var _time := 0.0
	var _landed := false
	var _age := 0.0   # since it landed

	func _process(delta: float) -> void:
		_time += delta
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
			if _age >= PrancelotAttack.FRAY_TIME:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, heading)
		if not _landed:
			# Three wavy lines trailing back from the head, no longer than it has flown.
			var length := minf(PrancelotAttack.LENGTH, global_position.distance_to(start))
			for line in [-1, 0, 1]:
				var points := PackedVector2Array()
				for i in 13:
					var x := -length * i / 12.0
					var y: float = line * PrancelotAttack.GAP + 2.5 * sin(x * 0.18 - _time * 30.0) * (i / 12.0)
					points.append(Vector2(x, y))
				draw_polyline(points, Color(PrancelotAttack.COLOR, 0.9), 1.3, true)
			return
		# Frayed: the lines fly apart and fade.
		var f := _age / PrancelotAttack.FRAY_TIME
		var color := Color(PrancelotAttack.COLOR, 1.0 - f)
		for line in [-1, 0, 1]:
			var spread: float = line * (PrancelotAttack.GAP + 12.0 * f)
			draw_line(Vector2(-12 - 6 * f, spread * 0.6), Vector2(6 + 10 * f, spread - 6 * f), color, 1.3, true)
