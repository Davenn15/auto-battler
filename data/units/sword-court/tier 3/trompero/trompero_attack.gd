class_name TromperoAttack
extends AttackAnimation
## Trompero's attack: he swings, the slash's arc appears in front of him, then breaks off and
## flies at his target, growing as it goes and leaving faint afterimages. It rides his real
## shot (so it lands when the damage does) and splits into a flash on the hit.

const COLOR := Color(0.73, 0.47, 1.0)
const CORE := Color(0.96, 0.92, 1.0)
const SWING_TIME := 0.08   # the arc hangs in front of him this long before it flies
const GHOSTS := 3
const GHOST_GAP := 0.035   # seconds between afterimages
const FLASH_TIME := 0.15


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the slash is the shot now
	var slash := FlyingSlash.new()
	slash.shot = projectile
	slash.start = projectile.global_position
	slash.target_pos = target.global_position
	slash.z_index = 10
	unit.get_tree().current_scene.add_child(slash)
	slash.global_position = Vector2.ZERO   # draws in global space
	_lunge(unit, target, interval)


## A small step into the swing and back.
func _lunge(unit: BattleUnit, target: BattleUnit, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var dir := (target.global_position - unit.global_position).normalized().rotated(-unit.global_rotation)
	var k := minf(1.0, interval * 0.4 / 0.35)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", dir * 4.0, 0.06 * k).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.28 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## A crescent: the curve of a sword's swing, bulging toward `heading`.
static func draw_crescent(canvas: CanvasItem, at: Vector2, heading: float, radius: float, alpha: float, width: float) -> void:
	var centre := at - Vector2.from_angle(heading) * radius
	canvas.draw_arc(centre, radius, heading - 1.0, heading + 1.0, 14, Color(COLOR, alpha), width, true)
	canvas.draw_arc(centre - Vector2.from_angle(heading), radius, heading - 0.8, heading + 0.8, 12, Color(CORE, alpha * 0.9), maxf(1.0, width * 0.35), true)


class FlyingSlash extends Node2D:
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var target_pos := Vector2.ZERO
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
		if _landed_at >= 0.0 and _time >= _landed_at + TromperoAttack.FLASH_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var heading := (target_pos - start).angle()
		if _landed_at >= 0.0:
			_flash(_path[-1][1] if not _path.is_empty() else target_pos, heading, (_time - _landed_at) / TromperoAttack.FLASH_TIME)
			return
		if _time < TromperoAttack.SWING_TIME:
			# The swing: the arc sweeping open just in front of him.
			var p := _time / TromperoAttack.SWING_TIME
			var at := start + Vector2.from_angle(heading) * 14.0
			draw_arc(at - Vector2.from_angle(heading) * 16.0, 16.0, heading - 1.6, heading - 1.6 + 2.6 * p, 12, Color(TromperoAttack.COLOR, 0.9), 3.0, true)
			return
		if _path.is_empty():
			return
		var total := maxf(start.distance_to(target_pos), 1.0)
		for k in range(TromperoAttack.GHOSTS, 0, -1):   # afterimages, faintest furthest back
			var i := _index_at(_time - k * TromperoAttack.GHOST_GAP)
			if i >= 0:
				var pos: Vector2 = _path[i][1]
				TromperoAttack.draw_crescent(self, pos, heading, _radius(pos, total), 0.25 - k * 0.06, 2.0)
		var now: Vector2 = _path[-1][1]
		TromperoAttack.draw_crescent(self, now, heading, _radius(now, total), 1.0, 3.5)

	## It grows as it flies.
	func _radius(pos: Vector2, total: float) -> float:
		return 12.0 + 10.0 * clampf(start.distance_to(pos) / total, 0.0, 1.0)

	## Splitting on the hit: two cuts spreading apart.
	func _flash(at: Vector2, heading: float, p: float) -> void:
		draw_set_transform(at, heading)
		var color := Color(TromperoAttack.COLOR, 1.0 - p)
		for s in [-1.0, 1.0]:
			draw_line(Vector2(-4, s * (4 + 10 * p)), Vector2(10 + 8 * p, s * (10 + 14 * p)), color, 2.0, true)

	func _index_at(when: float) -> int:
		var found := -1
		for i in _path.size():
			if _path[i][0] <= when:
				found = i
			else:
				break
		return found
