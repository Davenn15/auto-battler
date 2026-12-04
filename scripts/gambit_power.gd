class_name GambitPower
extends RefCounted
## Gambit Power (Stats.Stat.GAMBIT_POWER): the unit's Gambit is that share stronger
## (0.2 = 20%) in everything it does directly, its projectiles, zones and summons included:
##   - damage: BattleUnit.gambit_damage_dealt (every Gambit hit reports there)
##   - healing and shielding: BattleUnit.outgoing_support (Gambit shields and heals)
##   - buff, debuff and crowd control durations: DURATION_FIELDS on the Gambit (apply)
##   - summons' attributes and Wards: summon_stats
## Secondary effects that trigger on a cast or play but come from elsewhere (Keepsakes,
## Ascensions such as Spellshield, Spellward, Neutral Magician) aren't Gambit effects and
## aren't boosted.
##
## Durations: when the unit plays its Gambit, apply gives it its own copy of the Gambit (the
## first time) with each duration field at its value times 1 + Gambit Power, so whatever the
## Gambit makes (projectiles, zones, statuses) reads the longer time, even later.

## The Gambit properties that are a buff's, debuff's, crowd control's or shield's duration.
## Animation and travel times (leaps, dashes, flights, spins), intervals, cast and channel
## times aren't here.
const DURATION_FIELDS := [
	"duration", "coil_time", "stun_time", "stun_duration", "stun_center", "stun_edge",
	"landing_stun", "last_stun", "pop_stun", "knock_up", "silence_time", "sleep_time",
	"taunt_time", "hinder_time", "hinder_duration", "mark_duration", "might_cut_duration",
	"vulnerability_duration", "untargetable_time", "embed_time", "clone_duration",
	"ward_duration", "ward_time", "ward_boost_time", "support_duration", "shield_duration",
	"ally_shield_duration", "blade_shield_duration", "catch_shield_duration",
	"kill_shield_duration", "shield_linger",
]

## Gambits whose `duration` is how long they deal damage (a zone, a channel, a spin): a
## longer one would add damage on top of the damage boost, so it stays as it is.
const DAMAGE_DURATION := ["SerratedGambit", "VacuumGambit", "FocusBeamGambit",
	"FirewallZoneGambit", "CodeSpiralGambit", "ArcaneRingGambit", "ShieldBeamGambit", "RotorGambit"]


## Sets `unit`'s Gambit durations for the play about to happen, from its Gambit Power now.
## Called just before the Gambit runs (BattleUnit._run_gambit).
static func apply(unit: BattleUnit) -> void:
	var gambit := unit.gambit
	if gambit == null:
		return
	var power := unit.gambit_power()
	# A copy made here carries its base durations; only such copies are ever the unit's own
	# (a unit with two Gambits swaps them, so each keeps its own copy).
	var own := gambit.has_meta(&"gambit_power_base")
	if power <= 0.0 and not own:
		return   # never boosted: its shared Gambit stays untouched
	if not own:
		gambit = gambit.duplicate() as Gambit
		var base := {}
		for field in _fields_of(gambit):
			base[field] = gambit.get(field)
		gambit.set_meta(&"gambit_power_base", base)
		unit.gambit = gambit
	var bases: Dictionary = gambit.get_meta(&"gambit_power_base")
	for field in bases:
		gambit.set(field, bases[field] * (1.0 + maxf(power, 0.0)))


## The duration fields `gambit` has (floats only).
static func _fields_of(gambit: Gambit) -> Array:
	var skip_duration := String((gambit.get_script() as Script).get_global_name()) in DAMAGE_DURATION
	var found := []
	for property in gambit.get_property_list():
		var field: String = property["name"]
		if property["type"] != TYPE_FLOAT or not field in DURATION_FIELDS:
			continue
		if field == "duration" and skip_duration:
			continue
		found.append(field)
	return found


## A summon `caster`'s Gambit makes: its attributes and Wards in `stats` ({Stats.Stat: value},
## changed in place) are 1 + Gambit Power times as high.
static func summon_stats(caster: BattleUnit, stats: Dictionary) -> void:
	if not is_instance_valid(caster):
		return
	var factor := 1.0 + maxf(caster.gambit_power(), 0.0)
	if factor == 1.0:
		return
	for stat in [Stats.Stat.MIGHT, Stats.Stat.INSIGHT, Stats.Stat.CELERITY,
			Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
		if stats.has(stat):
			stats[stat] *= factor
