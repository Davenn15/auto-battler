class_name LordredAttack
extends AttackAnimation
## Lordred's attack: a lordly sweep. He turns his shoulders back, then into a wide flat sweep
## of the crimson greatsword across his target, and a line of dust kicks up along the ground
## under the hit.

const BACK := 3.0      # pixels he draws back
const REACH := 14.0    # pixels he steps in (the greatsword reaches far)
const TWIST := 0.06    # radians he turns back, then twice that into the sweep
const TIME := 0.65
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.18 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := _side(aim)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.18 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(unit.melee_motion, "rotation", -TWIST * side, 0.18 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sweep_in(unit, tween, dir, side, 0.1 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	_settle(unit, tween, 0.35 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := _side(aim)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_sweep_in(unit, tween, dir, side, 0.07 * k)
	tween.tween_callback(_sweep.bind(unit, target, side))
	tween.tween_interval(0.12 * k)
	_settle(unit, tween, 0.35 * k)


func _sweep_in(unit: BattleUnit, tween: Tween, dir: Vector2, side: float, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(unit.melee_motion, "rotation", TWIST * 1.3 * side, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _settle(unit: BattleUnit, tween: Tween, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "rotation", 0.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _side(aim: float) -> float:
	return 1.0 if cos(aim) >= 0.0 else -1.0


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _sweep(unit: BattleUnit, target: BattleUnit, side: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := LordlySweep.new()
	fx.side = side
	fx.foot = target.sprite_foot().y + 14.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


## The wide flat crimson arc, and the dust kicked up along the ground below it.
class LordlySweep extends Node2D:
	const TIME := 0.4
	const ARC_TIME := 0.3
	const RX := 40.0
	const RY := 11.0
	const CRIMSON := Color(0.91, 0.25, 0.38)
	const PINK := Color(1.0, 0.67, 0.75)
	const DUST := Color(0.75, 0.67, 0.59)
	var side := 1.0
	var foot := 14.0   # the ground line, below this node
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _age < ARC_TIME:
			var a := 1.0 - _age / ARC_TIME
			var sweep := 2.5 * minf(_age / 0.07, 1.0)
			# Round the near side, from behind him to past the target (mirrored facing left).
			var a0 := PI + 0.3 if side > 0.0 else -0.3
			var a1 := a0 + sweep * (1.0 if side > 0.0 else -1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(RX / 22.0, RY / 22.0))
			draw_arc(Vector2.ZERO, 22.0, a0, a1, 24, Color(CRIMSON, a), 9.0, true)
			draw_arc(Vector2.ZERO, 22.0, a0, a1, 24, Color(PINK, a), 3.5, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var d := 1.0 - _age / TIME
		var rise := minf(_age / 0.1, 1.0)
		for k in 9:
			var x := (k - 4) * 9.0
			var h := (8.0 + 6.0 * sin(k * 2.3)) * rise
			draw_set_transform(Vector2(x, foot - h * 0.4), 0.0, Vector2(1.0, maxf(h * 0.5, 0.5) / (4.0 + _age * 12.0)))
			draw_circle(Vector2.ZERO, 4.0 + _age * 12.0, Color(DUST, 0.6 * d))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
