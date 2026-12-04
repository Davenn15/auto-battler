class_name BalmedeAttack
extends AttackAnimation
## Balmede's attack: she rises up and comes down in a hammer-fist slam on her target as the
## hit lands, and a ring of dust with a couple of cracks spreads at its feet.

const RISE := 18.0     # pixels she rises
const REACH := 24.0    # pixels she moves in
const TIME := 0.58
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.16 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", dir * REACH * 0.6 + Vector2(0, -RISE), 0.16 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slam_down(unit, tween, dir, 0.1 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(node, "position", Vector2.ZERO, 0.32 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_slam_down(unit, tween, dir, 0.06 * k)
	tween.tween_callback(_dust.bind(unit, target))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.32 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Down onto her target, speeding up as she falls.
func _slam_down(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _dust(unit: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := DustRing.new()
	fx.z_index = 0
	var parent := target.get_parent()
	parent.add_child(fx)
	parent.move_child(fx, target.get_index())   # on the ground, just under the target
	fx.global_position = target.global_position + Vector2(0, target.sprite_foot().y)   # at its feet, on the ground line


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## A flattened ring of dust spreading out, with two short cracks.
class DustRing extends Node2D:
	const TIME := 0.32
	const DUST := Color(0.86, 0.82, 0.75)
	const CRACK := Color(0.16, 0.12, 0.1)
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var g := _age / TIME
		var fade := 1.0 - g
		# A ring on the ground: an ellipse, drawn point by point so the line keeps its width.
		var radius := 10.0 + 34.0 * g
		var points := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			points.append(Vector2(cos(a) * radius, sin(a) * radius * 0.32))
		draw_polyline(points, Color(DUST, fade), 3.0, true)
		draw_line(Vector2(-6, 0), Vector2(-20, 6), Color(CRACK, fade), 2.0, true)
		draw_line(Vector2(4, 0), Vector2(16, 8), Color(CRACK, fade), 2.0, true)
