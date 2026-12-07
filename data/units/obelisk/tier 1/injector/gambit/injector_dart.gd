class_name InjectorDart
extends Node2D
## One of Injector's darts: a glowing violet bolt that sets off sideways and curves round
## onto its enemy, trailing flickering 0s and 1s. On arrival it deals its damage (Gambit
## damage, so Injector's passive infects) and, with A1, Silences. If its enemy dies first,
## it fizzles where the enemy was. Keeps flying if Injector dies.

const SPEED := 330.0          # pixels/sec
const TURN_START := 2.5       # how hard it steers at first...
const TURN_GROWTH := 14.0     # ...and how much harder each second, so it always arrives
const HIT_RADIUS := 12.0
const TRAIL_LENGTH := 7
const LIFETIME := 3.0

var shooter   # untyped: may be freed while it's in the air
var credit_id := 0
var team := 0
var target   # untyped: may be freed
var damage := 0.0
var damage_type := 0
var wrack_level := 0
var silence_time := 0.0
var delay := 0.0
var _velocity := Vector2.ZERO
var _last_target_pos := Vector2.ZERO
var _age := 0.0
var _trail: Array[Vector2] = []
var _flicker := 0.0


## `side` (-1 or 1) is which way it bows out before curving in.
func setup(p_shooter: BattleUnit, p_target: BattleUnit, p_damage: float, p_type: int, p_wrack: int,
		p_silence: float, side: float, p_delay: float) -> void:
	shooter = p_shooter
	credit_id = p_shooter.get_credit_id()
	team = p_shooter.team
	target = p_target
	damage = p_damage
	damage_type = p_type
	wrack_level = p_wrack
	silence_time = p_silence
	delay = p_delay
	_last_target_pos = p_target.global_position
	var aim := (p_target.global_position - p_shooter.global_position).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.UP
	_velocity = aim.rotated(side * deg_to_rad(70.0)) * SPEED
	z_index = 12
	visible = false


func _physics_process(delta: float) -> void:
	if delay > 0.0:
		delay -= delta
		return
	visible = true
	_age += delta
	if is_instance_valid(target) and target.alive:
		_last_target_pos = target.global_position
	var to_target := _last_target_pos - global_position
	var desired := to_target.normalized() * SPEED
	var turn := TURN_START + TURN_GROWTH * _age
	_velocity = _velocity.lerp(desired, minf(turn * delta, 1.0)).normalized() * SPEED
	var step := _velocity * delta
	if to_target.length() <= HIT_RADIUS + step.length():
		_arrive()
		return
	global_position += step
	if _age > LIFETIME:
		queue_free()


func _arrive() -> void:
	if is_instance_valid(target) and target.alive:
		var unit: BattleUnit = target
		var caster := shooter as BattleUnit if is_instance_valid(shooter) else null
		BattleUnit.gambit_hit_next(caster, unit)   # can be Parried (Counterspell)
		var dealt := unit.take_damage(damage, wrack_level, damage_type, false, caster)
		BattleUnit.gambit_damage_dealt(caster, unit, dealt)
		get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, self)
		if silence_time > 0.0 and dealt > 0.0 and unit.alive:
			Silence.apply(unit, silence_time, caster)
			if caster != null:
				for status in caster.statuses.duplicate():
					status.on_control_applied(caster, unit)
		if KeepsakeVfx.enabled():
			_spawn_burst(get_parent(), unit.global_position)
	queue_free()


## A little burst of 0s and 1s where a dart lands.
static func _spawn_burst(parent: Node, at: Vector2) -> void:
	var burst := DartBurst.new()
	burst.z_index = 12
	parent.add_child(burst)
	burst.global_position = at


func _process(delta: float) -> void:
	if visible:
		_trail.push_front(global_position)
		if _trail.size() > TRAIL_LENGTH:
			_trail.pop_back()
	_flicker += delta
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var font := ThemeDB.fallback_font
	var tick := int(_flicker * 10.0)
	for i in range(1, _trail.size()):
		var fade := 1.0 - float(i) / TRAIL_LENGTH
		var glyph := "1" if (i + tick) % 2 == 0 else "0"
		draw_string(font, to_local(_trail[i]) + Vector2(-2.5, 3.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
				Color(VirusDosePassive.LIGHT, 0.85 * fade))
	var dir := _velocity.normalized()
	var side := dir.orthogonal()
	# A soft glow, then the bright arrowhead.
	var glow := PackedVector2Array()
	for k in 12:
		var a := TAU * k / 12.0
		glow.append(dir * cos(a) * 9.0 + side * sin(a) * 4.0)
	draw_colored_polygon(glow, Color(VirusDosePassive.COLOR, 0.4))
	draw_colored_polygon(PackedVector2Array([dir * 7.0, -dir * 5.0 + side * 3.0, -dir * 5.0 - side * 3.0]), VirusDosePassive.LIGHT)
	draw_circle(dir * 6.0, 1.4, Color.WHITE)


## 0s and 1s scattering outward from a hit, fading.
class DartBurst extends Node2D:
	const TIME := 0.4
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _age / TIME
		var font := ThemeDB.fallback_font
		for i in 6:
			var at := Vector2.from_angle(i * 1.05 + 0.3) * (4.0 + 18.0 * t)
			draw_string(font, at + Vector2(-2.5, 3.0), "1" if i % 2 == 0 else "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
					Color(VirusDosePassive.LIGHT, 1.0 - t))
		draw_arc(Vector2.ZERO, 6.0 + 10.0 * t, 0.0, TAU, 20, Color(VirusDosePassive.COLOR, 0.8 * (1.0 - t)), 1.5, true)
