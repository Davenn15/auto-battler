class_name FyddAndFainAttack
extends AttackAnimation
## Fydd and Fain's attack. Together (ranged): they tip forward, and two blade arcs fly out
## one after the other, one from each of them, riding their real shot (the first lands when
## the damage does) and crossing on the target. Apart after The Feud (melee): each steps in
## and a single blade arc sweeps across the target.

const LAG := 0.08         # seconds the second arc trails the first
const LOWER := 26.0       # how far below the first the second sets off (the one underneath)
const TIP := 0.12         # radians they tip forward
const REACH := 24.0       # pixels each steps in, apart
const TIME := 0.6
const MAX_SHARE := 0.45


## Together: the two arcs, and the pair tipping forward and back.
func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the arcs are the shot now
	var swipes := TagTeamSwipes.new()
	swipes.shot = projectile
	swipes.z_index = 10
	unit.get_tree().current_scene.add_child(swipes)
	swipes.global_position = Vector2.ZERO   # draws in global space
	swipes.start = projectile.global_position
	if unit.melee_motion == null:
		return
	var side := 1.0 if target.global_position.x >= unit.global_position.x else -1.0
	var k := minf(1.0, interval * MAX_SHARE / 0.5)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "rotation", TIP * side, 0.08 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "rotation", 0.0, 0.35 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Apart, as melee: a short step in before the hit.
func wind_up_time(interval: float) -> float:
	return (0.14 + 0.1) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * 4.0, 0.14 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_step_in(unit, tween, dir, 0.1 * k)
	# No hit came: step back after a moment (the hit's own tween normally replaces this).
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_step_in(unit, tween, dir, 0.06 * k)
	tween.tween_callback(_melee_arc.bind(unit, target, aim))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _step_in(unit: BattleUnit, tween: Tween, dir: Vector2, time: float) -> void:
	tween.tween_property(unit.melee_motion, "position", dir * REACH, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _melee_arc(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var arc := MeleeArc.new()
	arc.aim = aim
	arc.z_index = 12
	unit.get_tree().current_scene.add_child(arc)
	arc.global_position = target.global_position + Vector2(0, -14) - Vector2.from_angle(aim) * 8.0


## A blade arc: a short curve opening toward where it's heading. `bend` flips which way.
static func draw_blade_arc(canvas: CanvasItem, at: Vector2, heading: float, bend: float, alpha: float) -> void:
	var from := heading - 1.1 * bend
	canvas.draw_arc(at - Vector2.from_angle(heading) * 6.0, 12.0, from, from + 2.1 * bend, 12, Color(1, 1, 1, alpha), 2.5, true)


## The two arcs in flight. The first rides the shot; the second replays the shot's path
## LAG seconds behind, starting lower down (from the one underneath) and closing in.
class TagTeamSwipes extends Node2D:
	const FADE := 0.15
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var _time := 0.0
	var _path: Array = []   # [time, global position] samples of the shot
	var _landed_at := -1.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				_path.append([_time, shot.global_position])
			else:
				_landed_at = _time   # it hit (or its target died)
		if _landed_at >= 0.0 and _time >= _landed_at + FyddAndFainAttack.LAG + FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _path.is_empty():
			return
		var total: float = maxf(start.distance_to(_path[-1][1]), 1.0)
		# The first arc: where the shot is (or where it landed, fading).
		var alpha := 1.0 if _landed_at < 0.0 else 1.0 - (_time - _landed_at) / FADE
		if alpha > 0.0:
			FyddAndFainAttack.draw_blade_arc(self, _path[-1][1], _heading_at(_path.size() - 1), 1.0, alpha)
		# The second: where the shot was LAG ago, plus a drop that closes as it flies.
		var i := _index_at(_time - FyddAndFainAttack.LAG)
		if i < 0:
			return
		var pos: Vector2 = _path[i][1]
		var f := clampf(start.distance_to(pos) / total, 0.0, 1.0)
		var alpha2 := 1.0
		if _landed_at >= 0.0 and _time - FyddAndFainAttack.LAG >= _landed_at:
			alpha2 = 1.0 - (_time - FyddAndFainAttack.LAG - _landed_at) / FADE
		if alpha2 > 0.0:
			FyddAndFainAttack.draw_blade_arc(self, pos + Vector2(0, FyddAndFainAttack.LOWER * (1.0 - f)), _heading_at(i), -1.0, alpha2)

	## The latest sample at or before `when` (-1 if none yet).
	func _index_at(when: float) -> int:
		var found := -1
		for i in _path.size():
			if _path[i][0] <= when:
				found = i
			else:
				break
		return found

	func _heading_at(i: int) -> float:
		var to: Vector2 = _path[i][1]
		var from: Vector2 = _path[maxi(i - 1, 0)][1] if i > 0 else start
		return (to - from).angle() if to.distance_squared_to(from) > 0.01 else 0.0


## Apart: one blade arc sweeping across the target.
class MeleeArc extends Node2D:
	const TIME := 0.18
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		FyddAndFainAttack.draw_blade_arc(self, Vector2.ZERO, aim, 1.0, 1.0 - _age / TIME)
