class_name VonCarrowAttack
extends AttackAnimation
## Von Carrow's sabre attack: a rising draw cut. She dips low, steps in, and the cut rises
## across her target from hip to shoulder as the hit lands. (Her pistol shots keep their own
## look: this only dresses her sword attacks.)

const DIP := 6.0       # pixels she dips
const REACH := 28.0    # pixels she steps in
const TIME := 0.65
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.18 + 0.12) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * 2.0 + Vector2(0, DIP), 0.18 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rise_in(unit, tween, dir, 0.12 * k)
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
		_rise_in(unit, tween, dir, 0.07 * k)
	tween.tween_callback(_cut.bind(unit, target, aim))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Up out of the dip and in.
func _rise_in(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH + Vector2(0, -2), time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _cut(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := RisingCut.new()
	fx.side = 1.0 if cos(aim) >= 0.0 else -1.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(-fx.side * 14.0, -18)


## A curved cut sweeping upward from low on her side to high on the far side.
class RisingCut extends Node2D:
	const TIME := 0.2
	const RADIUS := 26.0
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
		var sweep := 2.0 * minf(f * 3.0, 1.0)
		var color := Color(1, 1, 1, 1.0 - f)
		# From below-front (1.0 rad) round to above (-1.0 rad), mirrored when facing left.
		if side > 0.0:
			draw_arc(Vector2.ZERO, RADIUS, 1.0, 1.0 - sweep, 16, color, 3.0, true)
		else:
			draw_arc(Vector2.ZERO, RADIUS, PI - 1.0, PI - 1.0 + sweep, 16, color, 3.0, true)
