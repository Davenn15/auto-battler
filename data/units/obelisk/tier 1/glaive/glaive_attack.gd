class_name GlaiveAttack
extends AttackAnimation
## Glaive's attack: he draws back, then spins a full turn like a top as he lunges in, his
## blade tips leaving a teal circle behind them. The hit lands as the spin finishes, and he
## floats back.

const BACK := 6.0
const LUNGE := 30.0
const TIME := 0.55
const MAX_SHARE := 0.45
const SPIN_SHARE := 0.85   # how much of the turn the wind-up covers; the hit finishes it


func wind_up_time(interval: float) -> float:
	return (0.1 + 0.22) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var spin := _spin_sign(aim)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(node, "position", -dir * BACK, 0.1 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_trail.bind(unit))
	tween.tween_property(node, "position", dir * LUNGE * SPIN_SHARE, 0.22 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", TAU * SPIN_SHARE * spin, 0.22 * k).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# No hit came: finish the turn and settle back (the hit's own tween normally replaces this).
	tween.tween_property(node, "rotation", TAU * spin, 0.05 * k)
	tween.tween_callback(func() -> void: node.rotation = 0.0)
	tween.tween_property(node, "position", Vector2.ZERO, 0.25 * k)


func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var spin := _spin_sign(aim)
	var node := unit.melee_motion
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:   # a hit with no wind-up: a quick whole turn
		_trail(unit)
		node.rotation = 0.0
		tween.tween_property(node, "position", dir * LUNGE, 0.12 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(node, "rotation", TAU * spin, 0.12 * k)
	else:
		tween.tween_property(node, "position", dir * LUNGE, 0.05 * k)
		tween.parallel().tween_property(node, "rotation", TAU * spin, 0.05 * k).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: node.rotation = 0.0)   # a whole turn looks the same as none
	tween.tween_property(node, "position", Vector2.ZERO, 0.28 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Spins toward the target over his top: clockwise when facing right, back the other way when left.
func _spin_sign(aim: float) -> float:
	return -1.0 if cos(aim) < 0.0 else 1.0


func _trail(unit: BattleUnit) -> void:
	var fx := BladeTrail.new()
	fx.motion = unit.melee_motion
	var size := KeepsakeVfx._sprite_size(unit)
	fx.tip = Vector2(size.x * 0.42, -size.y * 0.38)   # the top end of his right-hand blade
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = Vector2.ZERO   # draws in global space


func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## The teal arcs his two blade tips leave as he spins. It follows his body while it turns,
## then fades once he's done.
class BladeTrail extends Node2D:
	const LENGTH := 14    # samples kept per blade
	const LIFE := 0.6     # seconds before it stops following
	const FADE := 0.12    # seconds it takes to fade once he stops turning
	var motion: Node2D
	var tip := Vector2(15, -17)   # one blade end, from his centre at rest; the other is opposite
	var _tips: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var _age := 0.0
	var _still := 0.0     # seconds he hasn't been turning
	var _last_rotation := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if not is_instance_valid(motion) or _age > LIFE:
			_still += delta
		elif absf(motion.rotation - _last_rotation) < 0.001:
			_still += delta
		else:
			_still = 0.0
		if _still >= FADE:
			queue_free()
			return
		if is_instance_valid(motion) and _still == 0.0:
			_last_rotation = motion.rotation
			var center := motion.global_position
			var arm := tip.rotated(motion.global_rotation)
			for i in 2:
				_tips[i].append(center + (arm if i == 0 else -arm))
				if _tips[i].size() > LENGTH:
					_tips[i].remove_at(0)
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _still / FADE
		var color: Color = GlaiveRotor.ROTOR_COLOR
		for trail in _tips:
			for i in range(1, trail.size()):
				var u := float(i) / trail.size()
				draw_line(trail[i - 1], trail[i], Color(color, 0.8 * u * fade), 1.0 + 4.0 * u, true)
				draw_line(trail[i - 1], trail[i], Color(1, 1, 1, 0.6 * u * fade), 1.0, true)
