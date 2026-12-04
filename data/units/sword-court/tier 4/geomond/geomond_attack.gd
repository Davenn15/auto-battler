class_name GeomondAttack
extends AttackAnimation
## Geomond's attack: a slab smash. He rises, then drops in on his target; glowing magma cracks
## split the ground under it and rock chips fly up.

const RISE := 14.0     # pixels he rises
const LEAN := 6.0      # pixels he drifts toward the target while rising
const REACH := 24.0    # pixels he drops in
const TIME := 0.7
const MAX_SHARE := 0.45


func wind_up_time(interval: float) -> float:
	return (0.2 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", dir * LEAN + Vector2(0, -RISE), 0.2 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_drop(unit, tween, dir, 0.1 * k)
	# No hit came: settle back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_drop(unit, tween, dir, 0.07 * k)
	tween.tween_callback(_smash.bind(unit, target))
	tween.tween_interval(0.12 * k)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.35 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Down and in, fast.
func _drop(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH + Vector2(0, 2), time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _smash(unit: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := SlabSmash.new()
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, target.sprite_foot().y)   # on the ground at its feet


## Magma cracks spreading out flat along the ground, a hot glow at their heart, and rock chips
## thrown up and falling.
class SlabSmash extends Node2D:
	const TIME := 0.5
	const GROW := 0.08
	const MAGMA := Color(1.0, 0.45, 0.1)
	const HOT := Color(1.0, 0.82, 0.47)
	const ROCK := Color(0.42, 0.36, 0.32)
	var _age := 0.0
	var _cracks: Array = []   # each a PackedVector2Array, at full length
	var _chips: Array = []    # [velocity]

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for k in 5:
			var angle := k * TAU / 5.0 + rng.randf_range(-0.3, 0.3)
			var at := Vector2.ZERO
			var points := PackedVector2Array([at])
			for s in 4:
				var a := angle + rng.randf_range(-0.4, 0.4)
				at += Vector2(cos(a) * 9.0, sin(a) * 3.5)   # flattened: the ground in perspective
				points.append(at)
			_cracks.append(points)
		for k in 6:
			_chips.append(Vector2(rng.randf_range(-45.0, 45.0), rng.randf_range(-100.0, -60.0)))

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0 if _age < TIME * 0.6 else 1.0 - (_age - TIME * 0.6) / (TIME * 0.4)
		var grow := minf(_age / GROW, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 7.0, Color(HOT, 0.7 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for points: PackedVector2Array in _cracks:
			var shown := PackedVector2Array()
			for i in points.size():
				shown.append(points[i] * grow)
			draw_polyline(shown, Color(MAGMA, alpha), 2.0)
			draw_polyline(shown, Color(HOT, alpha * 0.8), 0.8)
		if _age < 0.4:
			for v: Vector2 in _chips:
				var at := v * _age + Vector2(0, 200.0 * _age * _age)
				draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color(ROCK, alpha))
