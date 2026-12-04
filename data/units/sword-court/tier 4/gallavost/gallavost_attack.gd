class_name GallavostAttack
extends AttackAnimation
## Gallavost's attack: a twin spin. She steps in and spins her twinsword in front of her, and
## both ends cut through her target: two white arcs on opposite sides of a ring, turning as
## they fade.

const BACK := 3.0      # pixels she draws back
const REACH := 22.0    # pixels she steps in
const TIME := 0.6
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.16 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.16 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", dir * REACH, 0.1 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# No hit came: step back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		tween.tween_property(unit.melee_motion, "position", dir * REACH, 0.07 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_spin.bind(unit, target, aim))
	tween.tween_interval(0.1 * k)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _spin(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := TwinSpin.new()
	fx.turn = 1.0 if cos(aim) >= 0.0 else -1.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -16)


## The two ends' arcs, opposite each other on a ring, turning as they fade.
class TwinSpin extends Node2D:
	const TIME := 0.25
	const RADIUS := 22.0
	const SWEEP := 1.6
	const TURN_SPEED := 30.0   # radians per second
	var turn := 1.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0 - _age / TIME
		var start := _age * TURN_SPEED * turn
		for end in 2:
			var a0 := start + end * PI
			var a1 := a0 + SWEEP * turn
			draw_arc(Vector2.ZERO, RADIUS, a0, a1, 16, Color(1, 1, 1, alpha), 3.0, true)
			draw_arc(Vector2.ZERO, RADIUS - 3.0, a0, a1, 16, Color(0.94, 0.89, 0.67, alpha * 0.6), 1.2, true)
