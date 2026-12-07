class_name Beam
extends RefCounted
## The official "Beam" keyword (used by Obelisk units): a continuous, targeted beam. These
## are Beams:
##   - Scour's attack, Beam's attack and Mother-Chip's B attack (and her Chips' beams),
##     all built on BeamStatus;
##   - Column's two beam weapons (ColumnBeamWeapon);
##   - Beam's Focus Beam (FocusBeamGambit) and Shield Beam (ShieldBeamGambit);
##   - Battery's A2 railgun beam (RailgunGambit with a Beam Duration): a Gambit Beam that
##     ramps over its own duration. It counts for has_beam (Ascension offers) but isn't an
##     attack Beam, so Laser Optics still gives Battery one (has_beam_of_its_own).
##
## Every Beam reads its Settings each frame, so effects (an Ascension's effect, say) can
## change all Beams at once: give the unit a Status whose modify_beam() adjusts them. The
## Settings say which kind of Beam is asking, so an effect can pick only some.
## New Beams should read Settings too, and use ricochet_targets() for extra ricochets.

enum Kind { ATTACK, WEAPON, FOCUS, SHIELD, RAILGUN }

## Every Beam's rhythm. A Beam ticks TICKS_PER_ATTACK times per attack interval (its unit's,
## or a Column weapon's own), each tick dealing or shielding its share all at once: so it
## delivers exactly as much per second as before, and Celerity makes the ticks come faster.
## After switching to a new target it calibrates for RETARGET_SHARE of an attack interval
## first (also faster with Celerity). Each tick sends a bright pulse down the beam.
const TICKS_PER_ATTACK := 4
const RETARGET_SHARE := 2.0 / 3.0

## Every Beam ramps up the longer it stays on one target: its damage (or shielding) grows by
## its Ramp Speed each second of firing, up to its Max Ramp, and starts over on a new
## target. These are every Beam's own; Statuses add to them (Settings.ramp_speed, max_ramp).
const RAMP_SPEED := 0.05   # +5% a second
const MAX_RAMP := 1.0      # up to +100%


## How much a Beam's ramp adds after `firing_time` seconds on one target (0.3 = +30%).
static func ramp_bonus(beam: Settings, firing_time: float) -> float:
	return clampf(beam.ramp_speed * firing_time, 0.0, maxf(beam.max_ramp, 0.0))


## True once a Beam's ramp has reached its Max Ramp (a Max Ramp of 0 or less never counts).
static func at_max_ramp(beam: Settings, ramp: float) -> bool:
	return beam.max_ramp > 0.0 and ramp >= beam.max_ramp - 0.0001


## A damaging Beam of `caster` just reached its Max Ramp on its target: tells every Status
## on the caster (on_beam_max_ramp), with every enemy the Beam is hitting now. Each Beam
## calls this once per lock-on (Target Acquisition).
static func reached_max_ramp(caster: BattleUnit, enemies: Array) -> void:
	if caster == null or not caster.alive or caster.previewing:
		return
	for status in caster.statuses.duplicate():
		status.on_beam_max_ramp(caster, enemies)


## True if `unit` has any Beam now: an attack Beam, a Beam Gambit, or Laser Optics (which
## makes its attack one once combat starts).
static func unit_has_beam(unit: BattleUnit) -> bool:
	if unit == null:
		return false
	if has_beam_of_its_own(unit):
		return true
	return laser_optics_of(unit) != null


## True if `unit` has a Beam of its own (not counting Laser Optics): a Beam status now, or,
## before combat, a Beam passive or Beam Gambit among its abilities.
static func has_beam_of_its_own(unit: BattleUnit) -> bool:
	if has_attack_beam(unit) or unit.gambit is FocusBeamGambit or unit.gambit is ShieldBeamGambit:
		return true
	for passive in unit.passives:
		if is_beam_passive(passive):
			return true
	return false


## True for a passive that gives its unit a Beam (see has_beam).
static func is_beam_passive(passive) -> bool:
	return passive is BeamPassive or passive is BeamngPassive or passive is ColumnBeamWeapon or passive is MotherBeamPassive


## The Laser Optics effect `unit` has (from an Ascension), or null.
static func laser_optics_of(unit: BattleUnit) -> LaserOpticsEffect:
	for ascension in unit.ascensions:
		if ascension != null and ascension.effect is LaserOpticsEffect and ascension.applies_to(unit.data):
			return ascension.effect
	return null


## [Ramp Speed, Max Ramp] to show for `unit`'s Beams: its attack Beam's settings in combat;
## before combat (no Beam statuses yet), the base plus what its Cutting upgrades and Laser
## Optics will add.
static func shown_ramp(unit: BattleUnit) -> Array:
	if unit.active and has_attack_beam(unit):
		var beam := settings(unit, Kind.ATTACK)
		return [beam.ramp_speed, beam.max_ramp]
	var speed := RAMP_SPEED
	var cap := MAX_RAMP
	for passive in unit.passives:
		if passive is BeamBoostPassive:
			speed += passive.damage_ramp_per_second
			cap += passive.max_damage_ramp
	var optics := laser_optics_of(unit)
	if optics != null and has_beam_of_its_own(unit):
		speed += optics.ramp_speed
		cap += optics.max_ramp
	return [speed, cap]

## True while an attack Beam runs its once-per-attack effects (its on_attack calls), so an
## effect that counts Beam ticks itself (Frame's Compassing) can skip those.
static var flushing := false

## An attack Beam tick landed on `enemy`: tells every Status on the unit (on_beam_tick).
static func notify_tick(unit: BattleUnit, enemy: BattleUnit) -> void:
	for status in unit.statuses.duplicate():
		status.on_beam_tick(unit, enemy)

## True if any of the unit's attacks are Beams.
static func has_attack_beam(unit: BattleUnit) -> bool:
	for status in unit.statuses:
		if status.is_attack_beam():
			return true
	return false

## Seconds a tick's pulse takes to travel down the beam, and to flare where it lands.
const PULSE_TRAVEL := 0.16
const PULSE_FLARE := 0.14


## Seconds between ticks for a Beam whose attack interval is `attack_interval`.
static func tick_interval(attack_interval: float) -> float:
	return maxf(attack_interval / TICKS_PER_ATTACK, 0.02)


## The share of an attack (or of a second's shielding, see tick_interval) one tick delivers.
static func tick_share(beam: Settings) -> float:
	return beam.rate / TICKS_PER_ATTACK


## Seconds a Beam charges up after switching to a new target.
static func retarget_time(attack_interval: float) -> float:
	return attack_interval * RETARGET_SHARE


## What a unit's Beams are like right now. Every Beam starts from these defaults; Statuses
## change them in modify_beam().
class Settings extends RefCounted:
	var caster: BattleUnit
	## Which Beam is asking: an attack beam, a Column weapon, Focus Beam, Shield Beam or
	## Battery's railgun beam.
	var kind: Kind
	## Extra reach, in hex cells. (For attack beams this is added to the unit's attack range.)
	var range_bonus: int = 0
	## How fast the Beam delivers its damage or shielding: 1.3 = 30% more per second.
	var rate: float = 1.0
	## Ramp Speed: how much the Beam's damage (or shielding) grows each second it stays on
	## one target (0.05 = +5% a second).
	var ramp_speed: float = RAMP_SPEED
	## Max Ramp: the most the ramp can add (1.0 = +100%).
	var max_ramp: float = MAX_RAMP
	## How fast a Beam charges up after switching targets: 2 = half the delay.
	var charge_up_speed: float = 1.0
	## Extra targets the Beam ricochets to from its (last) target, on top of any it has.
	var extra_ricochets: int = 0
	## How effective those extra ricochets are: 0.5 = half the damage or shielding.
	var ricochet_share: float = 0.5
	## How close each extra ricochet target must be to the one before, in hex cells.
	var ricochet_range: int = 2
	## Extra Beams straight from the caster, each at another target when there is one (the
	## main target again when there isn't). Beam's hero Ascension.
	var extra_beams: int = 0
	## How effective each extra Beam is: 0.3 = 30% of the damage or shielding.
	var extra_beam_share: float = 0.3

	func _init(p_caster: BattleUnit, p_kind: Kind) -> void:
		caster = p_caster
		kind = p_kind


## `unit`'s Beam settings for a Beam of `kind`, after every Status has had its say.
static func settings(unit: BattleUnit, kind: Kind) -> Settings:
	var result := Settings.new(unit, kind)
	if is_instance_valid(unit):
		for status in unit.statuses:
			status.modify_beam(unit, result)
	return result


## True if a unit of `data` on upgrade `path` has a Beam: its passives (its own and its
## upgrades') or its Gambit are one of the Beams above. Mother-Chip only counts on her B
## path, Beam always (its attack). New kinds of Beam need adding here.
static func has_beam(data: UnitData, path: Array) -> bool:
	if data == null:
		return false
	var passives: Array = data.passives.duplicate()
	var gambits: Array = [data.gambit]
	var choices := data.upgrades
	var railgun_beam := false   # Battery's A2 sets a Beam Duration on its railgun
	for pick in path:
		if pick < 0 or pick >= choices.size():
			break
		passives.append_array(choices[pick].passives)
		gambits.append(choices[pick].gambit)
		if choices[pick].gambit_overrides.get("beam_duration", 0.0) > 0.0:
			railgun_beam = true
		choices = choices[pick].next_choices
	for passive in passives:
		if is_beam_passive(passive):
			return true
	for gambit in gambits:
		if gambit is FocusBeamGambit or gambit is ShieldBeamGambit:
			return true
		if gambit is RailgunGambit and (railgun_beam or gambit.beam_duration > 0.0):
			return true
	return false


## Up to `count` more targets for a Beam to ricochet to, each the nearest valid one within
## `range_cells` of the one before, starting from `from` and never one in `skip`. Enemies
## of `caster`, or (with `allies`) its lowest-health allies, as Shield Beam picks.
static func ricochet_targets(caster: BattleUnit, from: BattleUnit, count: int, range_cells: int,
		skip: Array, allies: bool = false) -> Array:
	var chain: Array = []
	var taken := skip.duplicate()
	var last := from
	for i in count:
		if not is_instance_valid(last):
			break
		var next: BattleUnit = BeamLinks.lowest_ally(caster, last, range_cells, taken) if allies \
				else BeamLinks.nearest_enemy(caster, last, range_cells, taken)
		if next == null:
			break
		chain.append(next)
		taken.append(next)
		last = next
	return chain


## Targets for `count` extra Beams from `caster` (Settings.extra_beams): the nearest other
## enemies within `range_cells` of it (with `allies`, its lowest-health other allies), never
## one in `skip`. When there aren't enough, the rest go to `main`, the Beam's own target.
static func extra_beam_targets(caster: BattleUnit, main: BattleUnit, count: int, range_cells: int,
		skip: Array, allies: bool = false) -> Array:
	var result: Array = []
	var taken := skip.duplicate()
	for i in count:
		var next: BattleUnit = BeamLinks.lowest_ally(caster, caster, range_cells, taken) if allies \
				else BeamLinks.nearest_enemy(caster, caster, range_cells, taken)
		if next == null:
			next = main
		else:
			taken.append(next)
		if is_instance_valid(next):
			result.append(next)
	return result


## The plain damage of one Beam tick at `share` of an attack (no Wrack, no ramp), for
## ricochets: the caster's attack damage after its damage buffs.
static func tick_damage(caster: BattleUnit, share: float) -> float:
	var base := Stats.attack_damage(caster.get_stat(Stats.Stat.MIGHT))
	for status in caster.statuses.duplicate():
		base = status.modify_outgoing_damage(caster, base)
	return base * share


## Deals one ricochet tick of `hit` damage to each of `targets`, as `caster`'s Beam:
## damage meter, running damage number. Returns the total dealt.
static func hit_ricochets(caster: BattleUnit, targets: Array, hit: float) -> float:
	var total := 0.0
	for target in targets:
		if not is_instance_valid(target) or not target.alive:
			continue
		var dealt: float = target.take_damage(hit, 0, caster.get_attack_damage_type(), caster.ignores_wards(), caster, false)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, "Beam ricochet")
		target.add_running_damage("beam_%d" % caster.get_instance_id(), dealt, Stats.damage_color(caster.get_attack_damage_type()))
		total += dealt
	return total


## The lines of a caster's extra Beams on screen: one from the caster to each target.
class FanLines extends RefCounted:
	var _lines: Array = []   # one RicochetLines per extra Beam
	var style: BeamStatus.BeamLine.Style = BeamStatus.BeamLine.Style.NORMAL   # drawn like the Gambit's own beam

	func show(caster: BattleUnit, targets: Array, color: Color) -> void:
		while _lines.size() < targets.size():
			var lines := RicochetLines.new()
			lines.style = style
			_lines.append(lines)
		for i in _lines.size():
			if i < targets.size():
				_lines[i].show(caster, [targets[i]], color)
			else:
				_lines[i].clear()

	func pulse() -> void:
		for lines in _lines:
			lines.pulse()

	func clear() -> void:
		for lines in _lines:
			lines.clear()


## The lines of a Beam's extra ricochets on screen: from its target to each ricochet in turn.
class RicochetLines extends RefCounted:
	var _links: BeamLinks = null
	var _from = null   # untyped: may be freed
	var style: BeamStatus.BeamLine.Style = BeamStatus.BeamLine.Style.NORMAL

	## Draws `from` -> targets[0] -> targets[1] ..., or nothing when `targets` is empty.
	func show(from: BattleUnit, targets: Array, color: Color) -> void:
		if targets.is_empty() or not is_instance_valid(from):
			clear()
			return
		if _links == null or _from != from:
			clear()
			_links = BeamLinks.new(from)
			_links.style = style
			_from = from
		_links.show(targets, color)

	## A tick: a pulse down each ricochet line.
	func pulse() -> void:
		if _links != null:
			_links.pulse()

	func clear() -> void:
		if _links != null:
			_links.clear()
		_links = null
		_from = null
