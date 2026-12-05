class_name MotherChipAttack
extends AttackAnimation
## Mother-Chip's attack: a code packet. Her shot is drawn as a flickering violet square with a
## pale core, trailing a stream of bit pixels, and when it lands (the damage) it glitches
## apart on the target as a flickering block of pixels. (With her B path her attacks are a
## beam instead, and this never plays.)

const TRAIL := 6          # bit pixels behind the packet
const TRAIL_GAP := 0.025  # seconds between them
const GLITCH_TIME := 0.4


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the packet is the shot now
	var packet := CodePacket.new()
	packet.shot = projectile
	packet.target = target
	packet.at = projectile.global_position
	packet.hit = target.global_position
	packet.z_index = 10
	unit.get_tree().current_scene.add_child(packet)
	packet.global_position = Vector2.ZERO   # draws in global space


## The packet riding the real shot, then the glitch once it lands.
class CodePacket extends Node2D:
	const BLOCK := 6.0
	var shot     # the real projectile; untyped: freed when it hits
	var target   # likewise
	var at := Vector2.ZERO
	var hit := Vector2.ZERO
	var _trail: Array[Vector2] = []
	var _since_trail := 0.0
	var _landed_at := -1.0
	var _age := 0.0
	var _rng := RandomNumberGenerator.new()   # looks only, never CombatRng

	func _process(delta: float) -> void:
		_age += delta
		if is_instance_valid(target) and target.is_inside_tree():
			hit = target.global_position
		if _landed_at < 0.0:
			if is_instance_valid(shot) and shot.is_inside_tree():
				at = shot.global_position
				_since_trail += delta
				if _since_trail >= MotherChipAttack.TRAIL_GAP:
					_since_trail = 0.0
					_trail.push_front(at)
					if _trail.size() > MotherChipAttack.TRAIL:
						_trail.pop_back()
			else:
				_landed_at = _age
		elif _age >= _landed_at + MotherChipAttack.GLITCH_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var color: Color = ChipPassive.COLOR
		var light: Color = ChipPassive.LIGHT
		if _landed_at < 0.0:
			# The trail: bit pixels jittering side to side, fading behind it.
			for i in _trail.size():
				var side := 2.0 if i % 2 == 0 else -2.0
				var p: Vector2 = _trail[i] + Vector2(side, 0).rotated((at - _trail[i]).angle() + PI / 2.0) * 0.5
				draw_rect(Rect2(p - Vector2.ONE, Vector2(2, 2)), Color(light, 0.8 - i * 0.12))
			# The packet: a flickering square and its pale core.
			var s := 5.0 + sin(_age * 60.0)
			draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), color)
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), light)
			return
		# The glitch: a 3x3 block of pixels jittering, a few missing each frame, fading out.
		var p := (_age - _landed_at) / MotherChipAttack.GLITCH_TIME
		for k in 9:
			if _rng.randf() < 0.3:
				continue
			var cell := hit + Vector2(-10.0 + (k % 3) * 7.0 + _rng.randf_range(-2.0, 2.0), -14.0 + (k / 3) * 7.0)
			var c := Color(0.08, 0.04, 0.16, 0.7 * (1.0 - p)) if k % 3 == 1 else Color(light, 1.0 - p)
			draw_rect(Rect2(cell, Vector2(BLOCK, BLOCK)), c)
