class_name CodgerAttack
extends AttackAnimation
## Codger's attack: he throws his crookblade on a line. It tumbles end over end out to his
## target (riding his real shot, so it lands when the damage does), bites, and he reels it
## back hand over hand.

const BITE_TIME := 0.08   # it sits in the target a moment
const REEL_TIME := 0.3
const LIFT := 12.0        # how high its arc rises at the middle
const SPIN := 28.0        # radians per second on the way out


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the crookblade is the shot now
	var crook := ThrownCrook.new()
	crook.unit = unit
	crook.shot = projectile
	crook.target_pos = target.global_position
	crook.spin_dir = 1.0 if target.global_position.x >= unit.global_position.x else -1.0
	crook.z_index = 10
	unit.get_tree().current_scene.add_child(crook)
	crook.global_position = projectile.global_position
	crook.start = projectile.global_position
	_throw_arm(unit, interval, crook.spin_dir)


## His throw: a quick rock back and forward of his whole picture.
func _throw_arm(unit: BattleUnit, interval: float, side: float) -> void:
	if unit.melee_motion == null:
		return
	var k := minf(1.0, interval * 0.4 / 0.3)
	var node := unit.melee_motion
	var tween := node.create_tween()
	tween.tween_property(node, "rotation", -0.3 * side, 0.08 * k)
	tween.tween_property(node, "rotation", 0.22 * side, 0.08 * k)
	tween.tween_property(node, "rotation", 0.0, 0.14 * k)


class ThrownCrook extends Node2D:
	const WOOD := Color(0.54, 0.42, 0.27)
	const STEEL := Color(0.85, 0.87, 0.89)
	const LINE := Color(0.86, 0.82, 0.7, 0.7)
	var unit   # untyped: may be freed
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var target_pos := Vector2.ZERO
	var spin_dir := 1.0
	var _angle := 0.0
	var _state := 0   # 0 flying out, 1 biting, 2 reeling back
	var _timer := 0.0
	var _bite_pos := Vector2.ZERO

	func _process(delta: float) -> void:
		match _state:
			0:
				if is_instance_valid(shot) and shot.is_inside_tree():
					var to_go: float = shot.global_position.distance_to(target_pos)
					var total := maxf(start.distance_to(target_pos), 1.0)
					var f := clampf(1.0 - to_go / total, 0.0, 1.0)
					global_position = shot.global_position + Vector2(0, -sin(f * PI) * CodgerAttack.LIFT)
					_angle += CodgerAttack.SPIN * spin_dir * delta
				else:
					_state = 1   # it hit (or its target died): bite, then reel in
					_bite_pos = global_position
			1:
				_timer += delta
				if _timer >= CodgerAttack.BITE_TIME:
					_state = 2
					_timer = 0.0
			2:
				_timer += delta
				if not is_instance_valid(unit) or not unit.is_inside_tree():
					queue_free()
					return
				var f := minf(_timer / CodgerAttack.REEL_TIME, 1.0)
				global_position = _bite_pos.lerp(_hand(), f * f)
				_angle -= CodgerAttack.SPIN * 0.7 * spin_dir * delta
				if f >= 1.0:
					queue_free()
					return
		queue_redraw()

	## Where the line comes from: his hands.
	func _hand() -> Vector2:
		if is_instance_valid(unit):
			return unit.global_position + Vector2(10 * spin_dir, -8)
		return start

	func _draw() -> void:
		# The line back to his hands, sagging a little.
		var hand := to_local(_hand())
		var mid := hand * 0.5 + Vector2(0, 8)
		var points := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			points.append(hand.lerp(mid, t).lerp(mid.lerp(Vector2.ZERO, t), t))
		draw_polyline(points, LINE, 1.0, true)
		# The crookblade: a short haft and a steel hook with a point.
		draw_set_transform(Vector2.ZERO, _angle, Vector2(spin_dir, 1))
		draw_line(Vector2(-14, 0), Vector2(8, 0), WOOD, 3.0, true)
		draw_arc(Vector2(8, -6), 6.0, PI / 2, -PI * 0.6, 10, STEEL, 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(4, -11), Vector2(10, -13), Vector2(7, -8)]), STEEL)
