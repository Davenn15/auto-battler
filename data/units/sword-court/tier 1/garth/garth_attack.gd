class_name GarthAttack
extends AttackAnimation
## Garth's attack: he draws back, shoves in shield first (rings of impact burst off his
## target as the hit lands), follows with a short sword thrust, then steps back.

const BACK := 6.0     # pixels he draws back
const SHOVE := 38.0   # pixels he shoves in
const TIME := 0.47    # the whole move at full length
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.1 + 0.12) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.1 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shove(unit, tween, dir, k)
	# No hit came: step back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.25 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_shove(unit, tween, dir, k * 0.5)
	tween.tween_callback(_impact.bind(unit, target, aim, k))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.25 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _shove(unit: BattleUnit, tween: Tween, dir: Vector2, k: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * SHOVE, 0.12 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The shield's impact rings, and a moment later the thrust.
func _impact(unit: BattleUnit, target: BattleUnit, aim: float, k: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := BashFx.new()
	fx.aim = aim
	fx.thrust_delay = 0.06 * k
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14) - Vector2.from_angle(aim) * 14.0


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


class BashFx extends Node2D:
	const RING_TIME := 0.1
	const THRUST_TIME := 0.12
	var aim := 0.0
	var thrust_delay := 0.06
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= maxf(RING_TIME, thrust_delay + THRUST_TIME):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, aim)
		if _age < RING_TIME:
			var fade := 1.0 - _age / RING_TIME
			for i in 3:
				draw_arc(Vector2.ZERO, 8.0 + i * 5.0 + _age * 40.0, -0.7, 0.7, 10, Color(1, 1, 1, fade), 2.0, true)
		var tt := _age - thrust_delay
		if tt >= 0.0 and tt < THRUST_TIME:
			var f := tt / THRUST_TIME
			var reach := 26.0 * minf(f * 2.0, 1.0)
			draw_line(Vector2(-16, 2), Vector2(-16 + reach, 1), Color(1, 1, 1, 1.0 - f), 3.0, true)
