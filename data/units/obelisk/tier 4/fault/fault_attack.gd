class_name FaultAttack
extends AttackAnimation
## Fault's attack: an error spike. The tip of its rod flares, a white line snaps straight to
## the target at once and fades, and when its real shot lands (the damage), a block of pale
## and black pixels flickers on the target like corrupted memory.

const TIP := Vector2(0.44, -0.48)   # the rod's tip, as shares of its sprite size from its centre
const LINE_TIME := 0.22
const CORRUPT_TIME := 0.45


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the spike is the shot now
	var size := KeepsakeVfx._sprite_size(unit)
	var spike := ErrorSpike.new()
	spike.shot = projectile
	spike.tip = (unit.sprite.global_position if unit.sprite != null else unit.global_position) + size * TIP
	spike.hit = target.global_position
	spike.target = target
	spike.z_index = 10
	unit.get_tree().current_scene.add_child(spike)
	spike.global_position = Vector2.ZERO   # draws in global space


## The flare and line, then the corruption once the shot lands.
class ErrorSpike extends Node2D:
	const BLOCK := 7.0
	var shot     # the real projectile; untyped: freed when it hits
	var target   # likewise
	var tip := Vector2.ZERO
	var hit := Vector2.ZERO
	var _landed_at := -1.0
	var _time := 0.0
	var _rng := RandomNumberGenerator.new()   # looks only, never CombatRng

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(target) and target.is_inside_tree():
			hit = target.global_position
		if _landed_at < 0.0:
			if not (is_instance_valid(shot) and shot.is_inside_tree()):
				_landed_at = _time
		elif _time >= _landed_at + FaultAttack.CORRUPT_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var light: Color = SegFx.LIGHT
		# The rod's tip flaring, and the line.
		if _time < 0.15:
			var f := _time / 0.15
			draw_circle(tip, 2.0 + 5.0 * f, Color(1, 1, 1, 1.0 - f))
		if _time < FaultAttack.LINE_TIME:
			var p := _time / FaultAttack.LINE_TIME
			draw_line(tip, hit, Color(1, 1, 1, 1.0 - p), 2.0 * (1.0 - p) + 0.5, true)
		if _landed_at < 0.0:
			return
		# The corruption: a 3x3 block of pixels, a few missing each frame, fading out.
		var p := (_time - _landed_at) / FaultAttack.CORRUPT_TIME
		for k in 9:
			if _rng.randf() < 0.25:
				continue
			var at := hit + Vector2(-12.0 + (k % 3) * 8.0, -12.0 + (k / 3) * 8.0)
			var color := Color(0, 0, 0, 0.7 * (1.0 - p)) if k % 3 == 1 else Color(light, 1.0 - p)
			draw_rect(Rect2(at, Vector2(BLOCK, BLOCK)), color)
