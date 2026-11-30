class_name AdaptiveEffect
extends Passive
## Relay's hero Ascension (Adaptive): after Relay plays its Gambit, it also plays the
## cheapest Gambit (by its caster's Charge cost) that an enemy played since Relay's last
## Gambit, as if Relay had it. Gambits it can't use right now (no target, etc.) are skipped
## for the next cheapest. Expect odd cases with Gambits that lean on their own unit's setup.


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(AdaptiveStatus.new())


class AdaptiveStatus extends Status:
	## Enemy Gambits played since Relay's last Gambit: [{"gambit": Gambit, "cost": float}].
	var seen: Array = []
	var _watched := {}   # instance ids of enemies being listened to
	var _copying := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		# Listen to every enemy, summons that appear mid-fight too.
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other != null and other.team != unit.team and not _watched.has(other.get_instance_id()):
				_watched[other.get_instance_id()] = true
				other.gambit_played.connect(_on_enemy_gambit)

	func _on_enemy_gambit(enemy: BattleUnit) -> void:
		if enemy.gambit != null:
			seen.append({"gambit": enemy.gambit, "cost": enemy.max_charge})

	func on_gambit_finished(unit: BattleUnit) -> void:
		if _copying or not unit.alive:
			return
		var options := seen.duplicate()
		seen.clear()
		options.sort_custom(func(a, b): return a["cost"] < b["cost"])
		for option in options:
			var copied: Gambit = option["gambit"]
			if copied == null or copied == unit.gambit or not copied.can_use(unit):
				continue
			_play(unit, copied)
			return

	func _play(unit: BattleUnit, copied: Gambit) -> void:
		_copying = true
		var before := unit.statuses.duplicate()
		var label := DamageSource.name_of(copied, unit.get_instance_id())
		unit.show_float_text("Adaptive: %s" % label, BattleUnit.CHARGE_COLOR)
		BattleUnit.origin = "Adaptive: %s" % label
		copied.execute(unit)
		BattleUnit.origin = ""
		for status in unit.statuses:
			if not before.has(status):
				status.from_gambit = true
		_copying = false
