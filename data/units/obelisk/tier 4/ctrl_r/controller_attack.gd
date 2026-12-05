class_name ControllerAttack
extends AttackAnimation
## Controller's attack: a drone jab. A little orange-red drone darts out from its shoulder to
## the target, zaps it with crackling lightning and a flash, then flies home.

const OUT_TIME := 0.08     # the dart out (the zap lands as it arrives)
const ZAP_TIME := 0.14
const BACK_TIME := 0.22
const TIME := 0.45
const MAX_SHARE := 0.6


func play(unit: BattleUnit, target: BattleUnit, _aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var k := minf(1.0, interval * MAX_SHARE / TIME)
	var size := KeepsakeVfx._sprite_size(unit)
	var toward := signf(target.global_position.x - unit.global_position.x)
	if toward == 0.0:
		toward = 1.0
	var jab := DroneJab.new()
	jab.unit = unit
	jab.target = target
	jab.home_offset = Vector2(toward * size.x * 0.25, -size.y * 0.35)   # its shoulder, toward the target
	jab.out_time = OUT_TIME * k
	jab.zap_time = ZAP_TIME * k
	jab.back_time = BACK_TIME * k
	jab._home = unit.global_position + jab.home_offset   # in case either goes before its first frame
	jab._hit = target.global_position + Vector2(0, -4)
	jab._hover = jab._hit + (jab._home - jab._hit).normalized() * 18.0 + Vector2(0, -8)
	jab.z_index = 12
	unit.get_tree().current_scene.add_child(jab)
	jab.global_position = Vector2.ZERO   # draws in global space


## The drone: out, zapping, then home. It follows both units if they move.
class DroneJab extends Node2D:
	const SEGMENTS := 5
	var unit     # untyped: may be freed
	var target   # likewise
	var home_offset := Vector2.ZERO
	var out_time := 0.08
	var zap_time := 0.14
	var back_time := 0.22
	var _home := Vector2.ZERO
	var _hover := Vector2.ZERO   # where it hangs while zapping: just short of the target
	var _hit := Vector2.ZERO
	var _age := 0.0
	var _rng := RandomNumberGenerator.new()   # looks only, never CombatRng

	func _process(delta: float) -> void:
		_age += delta
		if _age >= out_time + zap_time + back_time:
			queue_free()
			return
		if is_instance_valid(unit) and unit.is_inside_tree():
			_home = unit.global_position + home_offset
		if is_instance_valid(target) and target.is_inside_tree():
			_hit = target.global_position + Vector2(0, -4)
			_hover = _hit + (_home - _hit).normalized() * 18.0 + Vector2(0, -8)
		queue_redraw()

	func _draw() -> void:
		var color: Color = CtrlDrones.COLOR
		var light: Color = CtrlDrones.LIGHT
		var at: Vector2
		if _age < out_time:
			at = _home.lerp(_hover, smoothstep(0.0, 1.0, _age / out_time))
		elif _age < out_time + zap_time:
			at = _hover
			var z := (_age - out_time) / zap_time
			# The zap: a jagged bolt re-drawn every frame, and a flash on the target.
			var points := PackedVector2Array([at])
			var normal := (_hit - at).normalized().orthogonal()
			for i in range(1, SEGMENTS):
				points.append(at.lerp(_hit, float(i) / SEGMENTS) + normal * _rng.randf_range(-3.0, 3.0))
			points.append(_hit)
			draw_polyline(points, Color(light, 1.0 - z * 0.5), 1.5, true)
			draw_circle(_hit, 5.0 * (1.0 - z) + 1.0, Color(1, 1, 1, 1.0 - z))
		else:
			at = _hover.lerp(_home, smoothstep(0.0, 1.0, (_age - out_time - zap_time) / back_time))
		# The drone: an orange body with a white eye and a flickering rotor.
		draw_circle(at, 4.0, color)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color.WHITE)
		var blur := sin(_age * 60.0) * 1.0
		draw_line(at + Vector2(-6, -4 + blur), at + Vector2(6, -4 - blur), Color(light, 0.8), 1.0, true)
