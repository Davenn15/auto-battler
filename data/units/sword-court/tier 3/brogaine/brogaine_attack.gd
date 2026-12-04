class_name BrogaineAttack
extends AttackAnimation
## Brogaine's attack: a haymaker. He twists back, then throws a big swinging punch; the tail
## of its swing arc and a jagged impact star flash on his target as the hit lands.

const BACK := 6.0      # pixels he draws back
const TWIST := 0.12    # radians he twists back
const REACH := 26.0    # pixels he swings in
const TIME := 0.68
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.18 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := 1.0 if dir.x >= 0.0 else -1.0
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * BACK, 0.18 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", -TWIST * side, 0.18 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing(unit, tween, dir, side, 0.1 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	_settle(unit, tween, k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_swing(unit, tween, dir, 1.0 if dir.x >= 0.0 else -1.0, 0.06 * k)
	tween.tween_callback(_impact.bind(unit, target, aim))
	_settle(unit, tween, k)


## The punch: in, turning through.
func _swing(unit: BattleUnit, tween: Tween, dir: Vector2, side: float, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(unit.melee_motion, "rotation", 0.08 * side, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _settle(unit: BattleUnit, tween: Tween, k: float) -> void:
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.4 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "rotation", 0.0, 0.4 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _impact(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := ImpactStar.new()
	fx.side = 1.0 if cos(aim) >= 0.0 else -1.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


## The end of the swing arc sweeping into the target, and a jagged star bursting there.
class ImpactStar extends Node2D:
	const TIME := 0.2
	const STAR := Color(1, 0.94, 0.78)
	var side := 1.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := _age / TIME
		# The swing's tail: an arc below and behind, curving up into the hit.
		var arc_fade := maxf(0.0, 1.0 - f * 2.0)
		if arc_fade > 0.0:
			var c := Vector2(-side * 12.0, 20.0)
			var a0 := -PI * 0.75 if side > 0.0 else -PI * 0.25
			draw_arc(c, 28.0, a0, a0 + 1.2 * side, 12, Color(1, 1, 1, 0.7 * arc_fade), 3.0, true)
		# The star: ten points, alternating long and short, growing as it fades.
		var radius := 8.0 + 10.0 * f
		var points := PackedVector2Array()
		for i in 11:
			var a := TAU * i / 10.0
			points.append(Vector2.from_angle(a) * (radius if i % 2 == 0 else radius * 0.45))
		draw_polyline(points, Color(STAR, 1.0 - f), 2.5, true)
