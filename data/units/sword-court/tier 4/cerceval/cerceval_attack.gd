class_name CercevalAttack
extends AttackAnimation
## Cerceval's attack: a volley of three pale pink barbed thorns. At range, the first rides
## his real shot (so it lands when the damage does) and the other two follow its path a beat
## apart; each sticks in for a moment. As melee (B's shorter range), he steps in and the
## three thorns prick into his target one after another. (Barbed Frenzy's blades keep their
## own look.)

const LAG := 0.06          # seconds between thorns
const SPREAD := 4.0        # pixels the second and third sit off the first's line
const STICK_TIME := 0.22
const FADE := 0.08
const REACH := 22.0        # pixels he steps in, as melee
const TIME := 0.55
const MAX_SHARE := 0.45


func play_ranged(unit: BattleUnit, _target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	projectile.visible = false   # the thorns are the shot now
	var volley := ThornVolley.new()
	volley.shot = projectile
	volley.start = projectile.global_position
	volley.z_index = 10
	unit.get_tree().current_scene.add_child(volley)
	volley.global_position = Vector2.ZERO   # draws in global space


func wind_up_time(interval: float) -> float:
	return (0.12 + 0.08) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * 3.0, 0.12 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", dir * REACH, 0.08 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
		tween.tween_property(unit.melee_motion, "position", dir * REACH, 0.06 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_pricks.bind(unit, target, aim))
	tween.tween_interval(LAG * 2.0)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.3 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


func _pricks(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := StuckThorns.new()
	fx.aim = aim
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -14)


## One barbed thorn, point first along `heading`.
static func draw_thorn(canvas: CanvasItem, at: Vector2, heading: float, alpha: float) -> void:
	canvas.draw_set_transform(at, heading)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(-5, -2), Vector2(-5, 2)]), Color(CercevalFx.COLOR, alpha))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, -1.2), Vector2(-2.5, -4), Vector2(-1.6, -0.8)]), Color(CercevalFx.DEEP, alpha))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-2.5, 1.2), Vector2(-5, 4), Vector2(-4, 0.8)]), Color(CercevalFx.DEEP, alpha))
	canvas.draw_set_transform(Vector2.ZERO, 0.0)


## The three thorns in flight: each replays the shot's path, the next LAG later.
class ThornVolley extends Node2D:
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
		if _landed_at >= 0.0 and _time >= _landed_at + 2.0 * CercevalAttack.LAG + CercevalAttack.STICK_TIME + CercevalAttack.FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _path.is_empty():
			return
		var end: Vector2 = _path[-1][1]
		var heading := (end - start).angle()
		var side := Vector2.from_angle(heading).orthogonal()
		for n in 3:
			var when := _time - n * CercevalAttack.LAG
			var offset: Vector2 = side * CercevalAttack.SPREAD * [0.0, -1.0, 1.0][n]
			if _landed_at >= 0.0 and when >= _landed_at:
				var stuck := when - _landed_at   # stuck in, then fading
				var alpha := 1.0
				if stuck > CercevalAttack.STICK_TIME:
					alpha = 1.0 - (stuck - CercevalAttack.STICK_TIME) / CercevalAttack.FADE
				if alpha > 0.0:
					CercevalAttack.draw_thorn(self, end + offset - Vector2.from_angle(heading) * 5.0, heading, alpha)
				continue
			var i := _index_at(when)
			if i >= 0:
				CercevalAttack.draw_thorn(self, _path[i][1] + offset, heading, 1.0)

	func _index_at(when: float) -> int:
		var found := -1
		for i in _path.size():
			if _path[i][0] <= when:
				found = i
			else:
				break
		return found


## Melee: three thorns pricking in one after another, sticking a moment, then fading.
class StuckThorns extends Node2D:
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= 2.0 * CercevalAttack.LAG + CercevalAttack.STICK_TIME + CercevalAttack.FADE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var side := Vector2.from_angle(aim).orthogonal()
		for n in 3:
			var stuck := _age - n * CercevalAttack.LAG
			if stuck < 0.0:
				continue
			var alpha := 1.0
			if stuck > CercevalAttack.STICK_TIME:
				alpha = 1.0 - (stuck - CercevalAttack.STICK_TIME) / CercevalAttack.FADE
			if alpha > 0.0:
				var at: Vector2 = side * 6.0 * [0.0, -1.0, 1.0][n] - Vector2.from_angle(aim) * (5.0 + 4.0 * maxf(0.0, 1.0 - stuck / 0.04))
				CercevalAttack.draw_thorn(self, at, aim, alpha)
