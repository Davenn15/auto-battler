class_name RampagingGambit
extends Gambit
## Fydd and Fain's Gambit: they Rampage for Duration seconds, gaining Celerity, with every
## Buff Tally bonus bigger by Amplify, and each attack going at a random enemy in their
## attack range (the nearest if none is). The first time a Rampage ends each combat, they
## gain Glory if they're alive. A2: Immovability while it lasts.

@export var duration: float = 5.0
@export var celerity: float = 60.0
@export var amplify: float = 0.5
## A2: Immovability during the Rampage.
@export var immovability: float = 0.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	for status in caster.statuses:
		if status is RampageStatus:
			status.left = duration   # a Rampage already running starts over
			return
	caster.add_status(RampageStatus.new(self))


## A random living enemy within `unit`'s attack range, or null if none is.
static func random_in_range(unit: BattleUnit) -> BattleUnit:
	var options: Array = []
	for node in unit.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy != null and enemy.alive and enemy.team != unit.team and unit._is_valid_target(enemy) \
				and unit.grid.get_distance(unit.cell, enemy.cell) <= unit.attack_range:
			options.append(enemy)
	return CombatRng.pick(options) if not options.is_empty() else null


class RampageStatus extends Status:
	const COLOR := Color(0.85, 0.25, 0.2)
	var gambit: RampagingGambit
	var left := 0.0

	func _init(p_gambit: RampagingGambit) -> void:
		gambit = p_gambit
		left = p_gambit.duration
		source_name = p_gambit.gambit_name

	func on_applied(unit: BattleUnit) -> void:
		BuffTallyPassive.TallyStatus.of(unit).amplify = gambit.amplify
		_retarget(unit)

	func on_removed(unit: BattleUnit) -> void:
		BuffTallyPassive.TallyStatus.of(unit).amplify = 0.0

	func tick(unit: BattleUnit, delta: float) -> void:
		left -= delta
		if left > 0.0:
			return
		unit.remove_status(self)
		var tally := BuffTallyPassive.TallyStatus.of(unit)
		if unit.alive and unit.active and not tally.rampage_glory_given:
			tally.rampage_glory_given = true
			unit.gain_glory()

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.CELERITY:
			return value + gambit.celerity
		if stat == Stats.Stat.IMMOVABILITY:
			return value + gambit.immovability
		return value

	## After each attack the next one goes at a random enemy in range.
	func on_attack(unit: BattleUnit) -> void:
		_retarget(unit)

	func modify_target_choice(unit: BattleUnit, choice: BattleUnit, exclude: BattleUnit) -> BattleUnit:
		var pick := RampagingGambit.random_in_range(unit)
		return pick if pick != null and pick != exclude else choice

	func _retarget(unit: BattleUnit) -> void:
		var pick := RampagingGambit.random_in_range(unit)
		if pick != null:
			unit.target = pick
