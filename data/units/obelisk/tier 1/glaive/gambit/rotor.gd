class_name GlaiveRotor
extends Node2D
## One of Glaive's energy rotors: a blade circling him for the rest of combat, damaging each
## enemy it sweeps through (each enemy at most once per lap). It follows Glaive around and
## vanishes if he dies. Its speed comes from his RotorStatus (faster during a speed-up, when
## its trail also grows longer and brighter); its damage and A1's Shield from the Gambit.

var caster: BattleUnit
var status: RotorStatus
var gambit: RotorGambit
var radius: float            # pixels from his centre to the blade's middle
var blade_half: float        # half the blade's length, in pixels
var angle := 0.0
var _last_hit := {}          # enemy instance id -> time (seconds) of its last hit
var _time := 0.0


func _physics_process(delta: float) -> void:
	# Gone with him if he dies or leaves the board (the board is cleared between rounds).
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		queue_free()
		return
	_time += delta
	var laps := gambit.laps_per_second * (status.speed() if status != null else 1.0)
	angle = wrapf(angle + TAU * laps * delta, 0.0, TAU)
	global_position = caster.global_position
	var lap := 1.0 / laps
	var blade := Vector2.from_angle(angle)
	for node in get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or not enemy.alive or enemy.team == caster.team or not enemy.is_targetable():
			continue
		var id := enemy.get_instance_id()
		if _time - float(_last_hit.get(id, -INF)) < lap * 0.9:
			continue
		# Hit if the enemy is within reach of any point along the blade.
		var offset := enemy.global_position - caster.global_position
		var along := clampf(offset.dot(blade), radius - blade_half, radius + blade_half)
		if offset.distance_to(blade * along) <= HIT_WIDTH:
			_last_hit[id] = _time
			_hit(enemy)


func _hit(enemy: BattleUnit) -> void:
	var credit := caster.get_credit_id()   # before the hit, in case it changes anything
	BattleUnit.gambit_hit_next(caster, enemy)   # can be Parried (Counterspell)
	var dealt := enemy.take_damage(gambit.hit_damage(caster), 0, gambit.damage_type, false, caster)
	BattleUnit.gambit_damage_dealt(caster, enemy, dealt)   # Gambit damage (see BattleUnit)
	get_tree().call_group("damage_tracker", "record_damage", credit, dealt, true, self)
	var shield := gambit.hit_shield(caster)   # A1
	if dealt > 0.0 and shield > 0.0 and caster.alive:
		caster.add_shield(shield, gambit.shield_duration, caster.get_instance_id(), false, true, self)


func _process(_delta: float) -> void:
	queue_redraw()


## A glowing blade at the end of a faint arm, with a short fading trail behind it (longer
## and brighter while sped up).
func _draw() -> void:
	var fade := 1.0
	var boosted := status != null and status.boosted()
	var steps := 12 if boosted else 6
	var brightness := 0.6 if boosted else 0.35
	for i in steps:
		var a := angle - i * 0.12
		var trail := Vector2.from_angle(a)
		var alpha := (1.0 - float(i) / steps) * brightness * fade
		draw_line(trail * (radius - blade_half), trail * (radius + blade_half), Color(ROTOR_COLOR, alpha), 6.0, true)
	var dir := Vector2.from_angle(angle)
	draw_line(Vector2.ZERO, dir * (radius - blade_half), Color(ROTOR_COLOR, 0.15 * fade), 1.5, true)
	draw_line(dir * (radius - blade_half), dir * (radius + blade_half), Color(ROTOR_COLOR, 0.95 * fade), 5.0, true)
	draw_line(dir * (radius - blade_half), dir * (radius + blade_half), Color(1, 1, 1, 0.85 * fade), 1.5, true)


const HIT_WIDTH := 16.0   # how close to the blade an enemy's centre must be to be hit
const ROTOR_COLOR := Color(0.2, 0.85, 0.8)   # Glaive's teal: his rotors, saw spin and text
