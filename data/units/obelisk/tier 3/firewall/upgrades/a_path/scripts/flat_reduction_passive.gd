class_name FlatReductionPassive
extends Passive
## Firewall A2: every direct hit it takes (attacks, Gambit hits, splashes; not damage over
## time) is Amount lower, after Wards. Pure Damage can't be reduced, so it's skipped.

@export var amount: float = 10.0


func on_battle_start(unit: BattleUnit) -> void:
	var status := Reduction.new(amount)
	unit.add_status(status)
	unit.move_status_to_front(status)   # before its shields soak the hit


class Reduction extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func reduces_damage(_unit: BattleUnit) -> bool:
		return true

	func modify_incoming_damage(unit: BattleUnit, damage: float) -> float:
		if not unit.incoming_is_hit:
			return damage
		return maxf(damage - amount, 0.0)
