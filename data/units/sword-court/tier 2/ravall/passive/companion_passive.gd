class_name CompanionPassive
extends Passive
## Ravall's passive (Companion) and his upgrades' changes to it. The ally Ravall starts
## combat closest to is his Companion. Hit Effect: he and his Companion each gain Might Per
## Hit Might (and, with Loyal, Ward Per Hit Might Ward and Celerity Ward) for the rest of
## combat, no limit. With no ally the gains are his alone; a dead Companion isn't replaced.
##
## Every Ravall passive is one of these: the base one sets Might Per Hit, and each upgrade
## adds one that sets only what it changes (settings left at their "no change" value keep
## what the others set). They all feed one CompanionLink status on Ravall.

## Base: Might each gains per hit (0 = leave as is).
@export var might_per_hit: float = 0.0
## Loyal (A): Might Ward and Celerity Ward each gains per hit.
@export var ward_per_hit: float = 0.0
## Feral (B): how much of the per-hit gains Ravall and his Companion get (-1 = leave as is).
@export var self_multiplier: float = -1.0
@export var companion_multiplier: float = -1.0
## A1: Determination: this much Celerity, for Ravall and his Companion (each by its own health).
@export var determination_celerity: float = 0.0
## A2: share of all Ravall's damage his Companion heals.
@export var heal_share: float = 0.0
## B1: when his Companion casts its Gambit, he gains full Charge.
@export var charge_on_companion_gambit: bool = false
## B2: when his Companion dies, he gains these for the rest of combat.
@export var death_might: float = 0.0
@export var death_celerity: float = 0.0
@export var death_vampirism: float = 0.0


func on_battle_start(unit: BattleUnit) -> void:
	var link := CompanionLink.of(unit)
	if might_per_hit > 0.0:
		link.might_per_hit = might_per_hit
	link.ward_per_hit += ward_per_hit
	if self_multiplier >= 0.0:
		link.self_multiplier = self_multiplier
	if companion_multiplier >= 0.0:
		link.companion_multiplier = companion_multiplier
	if determination_celerity > 0.0:
		link.add_determination(unit, determination_celerity)
	link.heal_share += heal_share
	link.charge_on_companion_gambit = link.charge_on_companion_gambit or charge_on_companion_gambit
	for pair in [[Stats.Stat.MIGHT, death_might], [Stats.Stat.CELERITY, death_celerity],
			[Stats.Stat.VAMPIRISM, death_vampirism]]:
		if pair[1] > 0.0:
			link.death_gains[pair[0]] = link.death_gains.get(pair[0], 0.0) + pair[1]


## On Ravall all combat: who his Companion is, and everything his passives say to do.
class CompanionLink extends Status:
	const COMPANION_COLOR := Color(0.96, 0.62, 0.55)   # his pale coral red
	var companion = null   # untyped: may be freed
	var might_per_hit := 0.0
	var ward_per_hit := 0.0
	var self_multiplier := 1.0
	var companion_multiplier := 1.0
	var heal_share := 0.0
	var charge_on_companion_gambit := false
	var death_gains := {}   # Stats.Stat -> amount
	var _unit: BattleUnit

	## `unit`'s link, made (choosing his Companion) the first time it's needed.
	static func of(unit: BattleUnit) -> CompanionLink:
		for status in unit.statuses:
			if status is CompanionLink:
				return status
		var link := CompanionLink.new()
		unit.add_status(link)
		return link

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_unit = unit
		companion = _nearest_ally(unit)
		if companion != null:
			companion.gambit_cast.connect(_on_companion_gambit)
			companion.died.connect(_on_companion_died)
			RavallFx.tether(unit, companion)

	## The living ally (not him, not a summon) nearest him now, or null.
	static func _nearest_ally(unit: BattleUnit) -> BattleUnit:
		var best: BattleUnit = null
		var best_dist := INF
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other == null or other == unit or not other.alive or other.team != unit.team or other.is_summon:
				continue
			var dist := float(unit.grid.get_distance(unit.cell, other.cell))
			if dist < best_dist:
				best = other
				best_dist = dist
		return best

	func has_companion() -> bool:
		return is_instance_valid(companion) and companion.alive

	func get_hit_effect(_unit: BattleUnit) -> HitEffect:
		return GainHitEffect.new(self)

	## One hit's gains: to him, and to his Companion while it lives.
	func gain() -> void:
		var gains := {Stats.Stat.MIGHT: might_per_hit}
		if ward_per_hit > 0.0:
			gains[Stats.Stat.MIGHT_WARD] = ward_per_hit
			gains[Stats.Stat.CELERITY_WARD] = ward_per_hit
		if is_instance_valid(_unit) and _unit.alive and self_multiplier > 0.0:
			StackedGains.of(_unit).add(_unit, gains, self_multiplier)
		if has_companion() and companion_multiplier > 0.0:
			StackedGains.of(companion).add(companion, gains, companion_multiplier)

	## A1: Determination Celerity for him and his Companion.
	func add_determination(unit: BattleUnit, amount: float) -> void:
		unit.add_status(DeterminationCelerity.new(amount))
		if has_companion():
			companion.add_status(DeterminationCelerity.new(amount))

	## A2: his Companion heals for a share of all his damage.
	func on_damage_landed(unit: BattleUnit, _target: BattleUnit, dealt: float) -> void:
		if heal_share > 0.0 and dealt > 0.0 and has_companion():
			companion.heal(dealt * heal_share, unit.get_instance_id(), true, false, "Companion")

	func _on_companion_gambit(_who: BattleUnit) -> void:
		if charge_on_companion_gambit and is_instance_valid(_unit) and _unit.alive and _unit.active:
			_unit.grant_charge(_unit.max_charge)

	func _on_companion_died(_who: BattleUnit) -> void:
		if death_gains.is_empty() or not is_instance_valid(_unit) or not _unit.alive or not _unit.active:
			return
		for stat in death_gains:
			_unit.add_status(PermanentStatStatus.new(stat, death_gains[stat]))

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(companion):
			if companion.gambit_cast.is_connected(_on_companion_gambit):
				companion.gambit_cast.disconnect(_on_companion_gambit)
			if companion.died.is_connected(_on_companion_died):
				companion.died.disconnect(_on_companion_died)


## Ravall's Hit Effect: the gains for him and his Companion.
class GainHitEffect extends HitEffect:
	var link: CompanionLink

	func _init(p_link: CompanionLink) -> void:
		link = p_link

	func apply(_target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		link.gain()


## Every Companion gain a unit has this combat, added up in one status (no limit, so not
## one status per hit). Counts as gaining permanent stats each time it grows.
class StackedGains extends PermanentStatStatus:
	var totals := {}   # Stats.Stat -> amount

	static func of(unit: BattleUnit) -> StackedGains:
		for status in unit.statuses:
			if status is StackedGains:
				return status
		var stack := StackedGains.new(Stats.Stat.MIGHT, 0.0)
		unit.add_status(stack)
		return stack

	func add(unit: BattleUnit, gains: Dictionary, multiplier: float) -> void:
		var grown := {}
		for stat in gains:
			grown[stat] = gains[stat] * multiplier
			totals[stat] = totals.get(stat, 0.0) + grown[stat]
		unit.gain_permanent_stats(grown)

	func modify_stat(_unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		return value + totals.get(which, 0.0)

	func get_permanent_stat_gains() -> Dictionary:
		return totals.duplicate()


## A1: Determination: up to Amount Celerity, full at 25% health or below.
class DeterminationCelerity extends Status:
	var amount := 0.0

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.CELERITY:
			return value + amount * Determination.share(unit)
		return value
