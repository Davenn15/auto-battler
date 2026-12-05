class_name GrouserAttack
extends AttackAnimation
## Grouser's attack: a claw snip. He draws back, lunges, and two neon yellow blades snap shut
## across his target with a white flash where they meet. Then he settles back.

const BACK := 5.0
const LUNGE := 30.0
const TIME := 0.5
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return 0.14 * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * BACK, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(node, "position", Vector2.ZERO, 0.2 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", dir * LUNGE, 0.07 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_snip.bind(unit, target, aim))
	tween.tween_property(node, "position", Vector2.ZERO, 0.33 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _snip(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := ClawSnip.new()
	fx.aim = aim
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -12)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## Two blades pivoting shut from his side of the target, then a flash and a fade.
class ClawSnip extends Node2D:
	const CLOSE := 0.06
	const HOLD := 0.1
	const FADE := 0.15
	const LENGTH := 30.0
	const OPEN := 0.7   # radians each blade starts open by
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= CLOSE + HOLD + FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var color: Color = WardShiftStatus.COLOR
		var shut := minf(_age / CLOSE, 1.0)
		var fade := 1.0 - clampf((_age - CLOSE - HOLD) / FADE, 0.0, 1.0)
		var pivot := -Vector2.from_angle(aim) * 20.0   # the hinge, on his side
		for side in [-1.0, 1.0]:
			var angle: float = aim + side * OPEN * (1.0 - shut)
			var along := Vector2.from_angle(angle)
			var across := along.orthogonal() * 2.5
			var tip := pivot + along * LENGTH
			draw_colored_polygon(PackedVector2Array([pivot + across, tip, pivot - across]), Color(color, fade))
			draw_line(pivot + along * 2.0, pivot + along * LENGTH * 0.6, Color(1, 1, 1, fade), 1.2, true)
		if shut >= 1.0:
			var flash := 1.0 - clampf((_age - CLOSE) / HOLD, 0.0, 1.0)
			draw_circle(pivot + Vector2.from_angle(aim) * LENGTH * 0.85, 6.0 * flash, Color(1, 1, 1, flash))
