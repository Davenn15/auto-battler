class_name BarrageAttack
extends AttackAnimation
## Barrage's attack: a micro swarm. His top and bottom missile batteries each fire two tiny
## seeking missiles in a quick ripple; they arc out and curve onto the target, and pop one
## after another. They ride his real shot's flight time, so the first lands with the damage.
## His attack sound plays as the first missile lands (see sound_on_impact).
## (His Barrage and Injector missiles keep their own looks.)

const STAGGER := 0.05      # seconds between launches
const BOW := [18.0, 30.0]  # how far each battery's first and second missile arc out
const POP_TIME := 0.25


func sound_on_impact() -> bool:
	return true


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	var sound: AudioStream = unit.data.attack_sound if unit._plays_own_attack_sounds() else null
	if not is_instance_valid(target):
		if sound != null:
			unit.play_sound(sound, Sfx.ATTACK_VOLUME_DB)
		return
	projectile.visible = false   # the swarm is the shot now
	var size := KeepsakeVfx._sprite_size(unit)
	var toward := signf(target.global_position.x - unit.global_position.x)
	if toward == 0.0:
		toward = 1.0
	var swarm := MicroSwarm.new()
	swarm.target = target
	swarm.sound = sound
	swarm.bus = Sfx.team_bus(unit.team)
	swarm.last_target_at = target.global_position + Vector2(0, -10)
	swarm.flight = maxf(projectile.global_position.distance_to(target.global_position) / projectile.speed, 0.12)
	# Launch order: top, bottom, top, bottom.
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		swarm.starts.append(unit.global_position + Vector2(toward * size.x * 0.25, side * size.y * 0.4))
		swarm.sides.append(side)
		swarm.bows.append(BOW[i / 2])
	swarm.z_index = 10
	unit.get_tree().current_scene.add_child(swarm)
	swarm.global_position = Vector2.ZERO   # draws in global space


## The four missiles in flight, each with a short smoke trail, then their pops.
class MicroSwarm extends Node2D:
	const BODY := Color(0.91, 0.93, 0.95)
	const SMOKE := Color(0.6, 0.64, 0.68)
	const TRAIL := 6   # trail puffs per missile
	var target   # untyped: may be freed
	var last_target_at := Vector2.ZERO
	var flight := 0.3
	var starts: Array[Vector2] = []
	var sides: Array[float] = []
	var bows: Array[float] = []
	var sound: AudioStream   # played as the first missile lands; null if it isn't ours to play
	var bus := Sfx.BUS        # his team's sound bus
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if sound != null and _time >= flight:
			Sfx.play(get_tree(), sound, Sfx.ATTACK_VOLUME_DB, 0.06, bus)
			sound = null
		if is_instance_valid(target) and target.is_inside_tree():
			last_target_at = target.global_position + Vector2(0, -10)
		if _time >= 3 * BarrageAttack.STAGGER + flight + BarrageAttack.POP_TIME:
			queue_free()
			return
		queue_redraw()

	## Where missile `i` is at progress `f` (0 to 1): a curve bowing out to its battery's side.
	func _at(i: int, f: float) -> Vector2:
		var a := starts[i]
		var b := last_target_at
		var forward := (b - a).normalized() * minf(a.distance_to(b) * 0.3, 30.0)
		var out := Vector2(0, sides[i] * bows[i])
		var c1 := a + forward + out
		var c2 := b - forward + out * 0.4
		var u := 1.0 - f
		return u * u * u * a + 3.0 * u * u * f * c1 + 3.0 * u * f * f * c2 + f * f * f * b

	func _draw() -> void:
		var cyan: Color = BarrageMissile.COLOR
		for i in starts.size():
			var t := _time - i * BarrageAttack.STAGGER
			if t < 0.0:
				continue
			var f := t / flight
			if f < 1.0:
				for k in range(TRAIL, 0, -1):
					var back := f - k * 0.04
					if back < 0.0:
						continue
					var k_share := float(k) / TRAIL
					var near := k <= 1
					draw_circle(_at(i, back), (1.6 if near else 0.8 + 1.4 * k_share), Color(cyan if near else SMOKE, 0.55 * (1.0 - k_share * 0.8)))
				var head := _at(i, f)
				var dir := (_at(i, minf(f + 0.03, 1.0)) - head).normalized()
				draw_line(head - dir * 3.5, head + dir * 2.0, BODY, 2.2, true)
				draw_line(head + dir * 2.0, head + dir * 4.0, cyan, 2.2, true)
			else:
				var p := (t - flight) / BarrageAttack.POP_TIME
				if p >= 1.0:
					continue
				var at := last_target_at + Vector2((i % 2) * 6.0 - 3.0, (i / 2) * 6.0 - 3.0)
				draw_circle(at, 6.0 * (1.0 - p) + 1.5, Color(1, 1, 1, 1.0 - p))
				draw_arc(at, 3.0 + 9.0 * (1.0 - pow(1.0 - p, 2.0)), 0.0, TAU, 16, Color(cyan, 1.0 - p), 1.5, true)
