class_name BubblerAttack
extends AttackAnimation
## Bubbler's attack: he puffs up, jabs forward, and three small bubbles fizz out of him one
## after another, each popping into droplets on the target. Then he floats back.

const JAB := 24.0
const PUFF := 1.15   # how big he swells as he gathers himself
const TIME := 0.5
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return 0.16 * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, _aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "scale", Vector2.ONE * PUFF, 0.16 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# No hit came: deflate after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(node, "scale", Vector2.ONE, 0.2 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		node.scale = Vector2.ONE * PUFF
	# The jab: forward, deflating as he goes.
	tween.tween_property(node, "position", dir * JAB, 0.08 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "scale", Vector2.ONE, 0.08 * k)
	tween.tween_callback(_bubbles.bind(unit, target, aim))
	tween.tween_property(node, "position", Vector2.ZERO, 0.32 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _bubbles(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := FizzBubbles.new()
	fx.from = -Vector2.from_angle(aim) * 20.0
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## Three small bubbles drifting from `from` to the target in a row, each popping into droplets.
class FizzBubbles extends Node2D:
	const COUNT := 3
	const GAP := 0.06     # seconds between bubbles
	const FLIGHT := 0.1   # seconds each bubble takes to reach the target
	const POP := 0.2      # seconds its droplets last
	const DROPLETS := 6
	var from := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= (COUNT - 1) * GAP + FLIGHT + POP:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var color: Color = BubbleZone.BUBBLE_COLOR
		var normal := from.normalized().orthogonal()
		for i in COUNT:
			var t := _age - i * GAP
			if t < 0.0:
				continue
			var land := normal * (i - 1) * 5.0   # each lands a little apart
			if t < FLIGHT:
				var f := t / FLIGHT
				var at := from.lerp(land, f) + Vector2(0, -6.0 * sin(f * PI))
				draw_arc(at, 3.5, 0.0, TAU, 16, color, 1.5, true)
				draw_circle(at + Vector2(-1.2, -1.2), 0.8, Color(1.0, 0.9, 0.75))
			elif t < FLIGHT + POP:
				var p := (t - FLIGHT) / POP
				var reach := 10.0 * (1.0 - pow(1.0 - p, 2.0))
				for d in DROPLETS:
					var dir := Vector2.from_angle(TAU * d / DROPLETS + i)
					draw_circle(land + dir * reach, 1.8 * (1.0 - p) + 0.6, Color(color, 1.0 - p))
