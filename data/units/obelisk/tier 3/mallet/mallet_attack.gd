class_name MalletAttack
extends AttackAnimation
## Mallet's attack: an overhead smash. It tilts back on the end of its handle, then tips over
## toward the target and brings its head down on it: a white flash, a crimson ring on the
## ground and chips flying. Then it rights itself.

const BACK_TILT := 0.35    # radians it leans back in the wind-up
const SMASH_TILT := 1.2    # radians it tips forward to bring the head down
const PIVOT_DROP := 0.35   # the handle's end sits this share of its height below its centre
const TIME := 0.6
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return 0.14 * _squeeze(interval)


func wind_up(unit: BattleUnit, target: BattleUnit, _aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var side := _side(unit, target)
	var pivot := _pivot(unit)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_method(_tilt.bind(node, pivot), node.rotation, -side * BACK_TILT, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# No hit came: right itself after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_method(_tilt.bind(node, pivot), -side * BACK_TILT, 0.0, 0.2 * k)


func play(unit: BattleUnit, target: BattleUnit, _aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var side := _side(unit, target)
	var pivot := _pivot(unit)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_method(_tilt.bind(node, pivot), node.rotation, side * SMASH_TILT, 0.08 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_smash.bind(unit, target))
	tween.tween_interval(0.05 * k)
	tween.tween_method(_tilt.bind(node, pivot), side * SMASH_TILT, 0.0, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Turns the motion node by `angle` round the end of the handle (not round its centre).
func _tilt(angle: float, node: Node2D, pivot: Vector2) -> void:
	if not is_instance_valid(node):
		return
	node.rotation = angle
	node.position = pivot - pivot.rotated(angle)


## +1 to tip over to the right (the target is to its right), -1 to the left.
func _side(unit: BattleUnit, target: BattleUnit) -> float:
	if not is_instance_valid(target):
		return 1.0
	return -1.0 if target.global_position.x < unit.global_position.x else 1.0


func _pivot(unit: BattleUnit) -> Vector2:
	return Vector2(0, KeepsakeVfx._sprite_size(unit).y * PIVOT_DROP)


func _smash(unit: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := SmashImpact.new()
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## The flash, a flat ring spreading on the ground, and crimson chips flying up and out.
class SmashImpact extends Node2D:
	const TIME := 0.4
	const CHIPS := 6
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var p := _age / TIME
		var grow := 1.0 - pow(1.0 - p, 2.0)
		draw_circle(Vector2.ZERO, 6.0 * (1.0 - p) + 1.0, Color(1, 1, 1, 1.0 - p))
		draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 6.0 + 26.0 * grow, 0.0, TAU, 28, Color(MalletFx.LIGHT, 1.0 - p), 2.5, true)
		draw_set_transform(Vector2.ZERO)
		for i in CHIPS:
			var angle := -PI * (0.15 + 0.7 * i / float(CHIPS - 1))
			var at := Vector2.from_angle(angle) * (8.0 + 18.0 * grow) * Vector2(1.0, 0.8) + Vector2(0, -6.0 * p)
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color(MalletFx.COLOR, 1.0 - p))
