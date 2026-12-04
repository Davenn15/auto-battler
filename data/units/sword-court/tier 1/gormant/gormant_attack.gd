class_name GormantAttack
extends AttackAnimation
## Gormant's attack: he squashes down, draws back, lurches in, and a jagged dark red tear
## rips across his target as the hit lands. Then he settles back.

const BACK := 4.0
const LURCH := 30.0
const SQUASH := 1.08   # how wide he squashes as he gathers himself
const TIME := 0.52
const MAX_SHARE := 0.45
const DARK := Color(0.48, 0.08, 0.13)
const EDGE := Color(1.0, 0.69, 0.66)


func wind_up_time(interval: float) -> float:
	return (0.12 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * BACK, 0.12 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "scale", Vector2(SQUASH, 1.0 / SQUASH), 0.12 * k)
	_lurch(unit, tween, dir, k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(node, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_lurch(unit, tween, dir, k * 0.5)
	tween.tween_callback(_tear.bind(unit, target, aim))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The lurch: forward, unsquashing as he goes.
func _lurch(unit: BattleUnit, tween: Tween, dir: Vector2, k: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * LURCH, 0.1 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(unit.melee_motion, "scale", Vector2.ONE, 0.1 * k)


func _tear(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := JaggedTear.new()
	fx.flip = cos(aim) < 0.0   # tears from his side
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -16)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


class JaggedTear extends Node2D:
	const DRAW_TIME := 0.07
	const HOLD := 0.08
	const FADE := 0.16
	const JAG := [0.0, 5.0, -4.0, 6.0, -3.0, 5.0, -5.0, 4.0, 0.0]
	var flip := false
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= HOLD + FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var grow := minf(_age / DRAW_TIME, 1.0)
		var fade := 1.0 - clampf((_age - HOLD) / FADE, 0.0, 1.0)
		var a := Vector2(-19, -24)
		var b := Vector2(19, 24)
		if flip:
			a.x = -a.x
			b.x = -b.x
		var points := _points(a, b, grow)
		draw_polyline(points, Color(GormantAttack.DARK, fade), 4.0)
		draw_polyline(points, Color(GormantAttack.EDGE, fade), 1.5)

	## The zigzag from a toward b, drawn as far as `grow` (0 to 1) of the way.
	func _points(a: Vector2, b: Vector2, grow: float) -> PackedVector2Array:
		var n := JAG.size() - 1
		var normal := (b - a).normalized().orthogonal()
		var points := PackedVector2Array()
		for i in n + 1:
			var u := float(i) / n
			if u > grow:
				points.append(a.lerp(b, grow))   # the tip, still being drawn
				break
			points.append(a.lerp(b, u) + normal * JAG[i])
		return points
