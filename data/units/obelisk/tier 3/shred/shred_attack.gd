class_name ShredAttack
extends AttackAnimation
## Shred's attack: a saw buzz. It nudges in, and a small spinning saw blade flickers on its
## target, throwing sparks back, then darts back. It attacks three times as often as most
## (three attack timers), so it's short, and each attack in turn bites a little higher or
## lower, one height for each of its three claws.

const NUDGE := 6.0
const TIME := 0.3
const MAX_SHARE := 0.6
const HEIGHTS := [-8.0, 0.0, 8.0]   # where each claw's saw bites, from the target's centre


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", dir * NUDGE, 0.05 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.08 * k)
	tween.tween_property(node, "position", Vector2.ZERO, 0.12 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	# Which claw bites: the next one each attack.
	var claw: int = (int(unit.get_meta(&"shred_claw", -1)) + 1) % HEIGHTS.size()
	unit.set_meta(&"shred_claw", claw)
	var fx := SawBuzz.new()
	fx.back = -Vector2.from_angle(aim)
	fx.life = 0.2 * k + 0.05
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2.from_angle(aim) * -10.0 + Vector2(0, HEIGHTS[claw])


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## The spinning blade, fading at the end, and sparks spraying back toward Shred.
class SawBuzz extends Node2D:
	const TEETH := 6
	const RADIUS := 6.0
	const SPARKS := 4
	var back := Vector2.LEFT   # toward Shred
	var life := 0.25
	var _age := 0.0
	var _seed := randf() * TAU   # looks only, so never CombatRng

	func _process(delta: float) -> void:
		_age += delta
		if _age >= life:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - clampf((_age - life * 0.6) / (life * 0.4), 0.0, 1.0)
		var spin := _seed + _age * 40.0
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 16, Color(ShredFx.LIGHT, fade), 2.0, true)
		for i in TEETH:
			var a := spin + i * TAU / TEETH
			var out := Vector2.from_angle(a)
			var side := out.orthogonal() * 2.0
			draw_colored_polygon(PackedVector2Array([out * RADIUS + side, out * (RADIUS + 4.0), out * RADIUS - side]), Color(ShredFx.COLOR, fade))
		# Sparks: little flecks streaming back and out, each on its own loop.
		var across := back.orthogonal()
		for i in SPARKS:
			var s := fmod(_age * 7.0 + i * 0.25, 1.0)
			var at := back * (4.0 + 14.0 * s) + across * (i - 1.5) * 10.0 * s
			draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color(1.0, 0.86, 0.6, (1.0 - s) * fade))
