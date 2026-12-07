class_name DeterminationBonus
extends Status
## A Determination bonus (see Determination): `bonuses` at full strength, scaled by how
## much Determination the unit has now. Every Determination status extends this, so Shared
## Plight can read them all. Keys are Stats.Stat values, or REGEN (health regen per second)
## and PARRY (chance to Parry every attack).

const REGEN := -1
const PARRY := -2
const PARRY_COLOR := Color(0.85, 0.85, 0.95)

var bonuses := {}


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


## Its bonuses as they are now: {key: amount}.
func current(unit: BattleUnit) -> Dictionary:
	var share := Determination.share(unit)
	var out := {}
	for key in bonuses:
		out[key] = bonuses[key] * share
	return out


func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
	if bonuses.has(stat):
		return value + bonuses[stat] * Determination.share(unit)
	return value


func modify_health_regen(unit: BattleUnit, regen: float) -> float:
	if bonuses.has(REGEN):
		return regen + bonuses[REGEN] * Determination.share(unit)
	return regen


func try_reflect(unit: BattleUnit, projectile: Projectile) -> bool:
	if not bonuses.has(PARRY):
		return false
	return DeterminationBonus.parry_shot(unit, projectile, bonuses[PARRY] * Determination.share(unit))


func try_parry_melee(unit: BattleUnit, _attacker: BattleUnit) -> bool:
	if not bonuses.has(PARRY):
		return false
	return DeterminationBonus.parry_swing(unit, bonuses[PARRY] * Determination.share(unit))


## A projectile attack Parried at `chance`: it takes part and sends the rest back.
static func parry_shot(unit: BattleUnit, projectile: Projectile, chance: float) -> bool:
	if chance <= 0.0 or not projectile.is_attack or CombatRng.randf() >= chance:
		return false
	if not projectile.reflect(unit, unit.get_stat(Stats.Stat.WRACK_CHANCE)):
		return false
	unit.show_float_text("Parry", PARRY_COLOR)
	return true


## A melee attack Parried at `chance` (BattleUnit takes part and sends the rest back).
static func parry_swing(unit: BattleUnit, chance: float) -> bool:
	if chance <= 0.0 or CombatRng.randf() >= chance:
		return false
	unit.show_float_text("Parry", PARRY_COLOR)
	return true
