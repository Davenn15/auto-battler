class_name VereAttack
extends AttackAnimation
## Vere's attack: a cloak swirl. She twirls in on her target, and a spiral of starlight like
## the swirls on her cloak winds in around it, closing into a small star.

const BACK := 2.0      # pixels she draws back
const REACH := 30.0    # pixels she twirls in
const TIME := 0.6
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.14 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * BACK, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_twirl_in(unit, tween, dir, 0.1 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	_settle(unit, tween, 0.35 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_twirl_in(unit, tween, dir, 0.07 * k)
	tween.tween_callback(_swirl.bind(unit, target))
	tween.tween_interval(0.1 * k)
	_settle(unit, tween, 0.35 * k)


## In, turning once round (her width flips through and back).
func _twirl_in(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	var motion := unit.melee_motion
	tween.tween_property(motion, "position", dir * REACH, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(func(f: float) -> void:
		if is_instance_valid(motion):
			motion.scale.x = cos(f * TAU), 0.0, 1.0, time)


func _settle(unit: BattleUnit, tween: Tween, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "scale", Vector2.ONE, minf(time, 0.05))


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _swirl(unit: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := StarSwirl.new()
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -16)


## A spiral of starlight winding in and closing, then a small star at its heart.
class StarSwirl extends Node2D:
	const CLOSE := 0.22
	const TIME := 0.34
	const RADIUS := 26.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0 if _age < CLOSE else 1.0 - (_age - CLOSE) / (TIME - CLOSE)
		var p := minf(_age / CLOSE, 1.0)
		var points := PackedVector2Array()
		for s in 41:
			var u := s / 40.0
			var a := u * TAU * 1.5 + _age * 10.0
			var r := RADIUS * (1.0 - u) * (1.0 - p * 0.7) + 2.0
			points.append(Vector2(cos(a) * r, sin(a) * r * 0.7))
		draw_polyline(points, Color(VereStarFx.COLOR, alpha), 2.0, true)
		if _age > CLOSE * 0.6:
			var size := 6.0 * alpha
			var star := PackedVector2Array()
			for k in 8:
				var a := k * PI / 4.0
				star.append(Vector2.from_angle(a) * (size if k % 2 == 0 else size * 0.25))
			draw_colored_polygon(star, Color(1, 1, 1, alpha))
			draw_circle(Vector2.ZERO, size * 0.6, Color(VereStarFx.COLOR, 0.4 * alpha))
