class_name Status
extends RefCounted
## Base class for effects that sit on a unit and react to what it does.
## Actions create these at runtime and attach them with unit.add_status().
## Override only the hooks you need. A status ends by calling unit.remove_status(self).

## Set automatically by the unit when an Action attaches this status.
var from_gambit: bool = false
## What added it (an ability's name), for the damage meter. Set by add_status from
## BattleUnit.origin when empty. See DamageSource.
var source_name: String = ""

## Script -> {method name: true} for the hooks that script (or a parent below Status)
## overrides. See BattleUnit._with.
static var _overridden := {}


## True if `status`'s class overrides `method` instead of using the base version here.
static func overrides(status: Status, method: StringName) -> bool:
	var script: Script = status.get_script()
	var found = _overridden.get(script)
	if found == null:
		found = {}
		var seen := {}
		for m in script.get_script_method_list():
			var name: StringName = m["name"]
			if seen.has(name):
				found[name] = true   # listed again below the base: overridden
			seen[name] = true
		_overridden[script] = found
	return found.has(method)

## Called once when the status is attached to the unit.
func on_applied(_unit: BattleUnit) -> void:
	pass

## Called once when the status is removed (including when a battle starts or ends).
func on_removed(_unit: BattleUnit) -> void:
	pass

## Called every physics frame while attached. Use for timed effects.
func tick(_unit: BattleUnit, _delta: float) -> void:
	pass

## Adjust the damage of the unit's own attacks, before wrack is rolled.
func modify_outgoing_damage(_unit: BattleUnit, damage: float) -> float:
	return damage

## Called each time the unit makes an attack. Use for "next N attacks" effects.
func on_attack(_unit: BattleUnit) -> void:
	pass

## Adjust what the unit's attack bar shows (0 to 1; `value` is how far the current attack
## has wound up). Display only. Shred's bar fills across all three of its attacks.
func modify_attack_bar(_unit: BattleUnit, value: float) -> float:
	return value

## Adjust the Charge the unit gains when one of its own attacks hits (Shred's three
## attacks each give a third).
func modify_own_attack_charge(_unit: BattleUnit, amount: float) -> float:
	return amount

## Called whenever the unit is healed, Regeneration included, with the health it actually
## gained (healing past max health doesn't count; see on_overheal for that). Byte A.
func on_healed(_unit: BattleUnit, _gained: float) -> void:
	pass

## Called on every tick of the unit's attack Beam (Beam.TICKS_PER_ATTACK ticks make one
## attack's worth), with the enemy it hit. on_attack still runs once per attack's worth.
func on_beam_tick(_unit: BattleUnit, _enemy: BattleUnit) -> void:
	pass

## Called when one of the unit's damaging Beams (attack Beams, Column's weapons, Focus Beam)
## reaches its Max Ramp on a target, with every enemy it's hitting then (Target Acquisition).
func on_beam_max_ramp(_unit: BattleUnit, _enemies: Array) -> void:
	pass

## True for the Status that IS the unit's attack Beam (BeamStatus, Column's beam weapons).
func is_attack_beam() -> bool:
	return false

## Called when the unit deals direct damage (any damage that shows a number: attacks,
## Gambit hits, splashes, projectiles; not damage over time) to `target`. `target` may
## have just died from it.
func on_direct_damage_dealt(_unit: BattleUnit, _target: BattleUnit, _amount: float) -> void:
	pass

## Called when the unit takes damage through BattleUnit.take_damage, from any source
## (attacks, Gambits, damage over time that hits): `dealt` is what landed, `source_id` the
## instance id of whose damage it was (0: no one's). Dorrigan's Lodged blade.
func on_damage_taken(_unit: BattleUnit, _dealt: float, _source_id: int) -> void:
	pass

## Called when one of the unit's attacks lands, with the damage it dealt. For a ranged
## unit this is when the projectile arrives. For passives that only watch hits land.
## Anything the attack does TO its target is a Hit Effect instead: return one from
## get_hit_effect (see HitEffect).
func on_attack_hit(_unit: BattleUnit, _target: BattleUnit, _dealt: float) -> void:
	pass

## Adjust damage the unit is about to take (shields, damage reduction).
func modify_incoming_damage(_unit: BattleUnit, damage: float) -> float:
	return damage

## Called when damage would kill the unit. Return true to save it (it's left at 1 health,
## or more if this raised it). Fault A1: its duplicate dies instead.
func prevents_death(_unit: BattleUnit) -> bool:
	return false

## True for statuses whose modify_incoming_damage reduces, caps or holds back damage
## (Stopgap, damage caps, Grit...). Pure Damage skips them: it can't be reduced in any way.
## Shields are not reducers (they still soak Pure Damage), nor are statuses that only watch
## damage, pass some of it on, or add to it.
func reduces_damage(_unit: BattleUnit) -> bool:
	return false

## Called right after the unit gains a stack of Glory (BattleUnit.gain_glory).
func on_glory_gained(_unit: BattleUnit) -> void:
	pass

## Called once the unit's Gambit has been played and has run (whatever path's Gambit it
## is). Use on_gambit_played for effects at the moment it's played, before it runs.
func on_gambit_finished(_unit: BattleUnit) -> void:
	pass

## Called when the unit PLAYS its Gambit: its cast time is over and the Gambit starts (just
## before it runs). With no cast time, this comes right after on_gambit.
func on_gambit_played(_unit: BattleUnit) -> void:
	pass

## Called on each of a unit's statuses as it dies, before it leaves the board.
func on_death(_unit: BattleUnit) -> void:
	pass

## Called when an enemy of the unit dies with Bleed still in its pool: `bleed_left` is how
## much (Cerceval's hero Ascension passes some of it on).
func on_enemy_bleed_death(_unit: BattleUnit, _victim: BattleUnit, _bleed_left: float) -> void:
	pass

## True for a shield the unit gave itself. A unit's own shields absorb damage before shields
## from anyone else (see BattleUnit.place_own_shield).
func is_own_shield(_unit: BattleUnit) -> bool:
	return false

## True stops the unit from gaining charge. By default, any status an Action
## created blocks charge until it ends. Override to change that for a specific status.
func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return from_gambit

## Change the color of projectiles the unit fires.
func modify_projectile_color(_unit: BattleUnit, color: Color) -> Color:
	return color

## Called when the unit CASTS its Gambit: its Charge is full and spent, and its cast time
## begins (see on_gambit_played for when the cast time ends).
func on_gambit(_unit: BattleUnit) -> void:
	pass

## Change the unit's time between attacks. Lower = faster.
func modify_attack_cooldown(_unit: BattleUnit, cooldown: float) -> float:
	return cooldown

## How much shield this status currently provides.
func get_shield(_unit: BattleUnit) -> float:
	return 0.0

## Damage this status is holding back, to be dealt later (like Bescard's passive).
## Shown on the health bar as health about to be lost.
func get_pending_damage(_unit: BattleUnit) -> float:
	return 0.0

## Healing this status will give later (like Quickscar or M-Path's passive). Shown on the
## health bar as a darker stretch after current health.
## Beams (see Beam): change the Settings of this unit's Beams, e.g. more range, faster
## delivery or extra ricochets. Called every frame by each Beam; check settings.kind to
## change only some kinds.
func modify_beam(_unit: BattleUnit, _settings: Beam.Settings) -> void:
	pass


func get_pending_healing(_unit: BattleUnit) -> float:
	return 0.0

func modify_health_regen(_unit: BattleUnit, regen: float) -> float:
	return regen

## Runs after every status's modify_health_regen, for multipliers on Regeneration from all
## sources (Brogaine B2).
func modify_final_health_regen(_unit: BattleUnit, regen: float) -> float:
	return regen

## Adjust one of the unit's stats. Items, powerups, and buffs will use this.
func modify_stat(_unit: BattleUnit, _stat: Stats.Stat, value: float) -> float:
	return value

## A share of a Ward to add (negative: take away) while this status lasts, 0.3 = +30%.
## Percent changes apply before every flat in-combat change (see BattleUnit.get_stat_before_final),
## to the unit's Ward from outside combat. Shares from several statuses multiply.
func ward_percent(_unit: BattleUnit, _stat: Stats.Stat) -> float:
	return 0.0

## False for statuses holding stats from outside combat (Keepsake and Ascension stats, Shard
## boosts): their Ward changes aren't Bolsters or Breaks, and percent changes scale them.
## Every other status's Ward change is a Bolster (up) or Break (down), see WardTracker.
func is_combat_stat_change() -> bool:
	return true

## False for a status whose Ward change keeps others' (Hardened Shell), so the tracker doesn't
## count it as a Bolster of its own.
func counts_as_bolster() -> bool:
	return is_combat_stat_change()

## Adjust the chance that this unit's attack on `target` wracks.
func modify_wrack_chance(_unit: BattleUnit, _target: BattleUnit, chance: float) -> float:
	return chance

## Change the damage type of the unit's basic attacks.
func modify_attack_damage_type(_unit: BattleUnit, damage_type: int) -> int:
	return damage_type

## Picks the type of an attack by its target (`against`), after modify_attack_damage_type.
func modify_attack_type_against(_unit: BattleUnit, _against: BattleUnit, damage_type: int) -> int:
	return damage_type

## On the unit being attacked: changes the type of an attack `attacker` makes at it.
func modify_attack_type_received(_unit: BattleUnit, _attacker: BattleUnit, damage_type: int) -> int:
	return damage_type

## Adjust the unit's chance to completely avoid an incoming hit (0.1 = 10%).
func modify_dodge_chance(_unit: BattleUnit, chance: float) -> float:
	return chance

## Called as the unit makes an attack. Return a HitEffect to run when that attack lands,
## or null for nothing. Use this instead of on_attack_hit when the effect must still
## happen if this status ends while a projectile is in the air.
## This unit's Gambit just affected `target` (shielded or buffed it, e.g. Lunck's Rally
## Shield on each ally). See BattleUnit.gambit_affected.
func on_gambit_target(_unit: BattleUnit, _target: BattleUnit) -> void:
	pass


## A summon of this unit (`summon`, e.g. one of Bremes' copies) has just joined the fight.
## Called after the summon's start_combat, so statuses added here stay on it.
func on_summoned(_unit: BattleUnit, _summon: BattleUnit) -> void:
	pass


## This unit's Gambit just struck an area (`cells`): Geomond's slam line, each Rock Armor
## wave. For effects that leave something there (Magmatic's Magma).
func on_gambit_area(_unit: BattleUnit, _cells: Array[Vector2i]) -> void:
	pass

## This unit's Gambit (or something its Gambit made: a missile, a lingering pool...) dealt
## `amount` damage to `target`. See BattleUnit.gambit_damage_dealt.
func on_gambit_damage(_unit: BattleUnit, _target: BattleUnit, _amount: float) -> void:
	pass

## True if the attack the unit is making right now carries no Hit Effects (Vestibule's
## burst: every shot but the last). Checked once per attack, before its Hit Effects are
## gathered.
func blocks_hit_effects(_unit: BattleUnit) -> bool:
	return false

## Voltage the unit gains (Vestibule A1 makes it more). Pass it on, changed or not.
func modify_voltage_gain(_unit: BattleUnit, amount: float) -> float:
	return amount

## Charge the unit gains from being hit (Nullstone gives more). Pass it on, changed or not.
func modify_hit_charge(_unit: BattleUnit, amount: float) -> float:
	return amount

## Extra Gambit damage, as a share of each Gambit hit (0.2 = +20%), dealt again right after
## it (see BattleUnit.gambit_damage_dealt). Voltaic Rings.
func gambit_damage_bonus(_unit: BattleUnit) -> float:
	return 0.0

## The unit Wracked: `target` is who it Wracked with damage (attacks, Gambit damage), or
## null for an effect's Wrack (a heal, shield or control effect).
func on_wrack_landed(_unit: BattleUnit, _target) -> void:
	pass

## An enemy (`source`) Wracked this unit with damage.
func on_wracked_by(_unit: BattleUnit, _source: BattleUnit) -> void:
	pass

## The unit controlled or debuffed `target` (a stun, Silence, Sap, ward shred, taunt...):
## every effect that can Wrack as control does (see BattleUnit.wrack_effect_multiplier).
func on_control_applied(_unit: BattleUnit, _target: BattleUnit) -> void:
	pass

## The unit's control and debuff effects: a multiplier on how long (or, without a duration,
## how strongly) they work. 1 = normal. Pass it on, changed or not.
func modify_control_power(_unit: BattleUnit, multiplier: float) -> float:
	return multiplier

## A heal (`is_shield` false) or shield the unit gives `target`, after Wracks: change the
## amount. `from_gambit`: the unit's Gambit gives it.
func modify_outgoing_support(_unit: BattleUnit, _target: BattleUnit, amount: float, _is_shield: bool, _from_gambit: bool) -> float:
	return amount

## How long a shield the unit gives `target` lasts.
func modify_support_duration(_unit: BattleUnit, _target: BattleUnit, duration: float, _from_gambit: bool) -> float:
	return duration

## The unit healed or shielded `target`.
func on_support_given(_unit: BattleUnit, _target: BattleUnit, _is_shield: bool, _from_gambit: bool) -> void:
	pass

## A heal or shield the unit gave `target` Wracked (`amount` is what it came to).
func on_support_wracked(_unit: BattleUnit, _target: BattleUnit, _amount: float, _is_shield: bool) -> void:
	pass


## A Hit Effect for shots a Gambit made that fire on their own (Trompero's Arcane Blades),
## so effects on a unit's Gambit damage can ride on them too. null = none.
func get_gambit_shot_effect(_unit: BattleUnit) -> HitEffect:
	return null


## How many extra times this attack's Hit Effects should trigger (Ghost Strike: one more,
## every third attack). Asked once per attack, after every status's on_attack.
func extra_hit_effect_runs(_unit: BattleUnit) -> int:
	return 0


func get_hit_effect(_unit: BattleUnit) -> HitEffect:
	return null

## A Kill: the unit's damage (attack, Gambit, anything of its own) landed the final blow
## on `victim`, an enemy. Called as it dies, before its own death effects.
func on_kill(_unit: BattleUnit, _victim: BattleUnit) -> void:
	pass

## A Takedown: `victim`, an enemy, died within BattleUnit.TAKEDOWN_WINDOW seconds of the
## unit damaging it (a Kill is a Takedown too). Called as it dies.
func on_takedown(_unit: BattleUnit, _victim: BattleUnit) -> void:
	pass

## Adjust the size of a shield this unit is about to receive, from any source.
func modify_shield_received(_unit: BattleUnit, amount: float) -> float:
	return amount

## True makes the unit immune to crowd control (stuns now; slows, knockbacks later).
func blocks_crowd_control(_unit: BattleUnit) -> bool:
	return false

## Crowd control on this unit lasts multiplier times as long (0.65 = 35% shorter).
## Mallet's passive lowers it. Pass the value on, changed or not.
func modify_crowd_control(_unit: BattleUnit, multiplier: float) -> float:
	return multiplier

## How effective debuffs on this unit are (0.65 = 35% less): timed ones wear off that much
## sooner, ones that last all combat are that much weaker. Mallet's passive lowers it.
func modify_debuff_strength(_unit: BattleUnit, multiplier: float) -> float:
	return multiplier

## Called when healing on the unit goes past its max health: `excess` is the part that
## didn't fit (Cerceval B turns it into Shield).
func on_overheal(_unit: BattleUnit, _excess: float) -> void:
	pass

## Called when an ally is healed, for units registered with
## BattleUnit.listen_for_ally_heals (Cerceval B1). `amount` is what it actually gained.
func on_ally_healed(_unit: BattleUnit, _ally: BattleUnit, _amount: float) -> void:
	pass

## Called when the unit receives Orders (see Orders): `by` is the unit that gave them, or
## null. Puniform's Orderly reacts to it.
func on_ordered(_unit: BattleUnit, _by) -> void:
	pass

## Called when an enemy of the unit takes Bleed damage (see Bleed): `victim` and how much
## it took. Gormant's Bloodfeed heals from it.
func on_enemy_bleed(_unit: BattleUnit, _victim: BattleUnit, _dealt: float) -> void:
	pass

## Called when the unit adds Bleed to an enemy's pool (see Bleed.apply): `amount` after its
## damage bonuses. Comet Strikes adds Starburn with it.
func on_bleed_inflicted(_unit: BattleUnit, _target: BattleUnit, _amount: float) -> void:
	pass

## Called when the unit dodges a hit.
func on_dodge(_unit: BattleUnit) -> void:
	pass

## True makes the unit untargetable: enemies drop it as their target and can't pick it.
func blocks_targeting(_unit: BattleUnit) -> bool:
	return false

## Changes the damage an enemy projectile is about to deal to the unit (after no status
## reflected it). Not called for Pure Damage, which can't be reduced. Bubbler's hero
## Ascension.
func modify_incoming_projectile_damage(_unit: BattleUnit, damage: float) -> float:
	return damage

## On the attacker: called after any hit it's named as the attacker of (take_damage with
## an attacker: attacks, projectiles, most Gambit hits) lands, with what it dealt. Unlike
## on_direct_damage_dealt, summons get it for their own hits (their damage is credited to
## their summoner). Recycloid's hero Ascension.
func on_damage_landed(_unit: BattleUnit, _target: BattleUnit, _dealt: float) -> void:
	pass

## Called when a projectile is about to hit the unit. Return true if this status sent it
## somewhere else (by calling projectile.reflect), so it doesn't hit.
func try_reflect(_unit: BattleUnit, _projectile: Projectile) -> bool:
	return false

## Called when a melee attack from `attacker` is about to hit the unit. Return true to Parry
## it: the unit takes only Projectile.PARRY_TAKEN of the hit and the rest goes straight back
## at the attacker (Dorrigan's soul orb).
func try_parry_melee(_unit: BattleUnit, _attacker: BattleUnit) -> bool:
	return false

## Called when a one-off Gambit hit from `caster` is about to land on the unit (not damage
## over time; see BattleUnit.gambit_hit_next). Return true to Parry it: the unit takes only
## Projectile.PARRY_TAKEN of the hit and a spell bolt carries the rest back (Counterspell).
func try_parry_gambit(_unit: BattleUnit, _caster: BattleUnit) -> bool:
	return false

## Lets a status change who the unit picks as its next target. `choice` is the nearest
## valid enemy (or null); `exclude` is an enemy it must not pick. Return the one to use.
func modify_target_choice(_unit: BattleUnit, choice: BattleUnit, _exclude: BattleUnit) -> BattleUnit:
	return choice

## Runs after every status's modify_stat, for effects that need the finished number,
## like turning one stat into another.
func modify_final_stat(_unit: BattleUnit, _stat: Stats.Stat, value: float) -> float:
	return value

## Lets a status replace the projectile the unit's ranged attacks fire. Return null to
## keep the normal one.
func create_projectile(_unit: BattleUnit) -> Projectile:
	return null

## Called on each of the unit's statuses when another status is added to it.
func on_status_added(_unit: BattleUnit, _added: Status) -> void:
	pass


## True for statuses that permanently raise the unit's stats for the rest of combat
## (Sumpton's blades, Von Carrow's Triggerhappy). Effects that react to "gaining
## permanent stats" check this.
func is_permanent_stat_gain() -> bool:
	return false


## Called on each of the unit's statuses after it gains a Shield (BattleUnit.add_shield),
## with the amount it gained.
func on_shield_gained(_unit: BattleUnit, _amount: float) -> void:
	pass

## Called on each of the unit's statuses after it spends Voltage: its Gambit clearing it,
## or a Gambit using it (Battery's Discharge and Railgun). See VoltageStatus.
func on_voltage_spent(_unit: BattleUnit, _amount: float) -> void:
	pass

## Called on each of the unit's statuses after it creates Shards or Keepsakes during combat
## (KeepsakeForge.created): `pieces` is 1 per Shard and 2 per Keepsake.
func on_keepsake_created(_unit: BattleUnit, _pieces: int) -> void:
	pass

## Called on each of the unit's statuses when it Revives (Revive.start).
func on_revived(_unit: BattleUnit) -> void:
	pass

## Called on each of the unit's statuses whenever it gains permanent stats, from any
## source: a permanent-gain status being added, or a stacking gain (Keepsakes, Silt's
## passive, Sap, Rallying Cry...) going up. `gains` is {Stats.Stat: amount gained now}.
## See BattleUnit.gain_permanent_stats.
func on_permanent_stats_gained(_unit: BattleUnit, _gains: Dictionary) -> void:
	pass

## Lets a status change the unit's wrack damage against a particular target, like
## modify_wrack_chance does for wrack chance.
func modify_wrack_damage(_unit: BattleUnit, _target: BattleUnit, value: float) -> float:
	return value

## True makes all of the unit's damage skip the target's wards.
func ignores_wards(_unit: BattleUnit) -> bool:
	return false

## True stops the unit from walking. It still attacks enemies already in range.
func blocks_movement(_unit: BattleUnit) -> bool:
	return false

## True while the unit's normal attacks are off (Scour's beam, Glaive's spin, Column and
## Gateway), so it never holds its Gambit to finish an attack that won't come.
## The status still has to keep the attack timer from firing itself.
func blocks_attacks(_unit: BattleUnit) -> bool:
	return false

## True stops the unit from casting its Gambit, even with full charge.
func blocks_gambit(_unit: BattleUnit) -> bool:
	return false

## The stats this status permanently adds, as {Stats.Stat: amount}. Empty for statuses
## that don't. Effects that copy permanent gains (Lordred) read this.
func get_permanent_stat_gains() -> Dictionary:
	return {}


## Called on the unit when `source` damages it: hits that name their dealer (attacks, many
## Hit Effects) and Gambit damage (from BattleUnit.gambit_damage_dealt). `dealt` > 0.
func on_damaged_by(_unit: BattleUnit, _source: BattleUnit, _dealt: float) -> void:
	pass


## Called after the unit takes damage and is still alive: `incoming` is the whole hit
## before any mitigation (Wards, Shields, anything that soaked it), overkill included.
## Damage that arrives already warded (take_warded_damage) counts as it arrives.
## Glorious Quest.
func on_damage_survived(_unit: BattleUnit, _incoming: float) -> void:
	pass


## Called when an enemy's attack reaches the unit, hit or dodged. `dealt` is what it dealt
## (0 if dodged).
func on_attacked(_unit: BattleUnit, _attacker: BattleUnit, _dealt: float) -> void:
	pass

## Lets a status change healing the unit receives, before it's applied.
func modify_healing_received(_unit: BattleUnit, amount: float) -> float:
	return amount

## Lets a status change charge the unit is about to gain.
func modify_charge_gain(_unit: BattleUnit, amount: float) -> float:
	return amount

## On the unit dealing damage: changes ANY damage it deals to `target` (attacks, Gambits,
## Hit Effects, damage over time...). See BattleUnit.damage_bonus.
func modify_damage_against(_unit: BattleUnit, _target: BattleUnit, amount: float) -> float:
	return amount


## On the attacker: changes the damage of a hit it deals to `target`, after wards.
func modify_damage_dealt(_unit: BattleUnit, _target: BattleUnit, amount: float) -> float:
	return amount


## On the attacker: changes the ward `target` uses against this hit.
func modify_target_ward(_unit: BattleUnit, _target: BattleUnit, ward: float, _wrack_level: int) -> float:
	return ward


## On the unit being hit: changes the charge its attacker gains for landing the hit.
func modify_attacker_charge(_unit: BattleUnit, _attacker: BattleUnit, amount: float) -> float:
	return amount


## Called after the unit actually gains charge, with how much it gained.
func on_charge_gained(_unit: BattleUnit, _amount: float) -> void:
	pass

## True lets this kind of effect from the unit wrack (Gambit damage, control and debuff
## effects, or heals and shields).
func lets_wrack(_unit: BattleUnit, _kind: Stats.EffectKind) -> bool:
	return false



## The colour of the unit's melee sword swing. Purely visual.
func modify_swing_color(_unit: BattleUnit, color: Color) -> Color:
	return color

## Changes the unit's Charge Regen per second (Paralegal's passive adds to it).
func modify_charge_regen(_unit: BattleUnit, regen: float) -> float:
	return regen


## The unit plays its Gambit: return true to play something else in its place (the Gambit
## itself then does nothing). Taxman's Bribe.
func replaces_gambit(_unit: BattleUnit) -> bool:
	return false
