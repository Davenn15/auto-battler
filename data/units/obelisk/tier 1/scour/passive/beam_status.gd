class_name BeamStatus
extends Status
## Scour's attack: a continuous beam instead of shots. It ticks in the Beam keyword's
## rhythm (Beam.TICKS_PER_ATTACK ticks per attack interval, each a slice of a normal attack,
## so over one attack interval it deals one attack's damage), each tick rolling Wrack on
## its own. When the beam swaps targets it calibrates (Beam.retarget_time) before it deals
## damage. Like every Beam, its damage ramps up the longer it stays on one target
## (Beam.ramp_bonus), and the ramp starts over on a new one.
##
## Things that happen once per attack (Charge from attacking and being hit, "on attack"
## and "on hit" effects, item hit effects, the damage number) are gathered and happen once
## per attack's worth of beam, so items don't trigger ten times as often. Vampirism heals
## from each tick's damage, which comes to the same total.
##
## Scour's upgrades tune its ramp (see BeamBoostPassive). Any unit can have one: Laser
## Optics turns a unit's attack into this.
##
## A Beam (see Beam): each frame it reads the unit's Beam settings for more range, faster
## delivery, Ramp Speed and Max Ramp, charge-up, and extra ricochets.

## Unused: every Beam now retargets by the keyword's rule (Beam.retarget_time). Kept so
## older resources that still set it load.
var retarget_delay: float
## Cutting (A): more Ramp Speed and Max Ramp for this Beam, on top of every Beam's own
## (Beam.RAMP_SPEED, MAX_RAMP). Added to its Beam settings (modify_beam).
var damage_ramp_per_second := 0.0   # 0.075 = +7.5% more per second
var max_damage_ramp := 0.0          # 0.25 = +25% more Max Ramp
## A1: Wrack chance grows the same way.
var wrack_ramp_per_second := 0.0    # 0.1 = +10% Wrack chance per second
var max_wrack_ramp := 0.0

var _target = null          # untyped: may be freed
var _charging := 0.0        # seconds left before the beam deals damage
var _firing_time := 0.0     # seconds of sustained fire on the current target
var _maxed := false         # reached Max Ramp on this target already (Beam.reached_max_ramp)
## What the ramp adds to its damage right now (0.3 = +30%; see Beam.ramp_bonus). The Focus
## Beam Gambit sets this on its helper copies itself.
var ramp_now := 0.0
var _tick_left := 0.0
var _progress := 0.0        # share of an attack delivered since the last full one
var _dealt := 0.0           # damage dealt since the last full attack
var _best_wrack := 0        # highest Wrack level since the last full attack
var _visual: BeamLine = null
## Seconds since the last tick (for visuals that pulse with it, like Mother-Chip's Chips).
var pulse_age := 99.0
var _range_given := 0   # Beam range bonus currently added to the unit's attack range
var _ricochet_lines := Beam.RicochetLines.new()
var _fan_lines := Beam.FanLines.new()   # extra Beams (Beam's hero Ascension)
## The hum that plays while the beam fires (not while it charges or is idle).
var _hum := Sfx.Loop.new(Sfx.BEAM_LOOP, BEAM_HUM_GROUP, BEAM_HUM_MAX)
const BEAM_HUM_GROUP := &"sfx_beam_hum"
## Most Beam hums playing at once, across both armies. Each is on its own note (BeamTone)
## and they share one hum's loudness (Sfx.Loop.share_volume), so together they make a chord.
const BEAM_HUM_MAX := 5

## The note its hum plays (an index into BeamTone.NOTES): its passive's set note, or
## BeamTone.ANY for a random free one (a Beam the unit was given later).
var note: int = BeamTone.ANY
## True for a Beam the unit didn't start with (Laser Optics): drawn in the unit's accent
## colour (UnitAccent) rather than its own.
var granted := false
var _tuned := false   # its hum's note has been settled


func _init(p_retarget_delay: float) -> void:
	retarget_delay = p_retarget_delay


## A Beam with a set note takes it as soon as it's on the unit (at the start of combat),
## so Beams given later, which pick a free note when they first hum, see it's taken.
func on_applied(_unit: BattleUnit) -> void:
	if note >= 0:
		_tune()


func _tune() -> void:
	_tuned = true
	_hum.pitch_scale = BeamTone.pitch(BeamTone.claim(self, note))
	_hum.share_volume = true


func on_removed(unit: BattleUnit) -> void:
	_hum.stop()
	if is_instance_valid(_visual):
		_visual.queue_free()
	_ricochet_lines.clear()
	if is_instance_valid(unit):
		unit.attack_range -= _range_given
	_range_given = 0
	_fan_lines.clear()


func blocks_attacks(_unit: BattleUnit) -> bool:
	return true   # the beam is its only attack


## Cutting: its extra Ramp Speed and Max Ramp, for the unit's attack Beam.
func modify_beam(_unit: BattleUnit, settings: Beam.Settings) -> void:
	if settings.kind == Beam.Kind.ATTACK:
		settings.ramp_speed += damage_ramp_per_second
		settings.max_ramp += max_damage_ramp


func tick(unit: BattleUnit, delta: float) -> void:
	# The beam is the only attack: keep the normal attack from ever firing.
	unit._attack_timer = maxf(unit._attack_timer, 1.0)
	pulse_age += delta
	var beam := Beam.settings(unit, Beam.Kind.ATTACK)
	if beam.range_bonus != _range_given:   # the Beam's reach is the unit's attack range
		unit.attack_range += beam.range_bonus - _range_given
		_range_given = beam.range_bonus
	var enemy = unit.target
	if not _can_fire(unit, enemy):
		_show(unit, null, false)
		_ricochet_lines.clear()
		_fan_lines.clear()
		return
	if enemy != _target:
		_flush(unit)
		_target = enemy
		_charging = Beam.retarget_time(unit.get_attack_cooldown())
		_firing_time = 0.0
		_maxed = false
		ramp_now = 0.0
		_tick_left = 0.0
	if _charging > 0.0:
		_charging -= delta * beam.charge_up_speed
		_show(unit, enemy, false)
		_ricochet_lines.clear()
		_fan_lines.clear()
		return
	_show(unit, enemy, true)
	_firing_time += delta
	ramp_now = Beam.ramp_bonus(beam, _firing_time)
	if is_instance_valid(_visual):
		_visual.ramp = ramp_now
	_tick_left -= delta
	var ricochets: Array = []
	if beam.extra_ricochets > 0:
		ricochets = Beam.ricochet_targets(unit, enemy, beam.extra_ricochets, beam.ricochet_range, [enemy])
	_ricochet_lines.show(enemy, ricochets, shown_color(unit))
	var extras: Array = []
	if beam.extra_beams > 0:
		extras = Beam.extra_beam_targets(unit, enemy, beam.extra_beams, unit.attack_range, [enemy] + ricochets)
	_fan_lines.show(unit, extras, shown_color(unit))
	if not _maxed and Beam.at_max_ramp(beam, ramp_now):
		_maxed = true
		Beam.reached_max_ramp(unit, [enemy] + ricochets + extras)
	while _tick_left <= 0.0 and _alive(enemy):
		_tick_left += Beam.tick_interval(unit.get_attack_cooldown())
		var share := Beam.tick_share(beam)
		_fire_tick(unit, enemy, share)
		Beam.notify_tick(unit, enemy)
		if not ricochets.is_empty():
			_dealt += Beam.hit_ricochets(unit, ricochets, Beam.tick_damage(unit, share) * (1.0 + ramp_now) * beam.ricochet_share)
		if not extras.is_empty():
			_dealt += Beam.hit_ricochets(unit, extras, Beam.tick_damage(unit, share) * (1.0 + ramp_now) * beam.extra_beam_share)
			_fan_lines.pulse()
		pulse_age = 0.0
		if is_instance_valid(_visual):
			_visual.pulse()
		_ricochet_lines.pulse()
	if not _alive(enemy):
		_flush(unit)


## The beam is the unit's attack, so whatever would stop an attack stops it (see
## BattleUnit.can_attack_now): stuns, casting, moving, an invalid or out-of-range target...
func _can_fire(unit: BattleUnit, enemy) -> bool:
	return _alive(enemy) and unit.can_attack_now(enemy, self)


func _fire_tick(unit: BattleUnit, enemy: BattleUnit, share: float) -> void:
	var chance := unit.get_stat(Stats.Stat.WRACK_CHANCE)
	for status in unit.statuses:
		chance = status.modify_wrack_chance(unit, enemy, chance)
	chance += minf(wrack_ramp_per_second * _firing_time, max_wrack_ramp)
	var wrack_level := Stats.roll_wrack(chance)
	var base := Stats.attack_damage(unit.get_stat(Stats.Stat.MIGHT))
	for status in unit.statuses.duplicate():
		base = status.modify_outgoing_damage(unit, base)
	base *= 1.0 + ramp_now
	base *= damage_multiplier(unit, enemy)
	var hit := base * share * Stats.wrack_multiplier(wrack_level, unit.get_wrack_damage_against(enemy))
	var dealt := enemy.take_damage(hit, wrack_level, unit.get_attack_damage_type(), unit.ignores_wards(), unit, false)
	unit.get_tree().call_group("damage_tracker", "record_damage", unit.get_credit_id(), dealt, true, self if source_name != "" else unit.attack_source())
	enemy.add_running_damage("beam_%d" % unit.get_instance_id(), dealt, Stats.damage_color(unit.get_attack_damage_type(), wrack_level), wrack_level)
	if from_gambit:   # a Gambit's beam (Focus Beam): Gambit damage
		BattleUnit.gambit_damage_dealt(unit, enemy, dealt)
	_dealt += dealt
	_best_wrack = maxi(_best_wrack, wrack_level)
	_progress += share
	if _progress >= 1.0 / maxf(proc_rate(unit), 0.01) or not enemy.alive:
		_flush(unit)


## Hooks for beams built on this one (Beam). Scour leaves them as they are.
## Multiplies each tick's damage.
func damage_multiplier(_unit: BattleUnit, _enemy: BattleUnit) -> float:
	return 1.0

func is_attack_beam() -> bool:
	return true

## How often once-per-attack effects trigger: 1 = once per attack's worth of beam,
## 1.3 = 30% more often.
func proc_rate(_unit: BattleUnit) -> float:
	return 1.0

## The beam's own colour on screen (Beams built on this one have theirs).
func beam_color(unit: BattleUnit) -> Color:
	return BattleUnit.team_color(unit.team).lightened(0.25)


## The colour it's drawn in: the unit's accent colour for a Beam it was given, else its own.
func shown_color(unit: BattleUnit) -> Color:
	return UnitAccent.of(unit.data) if granted else beam_color(unit)


## A Beam given to `unit` after the fact (it didn't come with one): an attack Beam in the
## unit's accent colour, humming on a free note. Adds it and returns it.
static func grant(unit: BattleUnit) -> BeamStatus:
	var beam := BeamStatus.new(0.0)
	beam.granted = true
	unit.add_status(beam)
	return beam


## One attack's worth of beam has landed (or the beam stopped): everything that happens
## once per attack, using the damage gathered since the last time.
func _flush(unit: BattleUnit) -> void:
	if _progress <= 0.0:
		return
	var enemy = _target
	var dealt := _dealt
	var wrack := _best_wrack
	_progress = 0.0
	_dealt = 0.0
	_best_wrack = 0
	var effects: Array[HitEffect] = []
	Beam.flushing = true   # on_attack here is the Beam's attack's worth, not a tick
	for status in unit.statuses.duplicate():
		var effect: HitEffect = status.get_hit_effect(unit)
		if effect != null:
			effects.append(effect)
		status.on_attack(unit)
	Beam.flushing = false
	effects = unit.repeat_hit_effects(effects)
	if not is_instance_valid(enemy):
		return
	if dealt > 0.0:
		unit.gain_charge_from_attack(dealt, enemy)
		enemy.gain_charge_from_hit(dealt)
	enemy.notify_attacked(unit, dealt)
	unit.notify_attack_hit(enemy, dealt)
	BattleUnit.run_hit_effects(effects, enemy, dealt, wrack)


func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive


## The beam on screen: thin and flickering while it charges, solid while it fires.
func _show(unit: BattleUnit, enemy, firing: bool) -> void:
	if not _tuned:
		_tune()   # a Beam it was given: a free note, now that the set ones are taken
	_hum.set_playing(unit, enemy != null and firing and not unit.previewing)
	if not KeepsakeVfx.enabled():
		return
	if enemy == null:
		if is_instance_valid(_visual):
			_visual.visible = false
		return
	if not is_instance_valid(_visual):
		_visual = BeamLine.new()
		_visual.owner_unit = unit
		_visual.z_index = 9
		unit.get_tree().current_scene.add_child(_visual)
	_visual.visible = true
	_visual.target = enemy
	_visual.firing = firing
	_visual.color = shown_color(unit)


## Draws the beam between its unit and target, every frame.
class BeamLine extends Node2D:
	var owner_unit: BattleUnit
	var target = null
	var firing := false
	var color := Color.WHITE
	var time := 0.0
	## The Beam's ramp right now (0.5 = +50%): it draws thicker and brighter as it ramps.
	var ramp := 0.0
	## Where on the owner's sprite the beam starts, in the sprite's own pixels from its
	## centre (e.g. Column's portals). Null = the default spot just above the unit.
	var sprite_point = null
	var _pulses: Array = []   # seconds since each recent tick's pulse set off
	## Sparks spraying back off the target while the beam fires: {"pos" (from the hit
	## point, so they follow a moving target), "vel", "age", "life"}.
	var _sparks: Array = []
	var _spark_in := 0.0

	## How it's drawn: a plain attack Beam; Focus Beam's laser sight (thin and hot, a reticle
	## on its main target); Shield Beam's soft swaying bow with a ring round the ally.
	enum Style { NORMAL, FOCUS, SHIELD }
	var style := Style.NORMAL
	## Focus Beam: draw its reticle on this line's target (only its main target's line).
	var reticle := false

	const TARGET_RISE := Vector2(0, -12)   # from a unit's feet to its middle
	const RETICLE_RADIUS := 15.0
	const RETICLE_DASHES := 4
	const RETICLE_SPIN := 3.0      # radians a second
	const RING_RADIUS := 15.0
	const RING_PULSE := 5.0        # radians a second
	const SHIELD_BOW := 7.0        # pixels the bow bends at most, mid-beam
	const SHIELD_SWAY := 2.2       # how fast it sways, radians a second
	const PATH_POINTS := 16        # segments a bowed beam is drawn with
	const RAMP_GROW := 0.8         # at full heat the beam is this much wider (0.8 = 80%)
	const RAMP_DRAWN_MAX := 1.0    # the ramp at which it looks fully heated (+100%)
	const SPARK_EVERY := 0.035     # seconds between new sparks
	const SPARK_SPREAD := 0.9      # radians either side of straight back up the beam
	const SPARK_SPEED := Vector2(80.0, 150.0)   # pixels a second, lowest and highest
	const SPARK_LIFE := Vector2(0.18, 0.3)    # seconds
	const SPARK_DRAG := 3.0        # how fast they slow down

	## A tick: a bright bead travels down the beam and flares where it lands.
	func pulse() -> void:
		_pulses.append(0.0)

	func _process(delta: float) -> void:
		if not is_instance_valid(owner_unit) or not owner_unit.alive:
			queue_free()
			return
		time += delta
		for i in _pulses.size():
			_pulses[i] += delta
		_pulses = _pulses.filter(func(age): return age < Beam.PULSE_TRAVEL + Beam.PULSE_FLARE)
		_update_sparks(delta)
		queue_redraw()

	## Ages the sparks, and while firing at a target sends new ones back up the beam.
	func _update_sparks(delta: float) -> void:
		for spark in _sparks:
			spark["age"] += delta
			spark["vel"] *= maxf(1.0 - SPARK_DRAG * delta, 0.0)
			spark["pos"] += spark["vel"] * delta
		_sparks = _sparks.filter(func(s): return s["age"] < s["life"])
		if not firing or not is_instance_valid(target) or style == Style.SHIELD:
			return   # a Shield Beam feeds an ally: no sparks flying off it
		var ends := _ends()
		var back: Vector2 = (ends[0] - ends[1]).normalized()
		if back == Vector2.ZERO:
			return
		_spark_in -= delta
		while _spark_in <= 0.0:
			_spark_in += SPARK_EVERY
			var dir := back.rotated(randf_range(-SPARK_SPREAD, SPARK_SPREAD))
			_sparks.append({"pos": Vector2.ZERO, "vel": dir * randf_range(SPARK_SPEED.x, SPARK_SPEED.y),
					"age": 0.0, "life": randf_range(SPARK_LIFE.x, SPARK_LIFE.y)})

	## [start, end] of the beam in this node's space. Converted into this node's own space:
	## the scene it sits in may be moved or turned (the random battle scene's root is
	## offset), so world points can't be drawn directly.
	func _ends() -> Array:
		var from_world := owner_unit.global_position + Vector2(0, -10).rotated(owner_unit.global_rotation)
		if sprite_point != null and is_instance_valid(owner_unit.sprite):
			from_world = owner_unit.sprite.to_global(sprite_point)
		# The line stops at the target's sprite as drawn, not its centre.
		return [to_local(from_world), to_local(SpriteEdge.edge_point(target, from_world))]

	## The point `t` of the way along the beam (0 = its start): straight, or for a Shield
	## Beam on its swaying bow.
	func _point(from: Vector2, to: Vector2, t: float) -> Vector2:
		var at := from.lerp(to, t)
		if style != Style.SHIELD:
			return at
		var side := (to - from).orthogonal().normalized()
		return at + side * sin(PI * t) * SHIELD_BOW * sin(time * SHIELD_SWAY)

	func _path(from: Vector2, to: Vector2) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in PATH_POINTS + 1:
			points.append(_point(from, to, float(i) / PATH_POINTS))
		return points

	## Where the target's body is, in this node's space (its sprite's middle, roughly).
	func _target_middle() -> Vector2:
		return to_local(target.global_position + TARGET_RISE)

	## Focus Beam: a turning reticle on its target, with four fixed ticks.
	func _draw_reticle() -> void:
		var at := _target_middle()
		var turn := time * RETICLE_SPIN
		for i in RETICLE_DASHES:
			var start := turn + TAU * i / RETICLE_DASHES
			draw_arc(at, RETICLE_RADIUS, start, start + TAU / RETICLE_DASHES * 0.6, 6, color, 1.5, true)
		for i in 4:
			var dir := Vector2.RIGHT.rotated(PI * 0.5 * i)
			draw_line(at + dir * (RETICLE_RADIUS + 2.0), at + dir * (RETICLE_RADIUS + 7.0), color, 1.5, true)

	## Shield Beam: a softly pulsing ring round the ally.
	func _draw_ring() -> void:
		var beat := 0.5 + 0.5 * sin(time * RING_PULSE)
		draw_arc(_target_middle(), RING_RADIUS + 2.0 * beat, 0.0, TAU, 32, Color(color, 0.4 + 0.45 * beat), 1.5, true)

	func _draw() -> void:
		if not is_instance_valid(target) or not is_instance_valid(owner_unit):
			return
		var ends := _ends()
		var from: Vector2 = ends[0]
		var to: Vector2 = ends[1]
		if firing:
			# Steady and a little dim between ticks; each tick's pulse runs down it. The
			# more it has ramped, the thicker and brighter it burns.
			var heat := clampf(ramp, 0.0, RAMP_DRAWN_MAX) / RAMP_DRAWN_MAX
			var grow := 1.0 + RAMP_GROW * heat
			match style:
				Style.FOCUS:   # a thin, hot laser sight
					draw_line(from, to, Color(color, 0.25 + 0.15 * heat), 5.0 * grow, true)
					draw_line(from, to, Color(color.lightened(0.6), 0.95), 1.5 * grow, true)
					draw_circle(to, 2.5 * grow, Color(1, 1, 1, 0.9))
					if reticle:
						_draw_reticle()
				Style.SHIELD:   # a soft, gently swaying bow, and a ring round the ally
					var path := _path(from, to)
					draw_polyline(path, Color(color, 0.15 + 0.1 * heat), 10.0 * grow, true)
					draw_polyline(path, Color(color, 0.8), 2.5 * grow, true)
					_draw_ring()
				_:
					draw_line(from, to, Color(color, 0.18 + 0.17 * heat), 7.0 * grow, true)
					draw_line(from, to, Color(color, 0.65 + 0.2 * heat), 2.5 * grow, true)
					draw_line(from, to, Color(1, 1, 1, 0.45 + 0.3 * heat), 1.0 * grow, true)
					draw_circle(to, 3.0 * grow, Color(1, 1, 1, 0.8))   # the white core where it hits
			for age in _pulses:
				if age < Beam.PULSE_TRAVEL:
					var t: float = age / Beam.PULSE_TRAVEL
					var at := _point(from, to, t)
					var tail := _point(from, to, maxf(t - 0.18, 0.0))
					draw_line(tail, at, Color(color, 0.9), 5.0, true)
					draw_circle(at, 4.5, Color(1, 1, 1, 0.95))
					draw_circle(at, 7.0, Color(color, 0.45))
				else:
					var f: float = (age - Beam.PULSE_TRAVEL) / Beam.PULSE_FLARE
					draw_circle(to, 4.0 + 8.0 * f, Color(color, 0.8 * (1.0 - f)))
					draw_circle(to, 3.0, Color(1, 1, 1, 0.9 * (1.0 - f)))
		else:
			var flicker := 0.25 + 0.25 * absf(sin(time * 25.0))
			if style == Style.SHIELD:
				draw_polyline(_path(from, to), Color(color, flicker), 1.5, true)
			else:
				draw_line(from, to, Color(color, flicker), 1.5, true)
		# Sparks spraying back off the target, over the beam.
		var spark_color := color.lightened(0.5)
		for spark in _sparks:
			var left: float = 1.0 - spark["age"] / spark["life"]
			var at: Vector2 = to + spark["pos"]
			var streak: Vector2 = spark["vel"] * 0.045
			draw_line(at - streak, at, Color(spark_color, 0.9 * left), 2.0, true)
			draw_circle(at, 1.3, Color(1, 1, 1, 0.95 * left))
