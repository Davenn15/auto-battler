class_name MerriboldAttack
extends AttackAnimation
## Merribold's attack: he rises and leans back with his greatsword overhead, then comes
## crashing down, and a tall arc chops straight down through his target as the hit lands.

const RISE := 12.0     # pixels he rises
const LEAN := 0.14     # radians he leans back
const REACH := 26.0    # pixels he comes down onto his target
const TIME := 0.72
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.2 + 0.12) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var side := _side(dir)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", dir * 6.0 + Vector2(0, -RISE), 0.2 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", -LEAN * side, 0.2 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_crash_down(unit, tween, dir, side, 0.12 * k)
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
		_crash_down(unit, tween, dir, _side(dir), 0.07 * k)
	tween.tween_callback(_cleave.bind(unit, target, aim))
	_settle(unit, tween, k)


## Down onto his target, speeding up as he falls, tipping forward.
func _crash_down(unit: BattleUnit, tween: Tween, dir: Vector2, side: float, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(unit.melee_motion, "rotation", 0.1 * side, time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _settle(unit: BattleUnit, tween: Tween, k: float) -> void:
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.4 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(unit.melee_motion, "rotation", 0.0, 0.4 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## Which way "back" and "forward" tip: toward his target's side.
func _side(dir: Vector2) -> float:
	return 1.0 if dir.x >= 0.0 else -1.0


func _cleave(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var arc := CleaveArc.new()
	arc.side = 1.0 if cos(aim) >= 0.0 else -1.0
	arc.z_index = 12
	unit.get_tree().current_scene.add_child(arc)
	arc.global_position = target.global_position + Vector2(-arc.side * 22.0, -14)


## A tall arc chopping down from above the target to its feet.
class CleaveArc extends Node2D:
	const TIME := 0.22
	const RADIUS := 34.0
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
		var sweep := 2.6 * minf(f * 2.5, 1.0)
		# From straight up, sweeping over toward the target and down.
		var start := -PI / 2
		if side > 0.0:
			draw_arc(Vector2.ZERO, RADIUS, start, start + sweep, 20, Color(1, 1, 1, 1.0 - f), 4.0, true)
		else:
			draw_arc(Vector2.ZERO, RADIUS, start - sweep, start, 20, Color(1, 1, 1, 1.0 - f), 4.0, true)
