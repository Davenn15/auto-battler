class_name SiltAttack
extends AttackAnimation
## Silt's attack: a little wind-back, then a knife tumbles end over end to his target. The
## knife rides his real shot, so it lands when the damage does.

const SPIN := 32.0   # radians per second


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the knife is the shot now
	var knife := SpinningKnife.new()
	knife.shot = projectile
	knife.spin_dir = 1.0 if target.global_position.x >= unit.global_position.x else -1.0
	knife.z_index = 10
	unit.get_tree().current_scene.add_child(knife)
	knife.global_position = projectile.global_position
	_throw(unit, interval, knife.spin_dir)


## His throw: a small rock back and through.
func _throw(unit: BattleUnit, interval: float, side: float) -> void:
	if unit.melee_motion == null:
		return
	var k := minf(1.0, interval * 0.4 / 0.3)
	var node := unit.melee_motion
	var tween := node.create_tween()
	tween.tween_property(node, "rotation", -0.12 * side, 0.07 * k)
	tween.tween_property(node, "rotation", 0.08 * side, 0.08 * k)
	tween.tween_property(node, "rotation", 0.0, 0.15 * k)


class SpinningKnife extends Node2D:
	const BLADE := Color(0.9, 0.91, 0.93)
	const GUARD := Color(0.73, 0.75, 0.78)
	const GRIP := Color(0.42, 0.29, 0.2)
	var shot   # the real projectile; untyped: freed when it hits
	var spin_dir := 1.0
	var _angle := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(shot) or not shot.is_inside_tree():
			queue_free()   # it hit (or its target died)
			return
		global_position = shot.global_position
		_angle += SiltAttack.SPIN * spin_dir * delta
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, _angle, Vector2(spin_dir, 1))
		draw_colored_polygon(PackedVector2Array([Vector2(9, 0), Vector2(0, -2.2), Vector2(0, 2.2)]), BLADE)
		draw_rect(Rect2(-6, -1.5, 6, 3), GRIP)
		draw_rect(Rect2(-0.5, -3, 1.5, 6), GUARD)
