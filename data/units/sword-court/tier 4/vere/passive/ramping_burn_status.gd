class_name RampingBurnStatus
extends Status
## Starburn (the keyword): starlight burning on a unit. It deals `total` Insight damage
## (reduced by the unit's Insight Ward) over `duration` seconds, slowly at first and faster
## toward the end, then pops for Pop Share of `total` more as Pure Damage. Each hit adds its
## own, so they stack.
## Looks: a pale blue star around the unit that brightens as its burns ramp up, and pops
## each time one finishes (see StarburnStar).

var source_id: int   # who the damage meter credits
var total: float      # what it deals over its ramp time (more if it lasts longer)
var duration: float
var ramp_time: float  # the ramp's length: dealt so far = total x (time / ramp_time)^2
## Supernova: on running its full length it bursts for this share of each nearby enemy's
## max health, as Insight damage, within Burst Radius cells. 0 = no burst.
var burst_share: float = 0.0
var burst_radius: int = 1
## The pop when it finishes: this share of `total`, as Pure Damage, on the burning unit.
var pop_share: float = 0.25
var _elapsed: float = 0.0

const BURST_COLOR := Color(0.75, 0.85, 1.0)


func _init(p_source_id: int, p_total: float, p_duration: float, p_ramp_time: float = 0.0) -> void:
	source_id = p_source_id
	total = p_total
	duration = maxf(p_duration, 0.01)
	ramp_time = p_ramp_time if p_ramp_time > 0.0 else duration


## How far through the burn is: 0 at the start, 1 when it's done.
func progress() -> float:
	return _elapsed / duration


func on_applied(unit: BattleUnit) -> void:
	if KeepsakeVfx.enabled() and unit.get_node_or_null(StarburnStar.KEY) == null:
		var star := StarburnStar.new()
		star.name = StarburnStar.KEY
		star.z_index = 11
		unit.add_child(star)


func tick(unit: BattleUnit, delta: float) -> void:
	if not unit.active:
		return
	var before := _elapsed
	_elapsed = minf(_elapsed + delta, duration)
	# Damage dealt so far grows with the square of the time passed, so the rate keeps
	# climbing: a quarter of the total lands in the first half, three quarters in the second.
	var amount := total * (_elapsed * _elapsed - before * before) / (ramp_time * ramp_time)
	var dealt := unit.take_damage(BattleUnit.damage_bonus(source_id, unit, amount), 0, Stats.DamageType.INSIGHT, false, null, false)
	unit.add_running_damage("starburn", dealt, StarburnStar.COLOR)
	unit.get_tree().call_group("damage_tracker", "record_damage", source_id, dealt, true, self)
	if _elapsed >= duration:
		unit.remove_status(self)
		var star := unit.get_node_or_null(StarburnStar.KEY) as StarburnStar
		if star != null:
			star.pop()
		if pop_share > 0.0 and unit.alive:
			# One running number for every pop, however many stacks finish at once.
			var popped := unit.take_damage(BattleUnit.damage_bonus(source_id, unit, total * pop_share), 0, Stats.DamageType.PURE, false, null, false)
			unit.add_running_damage("starburn_pop", popped, Stats.damage_color(Stats.DamageType.PURE))
			unit.get_tree().call_group("damage_tracker", "record_damage", source_id, popped, true, self)
		if burst_share > 0.0:
			_burst(unit)


## Supernova's burst (Vere B1): max-health Pure Damage to every enemy of the burner within
## the radius, the burning unit included.
func _burst(unit: BattleUnit) -> void:
	var source = instance_from_id(source_id) if source_id != 0 else null
	var attacker: BattleUnit = source if is_instance_valid(source) and source is BattleUnit else null
	KeepsakeVfx.missile_blast(unit.get_tree().current_scene, unit.global_position,
			(burst_radius + 0.5) * unit.grid.hex_size * BattleGrid.SQRT3, BURST_COLOR)
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other == null or not other.alive or other.team != unit.team 				or unit.grid.get_distance(unit.cell, other.cell) > burst_radius:
			continue
		var amount := other.max_health * burst_share
		if attacker == null:   # Vere is gone: still credited, just without her bonuses
			amount = BattleUnit.damage_bonus(source_id, other, amount)
		var dealt := other.take_damage(amount, 0, Stats.DamageType.PURE, true, attacker, false)
		other.add_running_damage("supernova", dealt, Stats.damage_color(Stats.DamageType.PURE))
		unit.get_tree().call_group("damage_tracker", "record_damage", source_id, dealt, true, self)


## A pale blue four-pointed star around a burning unit. One per unit, however many burns
## it has: it shines as bright as the furthest-along burn, pops when a burn finishes, and
## goes away once none are left.
class StarburnStar extends Node2D:
	const KEY := "StarburnStar"
	const COLOR := Color(0.7, 0.85, 1.0)
	var _shine := 0.0
	var _pop := 0.0      # counts down after a pop: a quick flash and swell
	var _spin := 0.0

	func pop() -> void:
		_pop = 0.25
		KeepsakeVfx.burst(get_parent() as BattleUnit, COLOR)

	func _process(delta: float) -> void:
		var unit := get_parent() as BattleUnit
		var best := -1.0
		if unit != null and unit.alive:
			for status in unit.statuses:
				if status is RampingBurnStatus:
					best = maxf(best, status.progress())
		_pop = maxf(_pop - delta, 0.0)
		if best < 0.0 and _pop <= 0.0:
			queue_free()
			return
		_shine = maxf(best, 0.0)
		_spin += delta * (0.6 + _shine * 2.0)
		queue_redraw()

	func _draw() -> void:
		var unit := get_parent() as BattleUnit
		var size := KeepsakeVfx._sprite_size(unit).x * 0.55 if unit != null else 26.0
		var swell := 1.0 + 0.5 * (_pop / 0.25)
		var r := size * (0.75 + 0.25 * _shine) * swell
		var alpha := 0.4 + 0.6 * _shine
		if _pop > 0.0:
			alpha = maxf(alpha, _pop / 0.25)
		var points := PackedVector2Array()
		for i in 8:   # four long points and four short dips between them
			var reach := r if i % 2 == 0 else r * 0.28
			points.append(Vector2.from_angle(_spin + TAU * i / 8.0) * reach + Vector2(0, -8))
		draw_colored_polygon(points, Color(COLOR, alpha * 0.35))
		points.append(points[0])
		draw_polyline(points, Color(COLOR.lightened(0.4 * _shine), alpha), 2.0, true)
		draw_circle(Vector2(0, -8), 3.0 + 4.0 * _shine, Color(1, 1, 1, alpha * 0.7))
