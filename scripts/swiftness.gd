class_name Swiftness
extends RefCounted
## The Swiftness keyword: the unit can still Attack while casting its Gambit (the cast
## time only; Gambits that hold it afterwards, like channels and dashes, still stop its
## attacks), and playing its Gambit doesn't reset its attack cooldown, so it keeps
## attacking non-stop. Each additional instance grants CELERITY_PER_EXTRA Celerity.
##
## Grant it with Swiftness.grant(unit) at battle start (SwiftnessEffect does). Each
## instance is its own SwiftnessStatus (so removing one, as a Keepsake taken off mid-combat
## does, takes that instance away); the first one adds the Celerity for the rest.

const CELERITY_PER_EXTRA := 20.0


## Adds one instance of Swiftness to `unit`.
static func grant(unit: BattleUnit) -> void:
	unit.add_status(SwiftnessStatus.new())


## How many instances `unit` has (0 for none).
static func instances(unit: BattleUnit) -> int:
	var count := 0
	for status in unit.statuses:
		if status is SwiftnessStatus:
			count += 1
	return count


static func has(unit: BattleUnit) -> bool:
	return instances(unit) > 0


class SwiftnessStatus extends Status:
	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat != Stats.Stat.CELERITY:
			return value
		# Only the first instance adds it, for all the extra ones.
		for status in unit.statuses:
			if status is SwiftnessStatus:
				if status != self:
					return value
				break
		return value + (Swiftness.instances(unit) - 1) * Swiftness.CELERITY_PER_EXTRA
