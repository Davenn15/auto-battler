class_name SoulOrbGambit
extends Gambit
## Dorrigan B (Soulsworn)'s First Gambit: sends her soul orb to circle the ally being
## targeted by the most enemies (ties: the most health; never Dorrigan unless she's alone).
## While it circles them they have Ward Insight Ward and Celerity Ward and Parry Chance to
## Parry attacks (melee too: they take only part of the hit and the rest goes back at the
## attacker). Casting it again while it's out keeps it where it is and shields that ally
## (Shield + Shield Insight Scaling x her Insight, until broken). If the orbed ally dies, the orb
## jumps at once to the most-targeted ally then. B2: the orbed ally also has Immovability
## and Vampirism.

@export var ward: float = 50.0
@export var parry_chance: float = 0.5
@export var shield: float = 150.0
@export var shield_insight_scaling: float = 0.5   # times her Insight
## B2: Immovability and Vampirism the orbed ally has.
@export var immovability: float = 0.0
@export var vampirism: float = 0.0

const WARDS := [Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]
const PARRY_COLOR := Color(0.85, 0.85, 0.95)


func can_use(caster: BattleUnit) -> bool:
	return best_ally(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var tracker := DorriganTracker.of(caster)
	if is_instance_valid(tracker.orbed) and tracker.orbed.alive:
		var amount := Stats.scaled(shield, shield_insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
		tracker.orbed.add_shield(amount, INF, caster.get_instance_id(), false, true, self)
		BattleUnit.gambit_affected(caster, tracker.orbed)
		return
	send_orb(caster, best_ally(caster))


## Puts the orb on `ally` (null: nowhere to go).
func send_orb(caster: BattleUnit, ally: BattleUnit) -> void:
	var tracker := DorriganTracker.of(caster)
	tracker.orbed = ally
	if ally == null:
		return
	ally.add_status(SoulOrbStatus.new(caster, self))
	BattleUnit.gambit_affected(caster, ally)


## The living ally (not her, unless she's alone) that the most living enemies are targeting
## now. Ties go to the one with the most health.
static func best_ally(caster: BattleUnit, skip: BattleUnit = null) -> BattleUnit:
	var targeted := {}   # ally -> enemies targeting it
	var units := caster.get_tree().get_nodes_in_group("units")
	for node in units:
		var enemy := node as BattleUnit
		if enemy != null and enemy.alive and enemy.team != caster.team and is_instance_valid(enemy.target):
			targeted[enemy.target] = targeted.get(enemy.target, 0) + 1
	var best: BattleUnit = null
	var best_count := -1
	for node in units:
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team != caster.team or unit == caster or unit == skip:
			continue
		var count: int = targeted.get(unit, 0)
		if count > best_count or (count == best_count and unit.health > best.health):
			best = unit
			best_count = count
	if best == null and caster.alive and caster != skip:
		best = caster
	return best


## On the orbed ally: the orb, its Wards, Parry and B2's stats, and the jump when it dies.
class SoulOrbStatus extends Status:
	var caster_id := 0
	var gambit: SoulOrbGambit
	var _orb: Node2D

	func _init(p_caster: BattleUnit, p_gambit: SoulOrbGambit) -> void:
		caster_id = p_caster.get_instance_id()
		gambit = p_gambit
		source_name = p_gambit.gambit_name

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if KeepsakeVfx.enabled():
			var orb := DorriganFx.SoulOrb.new()
			orb.unit = unit
			unit.add_child(orb)
			_orb = orb

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_orb):
			_orb.queue_free()

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat in SoulOrbGambit.WARDS:
			return value + gambit.ward
		if stat == Stats.Stat.IMMOVABILITY:
			return value + gambit.immovability
		if stat == Stats.Stat.VAMPIRISM:
			return value + gambit.vampirism
		return value

	## A projectile attack: Parry it (takes part, sends the rest back at the shooter).
	func try_reflect(unit: BattleUnit, projectile: Projectile) -> bool:
		if not projectile.is_attack or CombatRng.randf() >= gambit.parry_chance:
			return false
		if not projectile.reflect(unit, unit.get_stat(Stats.Stat.WRACK_CHANCE)):
			return false
		unit.show_float_text("Parry", SoulOrbGambit.PARRY_COLOR)
		return true

	## A melee attack: Parry it (BattleUnit takes part and sends the rest back).
	func try_parry_melee(unit: BattleUnit, _attacker: BattleUnit) -> bool:
		if CombatRng.randf() >= gambit.parry_chance:
			return false
		unit.show_float_text("Parry", SoulOrbGambit.PARRY_COLOR)
		return true

	func on_death(unit: BattleUnit) -> void:
		if is_instance_valid(_orb):
			_orb.queue_free()
		var caster := instance_from_id(caster_id) as BattleUnit
		if not is_instance_valid(caster) or not caster.alive:
			return
		var tracker := DorriganTracker.find(caster)
		if tracker == null or tracker.orbed != unit:
			return
		gambit.send_orb(caster, SoulOrbGambit.best_ally(caster, unit))
