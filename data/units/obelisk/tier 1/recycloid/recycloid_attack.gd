class_name RecycloidAttack
extends AttackAnimation
## Recycloid's attack: it kicks back and spits a wobbling blob of green sludge (riding its
## real shot, so it lands when the damage does) that trails droplets. On the hit it splats:
## the blob squashes flat, droplets spray out and a few drips run down.

const KICK := 4.0
const SPLAT_TIME := 0.45
const DARK := Color(0.18, 0.62, 0.25)


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the blob is the shot now
	var blob := SludgeBlob.new()
	blob.shot = projectile
	blob.z_index = 10
	unit.get_tree().current_scene.add_child(blob)
	blob.global_position = Vector2.ZERO   # draws in global space
	_kick(unit, target, interval)


## A small recoil away from the target.
func _kick(unit: BattleUnit, target: BattleUnit, interval: float) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null or not is_instance_valid(target):
		return
	var k := minf(1.0, interval * 0.45 / 0.25)
	var dir := (target.global_position - unit.global_position).normalized().rotated(-unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * KICK, 0.05 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.2 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The blob in flight, then its splat.
class SludgeBlob extends Node2D:
	const TAIL := 4   # droplets trailing behind
	var shot   # the real projectile; untyped: freed when it hits
	var _trail: Array = []   # flight positions, newest last
	var _landed_at := -1.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				_trail.append(shot.global_position)
				if _trail.size() > TAIL * 3:
					_trail.pop_front()
			else:
				_landed_at = _time   # it hit (or its target died)
		elif _time >= _landed_at + RecycloidAttack.SPLAT_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _trail.is_empty():
			return
		var head: Vector2 = _trail[-1]
		var green: Color = VacuumChannel.VACUUM_COLOR
		var dark: Color = RecycloidAttack.DARK
		if _landed_at < 0.0:
			# Droplets behind it, every third sample, shrinking.
			for i in TAIL:
				var at := _trail.size() - 1 - (i + 1) * 3
				if at < 0:
					break
				draw_circle(_trail[at] + Vector2(0, 1.5 if i % 2 == 0 else -1.0), 2.4 - i * 0.45, Color(green, 0.65 - i * 0.13))
			var wobble := 1.0 + 0.25 * sin(_time * 30.0)
			draw_set_transform(head, 0.0, Vector2(wobble, 1.0 / wobble))
			draw_circle(Vector2.ZERO, 5.0, dark)
			draw_circle(Vector2(-1.2, -1.2), 2.6, green)
			draw_set_transform(Vector2.ZERO)
			return
		var p := (_time - _landed_at) / RecycloidAttack.SPLAT_TIME
		var ease_out := 1.0 - pow(1.0 - p, 2.0)
		var fade := 1.0 - p
		# The blob squashing flat against the target.
		draw_set_transform(head, 0.0, Vector2(1.0 + 0.5 * ease_out, 1.0 - 0.4 * ease_out))
		draw_circle(Vector2.ZERO, 7.0, Color(dark, fade))
		draw_set_transform(Vector2.ZERO)
		# Droplets spraying out and falling.
		for i in 6:
			var dir := Vector2.from_angle(TAU * i / 6.0 + 0.4)
			draw_circle(head + dir * (5.0 + 14.0 * ease_out) + Vector2(0, 12.0 * p * p), 2.0 * fade + 0.5, Color(green, fade))
		# Drips running down.
		for i in 3:
			var x := (i - 1) * 4.5
			draw_rect(Rect2(head + Vector2(x - 1.0, 4.0), Vector2(2.0, 3.0 + 9.0 * ease_out)), Color(green, 0.8 * fade))
