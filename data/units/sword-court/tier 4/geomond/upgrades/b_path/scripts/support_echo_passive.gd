class_name SupportEchoPassive
extends Passive
## Geomond B2: whenever an ally within Range Cells gains a Shield or is Bolstered during
## combat, he gains Share of it too, for Duration seconds. Copies never copy again (two
## Geomonds can't echo each other forever), and his own Shields and Bolsters aren't copied.

@export var share: float = 0.5
@export var duration: float = 4.0
@export var range_cells: int = 3


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(EchoStatus.new(self))


class EchoStatus extends Status:
	const RECHECK := 0.25   # seconds between looking for allies to listen to
	## Bolsters this close together from the same source share one copy (and one burst of motes).
	const MOTE_GAP := 0.5
	## True while a copy is being added, so it doesn't set off any copying itself.
	static var _echoing := false

	var passive: SupportEchoPassive
	var _holder   # untyped: may be freed
	var _listening: Dictionary = {}
	var _timer := 0.0
	var _motes_at := {}   # ally id -> combat time of its last motes

	func _init(p_passive: SupportEchoPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, delta: float) -> void:
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or ally.team != unit.team or not ally.alive:
				continue
			if not _listening.has(ally.get_instance_id()):
				_listening[ally.get_instance_id()] = true
				ally.status_added.connect(_on_ally_status)
				ally.wards_bolstered.connect(_on_ally_bolstered)

	func _in_reach(ally: BattleUnit) -> bool:
		if EchoStatus._echoing or not is_instance_valid(_holder) or not _holder.alive or not _holder.active:
			return false
		return is_instance_valid(ally) and ally.grid != null \
				and ally.grid.get_distance(ally.cell, _holder.cell) <= passive.range_cells

	## Shields: copied as they're added.
	func _on_ally_status(ally: BattleUnit, status: Status) -> void:
		if not (status is ShieldStatus) or not _in_reach(ally):
			return
		var amount: float = status.shield * passive.share
		if amount <= 0.0:
			return
		EchoStatus._echoing = true
		_holder.add_shield(amount, passive.duration, _holder.get_instance_id(), false, false, self)
		EchoStatus._echoing = false
		_motes(ally)

	## Bolsters: each one copied for Duration (a copy, EchoWards, never copies again).
	func _on_ally_bolstered(ally: BattleUnit, stat: Stats.Stat, amount: float, source: Status) -> void:
		if source is EchoWards or not _in_reach(ally):
			return
		EchoStatus._echoing = true
		EchoWards.add(_holder, stat, amount * passive.share, passive.duration)
		EchoStatus._echoing = false
		_motes(ally)

	func _motes(ally: BattleUnit) -> void:
		var now: float = _holder._combat_time
		var id := ally.get_instance_id()
		if now - _motes_at.get(id, -INF) < MOTE_GAP:
			return
		_motes_at[id] = now
		GeomondFx.motes(ally, _holder)


## Geomond's copied Bolsters: one per unit, each copy timed on its own (a timed Bolster).
class EchoWards extends Status:
	var _copies := []   # [stat, amount, seconds left]

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	static func add(unit: BattleUnit, stat: Stats.Stat, amount: float, duration: float) -> void:
		var echo: EchoWards = null
		for status in unit.statuses:
			if status is EchoWards:
				echo = status
				break
		if echo == null:
			echo = EchoWards.new()
			unit.add_status(echo)
		echo._copies.append([stat, amount, duration])

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		for copy in _copies:
			if copy[0] == stat:
				value += copy[1]
		return value

	func tick(unit: BattleUnit, delta: float) -> void:
		for copy in _copies:
			copy[2] -= delta
		_copies = _copies.filter(func(c): return c[2] > 0.0)
		if _copies.is_empty():
			unit.remove_status(self)
