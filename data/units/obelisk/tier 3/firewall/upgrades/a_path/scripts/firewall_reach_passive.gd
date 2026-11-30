class_name FirewallReachPassive
extends Passive
## Firewall A (Frontloaded): its passive's share of allies' damage has no range limit.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Reach.new())


class Reach extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false
