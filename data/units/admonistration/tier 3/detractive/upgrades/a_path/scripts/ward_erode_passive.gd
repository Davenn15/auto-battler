class_name WardErodePassive
extends Passive
## Detractive A2: his attacks gain Hit Effect: Break the target's lowest Ward by Amount for
## the rest of combat. They add up.

@export var amount: float = 2.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ErodeStatus.new(amount))


class ErodeStatus extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(_unit: BattleUnit) -> HitEffect:
		return ErodeHit.new(amount)


class ErodeHit extends HitEffect:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(target) or not target.alive:
			return
		var ward: Stats.Stat = Stats.WARD_FOR_TYPE[WeakestWardPassive.weakest_type(target)]
		for status in target.statuses:
			if status is ErodedStatus:
				status.add(ward, amount)
				return
		var eroded := ErodedStatus.new()
		target.add_status(eroded)
		eroded.add(ward, amount)


## Wards Broken for the rest of combat by Detractive A2.
class ErodedStatus extends Status:
	var cuts := {}   # Ward stat -> amount

	func add(ward: Stats.Stat, value: float) -> void:
		cuts[ward] = cuts.get(ward, 0.0) + value

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value - cuts.get(stat, 0.0)
