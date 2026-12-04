class_name BescardAttack
extends AttackAnimation
## Bescard's attack: he steps in, and one slash from each blade crosses over his target in
## quick succession as the hit lands.

const BACK := 4.0      # pixels he draws back
const REACH := 28.0    # pixels he steps in
const TIME := 0.73
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.16 + 0.12) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.16 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_step_in(unit, tween, dir, 0.12 * k)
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
		_step_in(unit, tween, dir, 0.07 * k)
	tween.tween_callback(_slashes.bind(unit, target, aim, k))
	tween.tween_interval(0.1 * k)   # holds in while the second blade crosses
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _step_in(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _slashes(unit: BattleUnit, target: BattleUnit, aim: float, k: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := TwinSlash.new()
	fx.side = 1.0 if cos(aim) >= 0.0 else -1.0
	fx.second_at = 0.09 * k
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


## Two slashes crossing into an X, the second a moment after the first.
class TwinSlash extends Node2D:
	const SLASH_TIME := 0.2
	var side := 1.0
	var second_at := 0.09
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= second_at + SLASH_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		_slash(_age, Vector2(-side * 16, -18), Vector2(side * 16, 16))
		_slash(_age - second_at, Vector2(-side * 16, 16), Vector2(side * 16, -18))

	func _slash(age: float, from: Vector2, to: Vector2) -> void:
		if age < 0.0 or age >= SLASH_TIME:
			return
		var f := age / SLASH_TIME
		draw_line(from, from.lerp(to, minf(f * 3.0, 1.0)), Color(1, 1, 1, 1.0 - f), 3.0, true)
