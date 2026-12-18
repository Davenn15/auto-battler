class_name StunBoltGambit
extends Gambit
## Vestibule's Gambit: sends spiralling bolts at the nearest enemies within Range
## Cells (one bolt each; with fewer enemies, fewer bolts).
## Each deals Damage + Insight Scaling x Insight and Coils its target for Coil Time (see Coil).
## A2: the bolts also apply his Hit Effects.

@export var bolts: int = 2
## How close the enemies must be, in hex cells.
@export var range_cells: int = 4
@export var damage: float = 70.0
@export var insight_scaling: float = 0.65
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 1
@export var coil_time: float = 3.0
## A2: each bolt applies his Hit Effects to its target.
@export var apply_hit_effects: bool = false

const COLOR := Color(0.55, 0.8, 1.0)


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var hit := Stats.scaled(damage, insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))   # fixed at launch
	var side := 1.0
	for target in _targets(caster):
		var bolt := StunBolt.new()
		bolt.gambit = self
		bolt.caster_id = caster.get_instance_id()
		bolt.target = target
		bolt.hit = hit
		bolt.spin = side   # the two bolts spiral opposite ways
		side = -side
		caster.get_parent().add_child(bolt)
		bolt.global_position = caster.global_position
		bolt.start = caster.global_position


## The nearest enemies in range (ties go to whoever has dealt more damage this combat), up
## to Bolts of them, skipping any that can't be targeted.
func _targets(caster: BattleUnit) -> Array:
	var found: Array = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= range_cells:
			found.append(unit)
	found.sort_custom(func(a, b):
		var da: int = caster.grid.get_distance(caster.cell, a.cell)
		var db: int = caster.grid.get_distance(caster.cell, b.cell)
		if da != db:
			return da < db
		return a.damage_dealt > b.damage_dealt)
	return found.slice(0, maxi(bolts + ExtraVolleyEffect.extra_on(caster), 0))   # Redundancy: one more


## The bolt landing: damage (it can Wrack as Gambit damage), a Coil, and with A2 his Hit Effects.
func land(caster: BattleUnit, target: BattleUnit, hit: float) -> void:
	if not is_instance_valid(target) or not target.alive:
		return
	var wrack := 0
	if is_instance_valid(caster):
		wrack = caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
		hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	BattleUnit.gambit_hit_next(caster, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
	if is_instance_valid(caster):
		BattleUnit.gambit_damage_dealt(caster, target, dealt)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	if target.alive:
		Coil.apply(target, coil_time, caster if is_instance_valid(caster) else null)
	if apply_hit_effects and is_instance_valid(caster) and caster.alive and dealt > 0.0:
		var effects: Array[HitEffect] = []
		for status in caster.statuses.duplicate():
			var effect: HitEffect = status.get_hit_effect(caster)
			if effect != null:
				effects.append(effect)
		BattleUnit.run_hit_effects(effects, target, dealt, wrack)


## A bolt in flight: homes in on its target, spiralling around the straight line there, and
## lands when it reaches it. Fizzles if the target dies first.
class StunBolt extends Node2D:
	const SPEED := 330.0   # pixels per second along the way
	const SWIRL := 14.0    # how far it swings out from the straight line
	var gambit: StunBoltGambit
	var caster_id := 0
	var target   # untyped: may be freed
	var hit := 0.0
	var spin := 1.0
	var start := Vector2.ZERO
	var _travelled := 0.0
	var _trail: Array[Vector2] = []

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(target) or not target.alive:
			queue_free()
			return
		var to: Vector2 = target.global_position - start
		var length := maxf(to.length(), 1.0)
		_travelled += SPEED * delta
		var t := clampf(_travelled / length, 0.0, 1.0)
		var along := start + to * t
		var swirl := sin(t * TAU * 1.5) * SWIRL * (1.0 - t) * spin
		global_position = along + to.normalized().orthogonal() * swirl
		_trail.push_front(global_position)
		if _trail.size() > 8:
			_trail.pop_back()
		queue_redraw()
		if t >= 1.0:
			gambit.land(instance_from_id(caster_id) as BattleUnit, target, hit)
			if KeepsakeVfx.enabled():
				KeepsakeVfx.burst(target, StunBoltGambit.COLOR)
			queue_free()

	## A tight spring of dark Coil cable with a small blue head, flying head first; it
	## "unwinds" into the target's Coil bands when it lands.
	const SPRING_LENGTH := 26.0
	const SPRING_TURNS := 4.0
	const SPRING_WIDTH := 5.0

	func _draw() -> void:
		var dir := Vector2.RIGHT
		if _trail.size() >= 3 and _trail[0].distance_to(_trail[-1]) > 4.0:
			dir = (_trail[0] - _trail[-1]).normalized()   # the way it's flying
		elif is_instance_valid(target):
			dir = (target.global_position - global_position).normalized()   # just launched
		var side := dir.orthogonal()
		var points := PackedVector2Array()
		for i in 33:
			var q := i / 32.0
			var a := q * TAU * SPRING_TURNS + _travelled * 0.15
			points.append(-dir * (SPRING_LENGTH * q + 4.0) + side * sin(a) * SPRING_WIDTH)
		draw_polyline(points, Coil.Bands.DARK, 4.5, true)
		draw_polyline(points, Coil.Bands.CABLE, 2.5, true)
		draw_circle(Vector2.ZERO, 6.0, Color(StunBoltGambit.COLOR, 0.35))
		draw_circle(Vector2.ZERO, 3.5, Color(StunBoltGambit.COLOR.lightened(0.5), 0.95))
