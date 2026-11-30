class_name EchoListenerPassive
extends Passive
## Relay B: listens for every Gambit its allies play, for RelayEchoGambit to copy. Remembers
## the last one, and every one played since Relay's last cast with its Charge cost (the
## caster's max Charge). Other Relays' echoes aren't heard (no echoing an echo).


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Listener.new())


static func of(unit: BattleUnit) -> Listener:
	for status in unit.statuses:
		if status is Listener:
			return status
	return null


class Listener extends Status:
	const RECHECK := 0.25
	var last = null                 # {gambit, from, cost}
	var heard_since: Array = []     # the same, since Relay's last cast
	var casts := 0
	var _holder   # untyped
	var _watching := {}
	var _recheck := 0.0

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active:
			return
		_recheck -= delta
		if _recheck > 0.0:
			return
		_recheck = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if not _watching.has(ally.get_instance_id()):
				_watching[ally.get_instance_id()] = true
				ally.gambit_played.connect(_on_ally_played)

	func _on_ally_played(ally: BattleUnit) -> void:
		if not is_instance_valid(_holder) or not _holder.alive or ally.gambit == null or ally.gambit is RelayEchoGambit:
			return
		var heard := {"gambit": ally.gambit, "from": ally.global_position, "cost": ally.max_charge}
		last = heard
		heard_since.append(heard)
