class_name Determination
extends RefCounted
## The Determination keyword: a bonus that grows as its unit loses health, from nothing at
## full health to all of it at FULL_AT health or below (Merribold, Lordred, Thirsting).
## Statuses that give one should extend DeterminationBonus, so Shared Plight can read them.

## The health share at and below which Determination is at its full value.
const FULL_AT := 0.25
## Meta set on a unit (by Final Stand) whose Determination is doubled below FULL_AT health.
const DOUBLED_META := &"determination_doubled"


## How much of its Determination `unit` has now: 0 at full health, 1 at FULL_AT or below,
## rising evenly in between. With Final Stand, 2 below FULL_AT.
static func share(unit: BattleUnit) -> float:
	if unit == null or unit.max_health <= 0.0:
		return 0.0
	var left := clampf(unit.health / unit.max_health, 0.0, 1.0)
	if left < FULL_AT and unit.has_meta(DOUBLED_META):
		return 2.0
	return clampf((1.0 - left) / (1.0 - FULL_AT), 0.0, 1.0)
