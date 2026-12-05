class_name FurnaceAttack
extends AttackAnimation
## Furnace's attack: a double lash. One of the black cables on its top (the one on the
## target's side) lashes out twice in quick succession, first bowing high, then low. A wave
## rolls along it as it shoots out, and each time its tip cracks on the target with a white
## starburst and pink sparks before it whips back.

const BLACK := Color("212121")   # its cables, from its sprite
const EDGE := Color("4a4a4a")    # a faint edge so the cable reads on a dark board
const OUT_TIME := 0.12           # each lash out to the target
const BACK_TIME := 0.06          # each whip back
const CRACK_TIME := 0.2
const BOWS := [-16.0, 14.0]      # each lash's bow: the first high, the second low
const CRACK_DROP := [-4.0, 6.0]  # where on the target each one cracks
const TIME := 0.56
const MAX_SHARE := 0.6


func play(unit: BattleUnit, target: BattleUnit, _aim: float, interval: float, _color: Color, _wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var k := minf(1.0, interval * MAX_SHARE / TIME)
	var size := KeepsakeVfx._sprite_size(unit)
	var side := signf(target.global_position.x - unit.global_position.x)
	if side == 0.0:
		side = 1.0
	var lash := DoubleLash.new()
	lash.unit = unit
	lash.target = target
	lash.root_offset = Vector2(side * size.x * 0.38, -size.y * 0.45)   # the top cable on that side
	lash.out_time = OUT_TIME * k
	lash.back_time = BACK_TIME * k
	lash.crack_time = CRACK_TIME * k
	lash.root = unit.global_position + lash.root_offset
	lash.hit = target.global_position + Vector2(0, -6)
	lash.z_index = 12
	unit.get_tree().current_scene.add_child(lash)
	lash.global_position = Vector2.ZERO   # draws in global space


## The two lashes, each out, crack and back, the second starting as the first is back.
class DoubleLash extends Node2D:
	const POINTS := 24
	var unit     # untyped: may be freed
	var target   # likewise
	var root_offset := Vector2.ZERO
	var root := Vector2.ZERO
	var hit := Vector2.ZERO
	var out_time := 0.12
	var back_time := 0.06
	var crack_time := 0.2
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= out_time + back_time + out_time + crack_time:
			queue_free()
			return
		if is_instance_valid(unit) and unit.is_inside_tree():
			root = unit.global_position + root_offset
		if is_instance_valid(target) and target.is_inside_tree():
			hit = target.global_position + Vector2(0, -6)
		queue_redraw()

	## The cable from its root to `end`, pushed sideways by `offset(u)` along its length
	## (u from 0 at the root to 1 at the tip).
	func _cable(end: Vector2, offset: Callable) -> void:
		var along := end - root
		var normal := along.normalized().orthogonal() if along.length() > 0.01 else Vector2.UP
		var points := PackedVector2Array()
		for i in POINTS + 1:
			var u := float(i) / POINTS
			points.append(root + along * u + normal * float(offset.call(u)))
		draw_polyline(points, FurnaceAttack.EDGE, 4.5, true)
		draw_polyline(points, FurnaceAttack.BLACK, 3.0, true)

	## The crack at `at`, `p` of the way through (0 to 1): a white starburst, a flash, sparks.
	func _crack(at: Vector2, p: float) -> void:
		if p < 0.0 or p >= 1.0:
			return
		var white := Color(1, 1, 1, 1.0 - p)
		for i in 4:
			var dir := Vector2.from_angle(i * PI / 2.0 + 0.6)
			draw_line(at + dir * (3.0 + 4.0 * p), at + dir * (8.0 + 10.0 * p), white, 2.0, true)
		draw_circle(at, 4.0 * (1.0 - p) + 1.0, white)
		for i in 4:
			var spark := at + Vector2.from_angle(-PI * (0.2 + 0.6 * i / 3.0)) * (5.0 + 12.0 * p)
			draw_rect(Rect2(spark - Vector2.ONE, Vector2(2.5, 2.5)), Color(FurnacePassive.COLOR, 1.0 - p))

	func _draw() -> void:
		var cycle := out_time + back_time
		for n in 2:
			var bow: float = FurnaceAttack.BOWS[n]
			var t := _age - n * cycle
			if t < 0.0:
				continue
			if t < out_time:
				# Out: it reaches the target a little early, with a wave rolling down to its tip.
				var q := t / out_time
				var end := root.lerp(hit, minf(1.0, q * 1.4))
				_cable(end, func(u: float) -> float:
					return bow * 0.5 * sin(PI * u) + bow * exp(-pow((u - q) * 5.0, 2.0)) * sin(u * 14.0))
			elif t < cycle:
				# Back: whipping home, still bowed a little.
				var q := (t - out_time) / back_time
				_cable(hit.lerp(root, q), func(u: float) -> float:
					return bow * 0.4 * sin(PI * u))
			_crack(hit + Vector2(0, FurnaceAttack.CRACK_DROP[n]), (t - out_time) / crack_time)
