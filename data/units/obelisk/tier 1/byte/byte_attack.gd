class_name ByteAttack
extends AttackAnimation
## Byte's attack: it rocks back, bumps into its target, and two blue pulse rings burst out
## from the hit. Then it floats back.

const BACK := 8.0
const BUMP := 30.0
const TILT := 0.12   # radians it rocks back by
const TIME := 0.5
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return 0.16 * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := -1.0 if cos(aim) < 0.0 else 1.0
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * BACK, 0.16 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", -TILT * side, 0.16 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(node, "position", Vector2.ZERO, 0.2 * k)
	tween.parallel().tween_property(node, "rotation", 0.0, 0.2 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := -1.0 if cos(aim) < 0.0 else 1.0
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", dir * BUMP, 0.08 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", TILT * 0.6 * side, 0.08 * k)
	tween.tween_callback(_pulse.bind(unit, target))
	tween.tween_property(node, "position", Vector2.ZERO, 0.32 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(node, "rotation", 0.0, 0.32 * k)


func _pulse(unit: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := PulseRings.new()
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## A bright flash and two rings spreading out, the second a moment after the first.
class PulseRings extends Node2D:
	const RING_TIME := 0.3
	const GAP := 0.07
	const REACH := 24.0
	const FLASH := 0.06
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= GAP + RING_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _age < FLASH:
			draw_circle(Vector2.ZERO, 8.0, Color(ByteFx.LIGHT, 1.0 - _age / FLASH))
		for i in 2:
			var f := (_age - i * GAP) / RING_TIME
			if f <= 0.0 or f >= 1.0:
				continue
			var radius := 5.0 + REACH * (1.0 - pow(1.0 - f, 2.0))
			var color: Color = ByteFx.LIGHT if i == 1 else ByteFx.COLOR
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(color, 1.0 - f), 3.5 * (1.0 - f) + 1.0, true)
