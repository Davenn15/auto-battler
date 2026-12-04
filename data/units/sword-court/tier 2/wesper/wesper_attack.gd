class_name WesperAttack
extends AttackAnimation
## Wesper's attack: a fencer's lunge. She draws back a touch, lunges straight in, and a thin
## thrust line darts into her target with a little star-glint at its tip as the hit lands.

const BACK := 5.0      # pixels she draws back
const REACH := 32.0    # pixels she lunges in
const TIME := 0.65
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.2 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.2 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lunge(unit, tween, dir, 0.1 * k)
	# No hit came: step back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_lunge(unit, tween, dir, 0.06 * k)
	tween.tween_callback(_thrust.bind(unit, target, aim))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _lunge(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _thrust(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := ThrustGlint.new()
	fx.aim = aim
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


## A thin line darting in to the target's centre, with a four-point glint at its tip.
class ThrustGlint extends Node2D:
	const TIME := 0.18
	const GLINT := Color(1, 0.98, 0.78)
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := _age / TIME
		var r := minf(f * 4.0, 1.0)
		var back := -Vector2.from_angle(aim) * 30.0
		draw_line(back, back.lerp(Vector2.from_angle(aim) * 4.0, r), Color(1, 1, 1, 1.0 - f), 2.0, true)
		var tip := Vector2.from_angle(aim) * 4.0
		var s := 4.0 + 4.0 * f
		var color := Color(GLINT, 1.0 - f)
		draw_line(tip - Vector2(s, 0), tip + Vector2(s, 0), color, 1.5, true)
		draw_line(tip - Vector2(0, s), tip + Vector2(0, s), color, 1.5, true)
