class_name Determination
extends RefCounted
## The Determination keyword: a bonus that grows as its unit loses health, from nothing at
## full health to all of it at FULL_AT health or below (Merribold, Lordred, Thirsting).

## The health share at and below which Determination is at its full value.
const FULL_AT := 0.25


## How much of its Determination `unit` has now: 0 at full health, 1 at FULL_AT or below,
## rising evenly in between.
static func share(unit: BattleUnit) -> float:
	if unit == null or unit.max_health <= 0.0:
		return 0.0
	var missing := 1.0 - clampf(unit.health / unit.max_health, 0.0, 1.0)
	return clampf(missing / (1.0 - FULL_AT), 0.0, 1.0)
