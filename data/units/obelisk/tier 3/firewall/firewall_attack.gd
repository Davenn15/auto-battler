class_name FirewallAttack
extends AttackAnimation
## Firewall's attack: a barrier push. It leans back, then shoves forward, and a glowing pale
## blue wall pane slides out of it into the target, knocking it with a flash before fading.

const BACK := 4.0
const SHOVE := 8.0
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
	tween.tween_property(node, "position", dir * SHOVE, 0.06 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var size := KeepsakeVfx._sprite_size(unit)
	var pane := BarrierPane.new()
	pane.aim = aim
	pane.from = unit.global_position + Vector2.from_angle(aim) * size.x * 0.4
	pane.to = target.global_position - Vector2.from_angle(aim) * 10.0
	pane.half_height = size.y * 0.5
	pane.slide = 0.08 * k
	pane.z_index = 12
	unit.get_tree().current_scene.add_child(pane)
	pane.global_position = Vector2.ZERO   # draws in global space


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## The pane: slides from Firewall to the target, flashes as it strikes, then fades.
class BarrierPane extends Node2D:
	const HOLD := 0.08
	const FADE := 0.25
	const THICK := 3.0
	const BARS := 4   # the slanted lines across it
	var aim := 0.0
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var half_height := 20.0
	var slide := 0.08
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= slide + HOLD + FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var color: Color = FirewallPassive.COLOR
		var light: Color = FirewallPassive.LIGHT
		var s := minf(_age / slide, 1.0)
		var at := from.lerp(to, 1.0 - pow(1.0 - s, 2.0))
		var fade := 1.0 - clampf((_age - slide - HOLD) / FADE, 0.0, 1.0)
		var forward := Vector2.from_angle(aim)
		var across := forward.orthogonal()   # the pane stands across its path
		var corners := PackedVector2Array([
			at - forward * THICK - across * half_height, at + forward * THICK - across * half_height,
			at + forward * THICK + across * half_height, at - forward * THICK + across * half_height])
		draw_colored_polygon(corners, Color(color, 0.35 * fade))
		corners.append(corners[0])
		draw_polyline(corners, Color(light, 0.9 * fade), 1.5, true)
		for i in BARS:
			var y := -half_height + (i + 0.5) * 2.0 * half_height / BARS
			draw_line(at - forward * THICK + across * (y - 3.0), at + forward * THICK + across * (y + 3.0), Color(light, 0.8 * fade), 1.0, true)
		# The flash and a ring where it strikes.
		if s >= 1.0:
			var p := clampf((_age - slide) / (HOLD + FADE), 0.0, 1.0)
			var hit := to + forward * THICK
			draw_circle(hit, 6.0 * (1.0 - p) + 1.0, Color(1, 1, 1, 1.0 - p))
			draw_arc(hit, 5.0 + 14.0 * p, 0.0, TAU, 20, Color(light, 1.0 - p), 2.0, true)
