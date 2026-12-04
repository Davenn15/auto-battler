class_name RavallAttack
extends AttackAnimation
## Ravall's attack: he crouches low, then pounces on his target on a small hop, and three
## claw-like slash marks rake down across it as the hit lands.

const REACH := 30.0    # pixels he pounces in
const HOP := 14.0      # how high the pounce arcs
const TIME := 0.61
const MAX_SHARE := 0.45
const CROUCH := Vector2(1.08, 0.9)


func wind_up_time(interval: float) -> float:
	return (0.14 + 0.12) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * 3.0, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "scale", CROUCH, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pounce(unit, tween, dir, 0.12 * k)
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
		_pounce(unit, tween, dir, 0.08 * k)
	tween.tween_callback(_claws.bind(unit, target, aim))
	_settle(unit, tween, k)


## The leap: forward along a little arc, stretching up out of the crouch.
func _pounce(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	var node := unit.melee_motion
	var from := node.position
	tween.tween_method(func(f: float) -> void:
		if is_instance_valid(node):
			node.position = from.lerp(dir * REACH, f) + Vector2(0, -HOP * sin(PI * f)),
		0.0, 1.0, time)
	tween.parallel().tween_property(node, "scale", Vector2(0.97, 1.05), time)


func _settle(unit: BattleUnit, tween: Tween, k: float) -> void:
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "scale", Vector2.ONE, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _claws(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := ClawMarks.new()
	fx.side = 1.0 if cos(aim) >= 0.0 else -1.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -16)


## Three parallel slashes raking down across the target.
class ClawMarks extends Node2D:
	const TIME := 0.22
	const COLOR := Color(1, 0.94, 0.94)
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
		var r := minf(f * 3.0, 1.0)
		var color := Color(COLOR, 1.0 - f)
		for i in [-1, 0, 1]:
			var top := Vector2(-side * 7.0 + i * 7.0, -14)
			draw_line(top, top + Vector2(side * 14.0, 28.0) * r, color, 2.5, true)
