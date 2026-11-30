class_name Spellwrack
extends RefCounted
## The Spellwrack keyword: the unit's Gambit damage can Wrack. Each additional instance
## grants PER_EXTRA Wrack Damage on Gambit damage. A Gambit that can Wrack on its own
## (Crommel A2's bolt, Trompero A's ring) counts as one instance for its own damage.
##
## Grant it with Spellwrack.grant(unit) at battle start (WrackPermissionEffect does, for
## Gambit damage). Each instance is its own SpellwrackStatus, so removing one (a Keepsake
## taken off mid-combat) takes that instance away.

const PER_EXTRA := 0.2


## Adds one instance of Spellwrack to `unit`.
static func grant(unit: BattleUnit) -> void:
	unit.add_status(SpellwrackStatus.new())


## How many instances `unit` has (0 for none).
static func instances(unit: BattleUnit) -> int:
	var count := 0
	for status in unit.statuses:
		if status is SpellwrackStatus:
			count += 1
	return count


## Extra Wrack Damage on `unit`'s Gambit damage; `gambit_can_wrack`: that Gambit can Wrack
## on its own (one more instance).
static func extra_wrack_damage(unit: BattleUnit, gambit_can_wrack: bool) -> float:
	var count := instances(unit) + (1 if gambit_can_wrack else 0)
	return maxi(count - 1, 0) * PER_EXTRA


class SpellwrackStatus extends Status:
	func lets_wrack(_unit: BattleUnit, kind: Stats.EffectKind) -> bool:
		return kind == Stats.EffectKind.GAMBIT_DAMAGE
