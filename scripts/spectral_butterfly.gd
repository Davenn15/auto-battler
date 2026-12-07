class_name SpectralButterfly
extends Node2D
## Neutral Enchanter's butterfly: a pale cyan outline with flapping wings and a fading dot
## trail. It flutters from the caster to an ally, then heals and Shields it on arrival.
## Credit goes to the caster ("Neutral Enchanter" on the meter).

const SPEED := 300.0          # pixels per second
const HIT_DISTANCE := 8.0
const RISE := Vector2(0, -16)   # from a unit's feet to its middle
const COLOR := Color(0.56, 0.91, 0.94)
const BODY_COLOR := Color(0.87, 0.98, 0.99)
const FLAP_SPEED := 26.0     # radians per second
const WOBBLE := 6.0          # pixels of side-to-side flutter
const TRAIL := 7
const TRAIL_SPACING := 0.035   # seconds between trail dots

var caster_id := 0
var ally_id := 0
var credit_id := 0
var heal := 0.0
var shield := 0.0
var shield_duration := 0.0
var _time := 0.0
var _path_position := Vector2.ZERO   # where it is without the flutter
var _trail: Array[Vector2] = []
var _trail_clock := 0.0


static func launch(caster: BattleUnit, ally: BattleUnit, p_heal: float, p_shield: float, p_duration: float) -> void:
	var fly := SpectralButterfly.new()
	fly.caster_id = caster.get_instance_id()
	fly.ally_id = ally.get_instance_id()
	fly.credit_id = caster.get_credit_id()
	fly.heal = p_heal
	fly.shield = p_shield
	fly.shield_duration = p_duration
	fly.z_index = 12
	caster.get_parent().add_child(fly)
	fly._path_position = caster.global_position + RISE
	fly.global_position = fly._path_position


func _physics_process(delta: float) -> void:
	var ally := instance_from_id(ally_id) as BattleUnit
	if ally == null or not ally.alive:
		queue_free()
		return
	_time += delta
	var aim := ally.global_position + RISE
	var to_aim := aim - _path_position
	var step := SPEED * delta
	if to_aim.length() <= maxf(step, HIT_DISTANCE):
		_arrive(ally)
		queue_free()
		return
	var direction := to_aim.normalized()
	_path_position += direction * step
	var side := Vector2(-direction.y, direction.x)
	global_position = _path_position + side * sin(_time * 9.0) * WOBBLE
	_trail_clock += delta
	if _trail_clock >= TRAIL_SPACING:
		_trail_clock = 0.0
		_trail.push_front(global_position)
		if _trail.size() > TRAIL:
			_trail.pop_back()
	queue_redraw()


func _arrive(ally: BattleUnit) -> void:
	ally.heal(heal, credit_id, true, false, EnchanterEffect.SOURCE)
	ally.add_shield(shield, shield_duration, credit_id, false, false, EnchanterEffect.SOURCE)


func _draw() -> void:
	for i in _trail.size():
		var fade := 1.0 - float(i + 1) / float(TRAIL + 1)
		draw_circle(to_local(_trail[i]), 1.0 + 1.5 * fade, Color(COLOR, 0.45 * fade))
	var flap := maxf(absf(cos(_time * FLAP_SPEED)), 0.25)
	for sign_x in [-1.0, 1.0]:
		_wing(Vector2(7.0 * sign_x * flap, -5.0), Vector2(7.0 * flap, 6.0), sign_x * 0.5)
		_wing(Vector2(4.0 * sign_x * flap, 4.0), Vector2(4.0 * flap, 4.0), sign_x * -0.4)
	draw_line(Vector2(0, -5), Vector2(0, 7), BODY_COLOR, 2.0)


## One wing: an ellipse outline at `center` with radii `radii`, tilted by `tilt` radians.
func _wing(center: Vector2, radii: Vector2, tilt: float) -> void:
	var points := PackedVector2Array()
	for i in 17:
		var angle := TAU * i / 16.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y).rotated(tilt))
	draw_polyline(points, COLOR, 1.5, true)
