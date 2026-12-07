class_name GreatCoilingEffect
extends Passive
## An Ascension effect (Obelisk, The Great Coiling; the whole army): every Interval seconds of
## combat, every enemy is Coiled for Duration seconds. Timed by the fight's clock
## (BattleManager.combat_time), not by any one unit, so it keeps its beat when units die or
## are summoned: each pulse happens once per army, by whichever of its units ticks first.

@export var interval: float = 15.0
@export var duration: float = 2.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(GreatCoilingStatus.new(self))


class GreatCoilingStatus extends Status:
	var effect: GreatCoilingEffect

	func _init(p_effect: GreatCoilingEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not unit.alive or effect.interval <= 0.0:
			return
		var manager := unit.get_tree().get_first_node_in_group("battle_manager") as BattleManager
		if manager == null:
			return
		var pulses := floori(manager.combat_time / effect.interval)
		var books: Dictionary = manager.get_meta(&"great_coiling", {})   # "<effect>:<team>" -> [pulses done, when the last was]
		manager.set_meta(&"great_coiling", books)
		var key := "%d:%d" % [effect.get_instance_id(), unit.team]
		var done: Array = books.get(key, [0, 0.0])
		if manager.combat_time < done[1]:
			done = [0, 0.0]   # the clock went back: a new fight on the same manager
		if pulses <= done[0]:
			books[key] = done
			return
		books[key] = [pulses, manager.combat_time]   # this army's pulse is done, whoever does it
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy != null and enemy.alive and enemy.active and enemy.team != unit.team:
				Coil.apply(enemy, effect.duration, null, Coil.HINDER_SHARE, unit.team)   # its army's Coils (Winding Wires spreads them)
