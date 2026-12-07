class_name RailgunGambit
extends Gambit
## Battery's Gambit: spends all its Voltage on a railgun shot at the enemy within its attack
## range with the highest Might, dealing Insight damage:
## Damage + Insight Scaling x Insight + Voltage spent x Per Voltage Insight x Insight.
##   A (Max Health Share): the shot also deals that share of the target's max health.
##   A1 (Kill Charge Share, Kill Voltage): if the shot kills, Battery gets that share of its
##   max Charge back right away and that much Voltage.
##   A2 (Beam Duration): instead of one shot, a crackling beam held on the target for Beam
##   Duration seconds, dealing Beam Bonus more in all, a little every Beam Tick. Battery is
##   rooted and can't attack meanwhile; if the target dies, the beam jumps to the enemy in
##   range with the highest Might.

@export var damage: float = 200.0
@export var insight_scaling: float = 2.0
@export var per_voltage_insight: float = 0.04
## A: share of the target's max health the shot deals on top (0.2 = +20%). 0 = none.
@export_range(0.0, 1.0, 0.05) var max_health_share: float = 0.0
## A1: share of max Charge back on a kill (0.5 = half). 0 = none.
@export_range(0.0, 1.0, 0.05) var kill_charge_share: float = 0.0
## A1: Voltage gained on a kill.
@export var kill_voltage: float = 0.0
## A2: seconds the beam is held. 0 = a single shot.
@export var beam_duration: float = 0.0
## A2: extra damage the beam deals in all, over the single shot (0.5 = +50%).
@export var beam_bonus: float = 0.5
@export var beam_tick: float = 0.25

## Battery's purples, from its sprite: deep for the glow and arcs, light for the bright
## core and its float text.
const COLOR := Color("9c27b0")
const CORE := Color("d984e8")


func can_use(caster: BattleUnit) -> bool:
	return _strongest_enemy(caster, _beam_reach(caster)) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var target := _strongest_enemy(caster, _beam_reach(caster))
	if target == null:
		return
	var voltage := VoltageStatus.ensure(caster)
	var spent := floorf(voltage.stacks)
	voltage.spend(spent)
	var insight := caster.get_stat(Stats.Stat.INSIGHT)
	var amount := damage + insight * insight_scaling + spent * per_voltage_insight * insight
	amount += target.max_health * max_health_share   # A
	caster.show_float_text("Railgun x%d" % int(spent), CORE)
	if beam_duration > 0.0:
		_hold_beam(caster, target, amount * (1.0 + beam_bonus))
		return
	var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	amount *= caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE)
	_beam(caster, target)
	BattleUnit.gambit_hit_next(caster, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(amount, level, Stats.DamageType.INSIGHT, false, caster)
	BattleUnit.gambit_damage_dealt(caster, target, dealt)   # Gambit damage (see BattleUnit)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	if dealt > 0.0 and not target.alive:
		_on_kill(caster, true)


## A1: Charge back and Voltage after a kill. `during_gambit`: the Gambit hasn't finished
## yet, so the Voltage has to wait until its stacks are cleared.
func _on_kill(caster: BattleUnit, during_gambit: bool) -> void:
	if kill_charge_share <= 0.0 and kill_voltage <= 0.0:
		return
	caster.charge = minf(caster.charge + caster.max_charge * kill_charge_share, caster.max_charge)
	caster._update_charge_bar()
	var voltage := VoltageStatus.ensure(caster)
	if during_gambit:
		voltage.add_after_gambit(kill_voltage)
	else:
		voltage.add(kill_voltage)
	caster.show_float_text("Overcharge", CORE)


## A2: the beam, held for Beam Duration: `total` damage spread over its ticks, each one its
## own Gambit hit (each can Wrack). Battery is rooted and can't attack meanwhile.
## A Beam (see Beam, Kind.RAILGUN): it reads Battery's Beam settings for more reach, faster
## delivery, ricochets and extra Beams. Its ramp fills over its own duration (sooner with
## more Ramp Speed), reaching Max Ramp by its last tick (Beam.reached_max_ramp). The ramp
## doesn't add damage: Beam Bonus is its damage.
func _hold_beam(caster: BattleUnit, target: BattleUnit, total: float) -> void:
	var settings := Beam.settings(caster, Beam.Kind.RAILGUN)
	var ticks := maxi(roundi(beam_duration / beam_tick), 1)
	var per_tick := total * settings.rate / ticks
	caster.lock_for(beam_duration)
	var line := CrackleBeam.new() if KeepsakeVfx.enabled() else null
	if line != null:
		line.z_index = 14
		caster.get_parent().add_child(line)
	var ricochet_lines := Beam.RicochetLines.new()
	var fan := Beam.FanLines.new()
	var maxed := false
	var tree := caster.get_tree()
	for i in ticks:
		settings = Beam.settings(caster, Beam.Kind.RAILGUN)
		if not is_instance_valid(target) or not target.alive:
			target = _strongest_enemy(caster, settings.range_bonus) if is_instance_valid(caster) and caster.alive else null
		if target == null:
			break
		var ricochets := Beam.ricochet_targets(caster, target, settings.extra_ricochets, settings.ricochet_range, [target])
		var extras: Array = []
		if settings.extra_beams > 0:
			extras = Beam.extra_beam_targets(caster, target, settings.extra_beams,
					caster.attack_range + settings.range_bonus, [target] + ricochets)
		if line != null:
			line.set_ends(caster, target)
			line.pulse()
			ricochet_lines.show(target, ricochets, COLOR)
			ricochet_lines.pulse()
			fan.show(caster, extras, COLOR)
			fan.pulse()
		if not maxed and ramp_progress(settings, i + 1, ticks) >= 1.0:
			maxed = true
			Beam.reached_max_ramp(caster, [target] + ricochets + extras)
		if _beam_hit(caster, target, per_tick):
			_on_kill(caster, false)
		for enemy in ricochets:
			_beam_hit(caster, enemy, per_tick * settings.ricochet_share)
		for enemy in extras:
			_beam_hit(caster, enemy, per_tick * settings.extra_beam_share)
		await tree.create_timer(beam_tick, false, true).timeout
		if not is_instance_valid(caster) or not caster.alive:
			break
	if is_instance_valid(line):
		line.queue_free()
	ricochet_lines.clear()
	fan.clear()


## A2: the held beam's extra reach from Battery's Beam settings (0 for the single shot).
func _beam_reach(caster: BattleUnit) -> int:
	return Beam.settings(caster, Beam.Kind.RAILGUN).range_bonus if beam_duration > 0.0 else 0


## A2: how far the held beam's ramp has filled after `done` of its `ticks` (1 = Max Ramp):
## evenly over its duration, faster with more Ramp Speed. A Max Ramp of 0 or less never fills.
static func ramp_progress(settings: Beam.Settings, done: int, ticks: int) -> float:
	if settings.max_ramp <= 0.0 or settings.ramp_speed <= 0.0:
		return 0.0
	return float(done) / maxi(ticks, 1) * settings.ramp_speed / Beam.RAMP_SPEED


## One tick of the held beam on `enemy`: a Gambit hit of `amount` Insight damage that can
## Wrack. Returns true if it killed.
func _beam_hit(caster: BattleUnit, enemy: BattleUnit, amount: float) -> bool:
	if not is_instance_valid(enemy) or not enemy.alive:
		return false
	var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	var hit := amount * caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE)
	BattleUnit.gambit_hit_next(caster, enemy)   # can be Parried (Counterspell)
	var dealt := enemy.take_damage(hit, level, Stats.DamageType.INSIGHT, false, caster)
	BattleUnit.gambit_damage_dealt(caster, enemy, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	return dealt > 0.0 and not enemy.alive


## The living, targetable enemy within its attack range (plus `range_bonus`, for the A2
## beam's Beam reach) with the most Might.
func _strongest_enemy(caster: BattleUnit, range_bonus: int = 0) -> BattleUnit:
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		if caster.grid.get_distance(caster.cell, unit.cell) > caster.attack_range + range_bonus:
			continue
		if best == null or unit.get_stat(Stats.Stat.MIGHT) > best.get_stat(Stats.Stat.MIGHT):
			best = unit
	return best


## A bright straight beam from Battery to the target that fades fast (looks only).
func _beam(caster: BattleUnit, target: BattleUnit) -> void:
	if not KeepsakeVfx.enabled():
		return
	var beam := RailBeam.new()
	beam.z_index = 14
	beam.to = target.global_position - caster.global_position
	caster.get_parent().add_child(beam)
	beam.global_position = caster.global_position
	KeepsakeVfx.burst(target, COLOR)


class RailBeam extends Node2D:
	const LIFE := 0.35
	var to := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _age / LIFE
		draw_line(Vector2.ZERO, to, Color(RailgunGambit.COLOR, 0.7 * fade), 10.0 * fade + 2.0, true)
		draw_line(Vector2.ZERO, to, Color(RailgunGambit.CORE, fade), 3.0 * fade + 1.0, true)


## A2's held beam: the railgun's purple line from Battery to its target, with small jagged
## lightning arcs flickering along it, swelling a little with each damage tick.
class CrackleBeam extends Node2D:
	const ARCS := 3
	const FLICKER := 0.06   # seconds between new arc shapes
	var _from: Node2D
	var _to: Node2D
	var _swell := 0.0
	var _flicker := 0.0
	var _arcs: Array = []   # PackedVector2Array per arc, in local space

	func set_ends(from: Node2D, to: Node2D) -> void:
		_from = from
		_to = to

	func pulse() -> void:
		_swell = 1.0

	func _process(delta: float) -> void:
		if not is_instance_valid(_from) or not is_instance_valid(_to):
			visible = false
			return
		visible = true
		global_position = _from.global_position
		_swell = maxf(_swell - delta * 4.0, 0.0)
		_flicker -= delta
		if _flicker <= 0.0:
			_flicker = FLICKER
			_make_arcs(_to.global_position - _from.global_position)
		queue_redraw()

	func _make_arcs(to: Vector2) -> void:
		_arcs.clear()
		var side := to.orthogonal().normalized()
		for a in ARCS:
			var points := PackedVector2Array()
			var start := randf_range(0.05, 0.7)
			var length := randf_range(0.15, 0.3)
			for s in 6:
				var t := start + length * s / 5.0
				points.append(to * t + side * randf_range(-7.0, 7.0))
			_arcs.append(points)

	func _draw() -> void:
		if not is_instance_valid(_from) or not is_instance_valid(_to):
			return
		var to := _to.global_position - _from.global_position
		draw_line(Vector2.ZERO, to, Color(RailgunGambit.COLOR, 0.65), 7.0 + 5.0 * _swell, true)
		draw_line(Vector2.ZERO, to, Color(RailgunGambit.CORE, 0.9), 2.0 + 1.5 * _swell, true)
		for points in _arcs:
			draw_polyline(points, Color(RailgunGambit.COLOR, 0.9), 1.5, true)
