class_name SumptonAttack
extends AttackAnimation
## Sumpton's attack: he lobs a blade from his bag in a high arc. It rides his real shot (so
## it lands when the damage does), comes down point-first, sticks in the target for a
## moment, and kicks up a puff of dust.

const LIFT := 26.0       # how high the arc rises at the middle
const STICK_TIME := 0.3  # how long it stays stuck in
const FADE := 0.1
const DUST_TIME := 0.25


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, interval: float) -> void:
	projectile.visible = false   # the blade is the shot now
	var blade := LobbedBlade.new()
	blade.shot = projectile
	blade.start = projectile.global_position
	blade.target_pos = target.global_position
	blade.z_index = 10
	unit.get_tree().current_scene.add_child(blade)
	blade.global_position = projectile.global_position
	_toss(unit, target, interval)


## A small rock back and forward as he tosses it.
func _toss(unit: BattleUnit, target: BattleUnit, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var side := 1.0 if target.global_position.x >= unit.global_position.x else -1.0
	var k := minf(1.0, interval * 0.4 / 0.35)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "rotation", -0.08 * side, 0.08 * k).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit.melee_motion, "rotation", 0.0, 0.25 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


class LobbedBlade extends Node2D:
	const STEEL := Color(0.84, 0.85, 0.88)
	const GRIP := Color(0.48, 0.35, 0.2)
	const DUST := Color(0.86, 0.82, 0.75)
	var shot   # the real projectile; untyped: freed when it hits
	var start := Vector2.ZERO
	var target_pos := Vector2.ZERO
	var _angle := 0.0
	var _landed := false
	var _age := 0.0   # since it landed
	var _last := Vector2.ZERO

	func _process(delta: float) -> void:
		if not _landed:
			if is_instance_valid(shot) and shot.is_inside_tree():
				var at: Vector2 = shot.global_position
				var total := maxf(start.distance_to(target_pos), 1.0)
				var f := clampf(start.distance_to(at) / total, 0.0, 1.0)
				var pos := at + Vector2(0, -sin(f * PI) * SumptonAttack.LIFT)
				if pos.distance_squared_to(global_position) > 0.01:
					_angle = (pos - global_position).angle()   # point along the arc
				global_position = pos
			else:
				_landed = true   # it hit (or its target died): stick in
		else:
			_age += delta
			if _age >= SumptonAttack.STICK_TIME + SumptonAttack.FADE:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0
		if _landed and _age > SumptonAttack.STICK_TIME:
			alpha = 1.0 - (_age - SumptonAttack.STICK_TIME) / SumptonAttack.FADE
		if _landed and _age < SumptonAttack.DUST_TIME:
			var g := _age / SumptonAttack.DUST_TIME
			for i in 4:
				var a := TAU * i / 4.0
				draw_circle(Vector2(cos(a) * 10.0 * g, 4.0 + sin(a) * 5.0 * g), 2.0 + 3.0 * g, Color(DUST, 0.7 * (1.0 - g)))
		# Point first along its heading: the tip sinks in a little once it's stuck.
		draw_set_transform(Vector2.from_angle(_angle) * (-4.0 if _landed else 0.0), _angle)
		draw_line(Vector2(-1, 0), Vector2(13, 0), Color(STEEL, alpha), 3.0, true)
		draw_line(Vector2(-8, 0), Vector2(-2, 0), Color(GRIP, alpha), 2.6, true)
		draw_line(Vector2(-2, -3), Vector2(-2, 3), Color(GRIP, alpha), 2.0, true)
