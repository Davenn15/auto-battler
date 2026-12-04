class_name LunckAttack
extends AttackAnimation
## Lunck's attack: he tilts back and steps in, then swings his banner so a broad arc of
## orange cloth sweeps across his target as the hit lands, and he settles back upright.

const STEP := 14.0     # pixels he steps in
const TILT := 0.15     # radians he leans back, then forward
const TIME := 0.52
const MAX_SHARE := 0.45
const CLOTH := Color(0.95, 0.64, 0.23)
const CLOTH_LIGHT := Color(1.0, 0.82, 0.54)


func wind_up_time(interval: float) -> float:
	return 0.22 * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := _side(aim)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "rotation", -TILT * side, 0.12 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "position", dir * STEP * 0.4, 0.12 * k)
	_swing_in(unit, tween, dir, side, 0.1 * k)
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
		_swing_in(unit, tween, dir, _side(aim), 0.06 * k)
	tween.tween_callback(_sweep.bind(unit, target, aim))
	_settle(unit, tween, k)


## The swing: forward and leaning into it.
func _swing_in(unit: BattleUnit, tween: Tween, dir: Vector2, side: float, time: float) -> void:
	tween.tween_property(unit.melee_motion, "rotation", TILT * side, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(unit.melee_motion, "position", dir * STEP, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _settle(unit: BattleUnit, tween: Tween, k: float) -> void:
	tween.tween_property(unit.melee_motion, "rotation", 0.0, 0.3 * k).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## 1 when he swings to the right, -1 to the left (so he leans the right way).
static func _side(aim: float) -> float:
	return 1.0 if cos(aim) >= 0.0 else -1.0


func _sweep(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := ClothSweep.new()
	fx.aim = aim
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -6) - Vector2.from_angle(aim) * 20.0


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## The banner's cloth sweeping over the target from above: a band of orange with a light edge.
class ClothSweep extends Node2D:
	const GROW := 0.1
	const FADE := 0.14
	const OUTER := 32.0
	const INNER := 21.0
	const START := -2.0
	const SWEEP := 1.9
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= GROW + FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := minf(_age / GROW, 1.0)
		var fade := 1.0 - clampf((_age - GROW) / FADE, 0.0, 1.0)
		# Turned toward the target; mirrored when aiming left so it still comes from above.
		draw_set_transform(Vector2.ZERO, aim, Vector2(1, LunckAttack._side(aim)))
		var a1 := START + SWEEP * f
		_band(START, a1, INNER, OUTER, Color(LunckAttack.CLOTH, fade))
		_band(START, a1, OUTER - 4.0, OUTER, Color(LunckAttack.CLOTH_LIGHT, fade))

	func _band(from: float, to: float, inner: float, outer: float, color: Color) -> void:
		if to - from < 0.01:
			return
		var points := PackedVector2Array()
		var steps := 14
		for i in steps + 1:
			points.append(Vector2.from_angle(lerpf(from, to, float(i) / steps)) * outer)
		for i in range(steps, -1, -1):
			points.append(Vector2.from_angle(lerpf(from, to, float(i) / steps)) * inner)
		draw_colored_polygon(points, color)
