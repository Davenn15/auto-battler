class_name ReplicatorAttack
extends AttackAnimation
## Replicator's attack: a cube burst. A spray of tiny tumbling green cubes fans out from it
## and closes in on the target, the first landing with its real shot (timed from the shot's
## flight), then a flash and a scatter of cubes where they hit.

const CUBES := 7
const STAGGER := 0.025   # seconds between cubes leaving
const SPREAD := 9.0      # how far apart the cubes fan, mid-flight
const POP_TIME := 0.3


func play_ranged(unit: BattleUnit, target: BattleUnit, projectile: Projectile, _interval: float) -> void:
	if not is_instance_valid(target):
		return
	projectile.visible = false   # the cubes are the shot now
	var size := KeepsakeVfx._sprite_size(unit)
	var toward := signf(target.global_position.x - unit.global_position.x)
	if toward == 0.0:
		toward = 1.0
	var burst := CubeBurst.new()
	burst.target = target
	burst.start = unit.global_position + Vector2(toward * size.x * 0.3, 0)
	burst.last_target_at = target.global_position
	burst.flight = maxf(projectile.global_position.distance_to(target.global_position) / projectile.speed, 0.1)
	burst.z_index = 10
	unit.get_tree().current_scene.add_child(burst)
	burst.global_position = Vector2.ZERO   # draws in global space


## The cubes in flight, then the pop.
class CubeBurst extends Node2D:
	var target   # untyped: may be freed
	var start := Vector2.ZERO
	var last_target_at := Vector2.ZERO
	var flight := 0.2
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(target) and target.is_inside_tree():
			last_target_at = target.global_position
		if _time >= (ReplicatorAttack.CUBES - 1) * ReplicatorAttack.STAGGER + flight + ReplicatorAttack.POP_TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var deep: Color = Replicator.COLOR
		var light: Color = Replicator.LIGHT
		var path := last_target_at - start
		var side := path.normalized().orthogonal()
		for i in ReplicatorAttack.CUBES:
			var f := (_time - i * ReplicatorAttack.STAGGER) / flight
			if f <= 0.0 or f >= 1.0:
				continue
			# Fanned out across the path mid-flight, all meeting on the target.
			var at := start + path * f + side * (i - (ReplicatorAttack.CUBES - 1) / 2.0) * ReplicatorAttack.SPREAD * sin(PI * f)
			draw_set_transform(at, f * 6.0 + i, Vector2.ONE)
			draw_rect(Rect2(-2, -2, 4, 4), light if i % 2 == 0 else deep)
		draw_set_transform(Vector2.ZERO)
		# The pop as the first cube lands: a flash and cubes scattering out.
		var p := (_time - flight) / ReplicatorAttack.POP_TIME
		if p <= 0.0 or p >= 1.0:
			return
		draw_circle(last_target_at, 5.0 * (1.0 - p) + 1.0, Color(1, 1, 1, 1.0 - p))
		for k in 8:
			var at := last_target_at + Vector2.from_angle(k * TAU / 8.0) * (6.0 + 14.0 * p)
			var s := 3.0 * (1.0 - p) + 1.0
			draw_rect(Rect2(at - Vector2(s, s) / 2.0, Vector2(s, s)), Color(light, 1.0 - p))
