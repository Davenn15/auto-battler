class_name WeakestWardPassive
extends Passive
## Detractive's passive: his attacks always deal the damage type of the target's lowest Ward
## (one of the lowest at random when they're tied).


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(WeakestWardStatus.new())


## The damage type matching `target`'s lowest Ward; ties are picked at random.
static func weakest_type(target: BattleUnit) -> int:
	var best := INF
	var tied: Array = []
	for damage_type in Stats.WARD_FOR_TYPE:
		var ward := target.get_stat(Stats.WARD_FOR_TYPE[damage_type])
		if ward < best - 0.001:
			best = ward
			tied = [damage_type]
		elif absf(ward - best) <= 0.001:
			tied.append(damage_type)
	return tied[0] if tied.size() == 1 else CombatRng.pick(tied)


class WeakestWardStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_attack_type_against(_unit: BattleUnit, against: BattleUnit, damage_type: int) -> int:
		if damage_type == Stats.DamageType.PURE:
			return damage_type
		return WeakestWardPassive.weakest_type(against)
