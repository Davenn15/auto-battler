class_name ApprenticeshipEffect
extends Passive
## An Ascension effect (Sword Court, Apprenticeship): whenever a unit in the army gains
## Glory, a random ally with the least Glory (earlier fights and this one) also gains
## Glory. Army units only, on both ends: summons never get it or set it off. Glory it gives
## never sets it off again (no chain through the army), but anything else that Glory sets
## off still happens (Exultation, Gilded Aegis, Lordred's Glory Echo).


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(ApprenticeStatus.new())


class ApprenticeStatus extends Status:
	## The unit Apprenticeship is giving Glory to right now: its own status skips that
	## Glory, so it doesn't pass it on.
	static var _receiving_id := 0

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_glory_gained(unit: BattleUnit) -> void:
		if unit.get_instance_id() == _receiving_id:
			_receiving_id = 0   # this Glory came from Apprenticeship
			return
		var ally := _least_glory_ally(unit)
		if ally == null:
			return
		_receiving_id = ally.get_instance_id()
		ally.gain_glory()
		_receiving_id = 0

	## A random living army ally (not `unit`) among those with the least Glory.
	static func _least_glory_ally(unit: BattleUnit) -> BattleUnit:
		var least: Array = []
		var fewest := 0
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or ally.team != unit.team or not ally.alive or ally.is_summon:
				continue
			var total := ally.glory + ally.glory_gained
			if least.is_empty() or total < fewest:
				least = [ally]
				fewest = total
			elif total == fewest:
				least.append(ally)
		if least.is_empty():
			return null
		# Same order on every computer before the random pick, so fights replay the same.
		least.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
		return CombatRng.pick(least)
