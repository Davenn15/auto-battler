class_name BattleArena
extends RefCounted
## Fights two saved armies without a screen, for simulations: the computer opponent
## testing its plans (scenes/ai_eval.tscn) and the match simulator. `host` should be a
## node used only for this: everything under it is cleared before and after each fight.

## True to also measure each army unit's damage, support and tanking (the real match
## simulator's combats; see UnitStatTracker). Off for the computer's test battles.
static var track_units := false


## `bottom` stands as team 1 on its own half; `top` is team 2, mirrored onto the far half,
## the same layout as a real combat. A fight still going after `time_limit` seconds is a
## draw. Returns {winner: 1, 2 or 0 for a draw, bottom_aura, top_aura, time}: the Aura of
## each side's surviving units, and gains: what each side gained for the rest of the match
## (see ArmySpawner.collect_match_gains). Each side's Ascensions, if any, go to all its units.
## With track_units, also unit_stats: {team: {army index: {damage, support, tank}}}.
static func fight(host: Node, bottom: Array[ArmyUnit], top: Array[ArmyUnit], time_limit: float, combat_seed: int = -1,
		bottom_ascensions: Array[Ascension] = [], top_ascensions: Array[Ascension] = []) -> Dictionary:
	clear(host)
	var grid := BattleGrid.new()
	grid.show_debug = false
	host.add_child(grid)
	var manager := BattleManager.new()
	manager.auto_start = false
	manager.combat_seed = combat_seed
	host.add_child(manager)
	var tracker: UnitStatTracker = null
	if track_units:
		tracker = UnitStatTracker.new()
		host.add_child(tracker)
	var spawned := {1: ArmySpawner.spawn(bottom, 1, false, host, bottom_ascensions),
			2: ArmySpawner.spawn(top, 2, true, host, top_ascensions)}
	var where := {}   # unit instance id -> [team, army index]
	for team in spawned:
		for unit in spawned[team]:
			where[unit.get_instance_id()] = [team, unit.get_meta("army_index", -1)]
	var tree := host.get_tree()
	await tree.physics_frame
	var state := {"over": false, "winner": 0}
	manager.battle_ended.connect(func(w):
		state["over"] = true
		state["winner"] = maxi(w, 0)
	)
	manager.start_battle()
	var elapsed := 0.0
	var steps := 0
	while not state["over"] and elapsed < time_limit:
		await tree.physics_frame
		elapsed += 1.0 / 60.0
		steps += 1
	if not state["over"]:
		for node in tree.get_nodes_in_group("units"):
			(node as BattleUnit).stop_combat()
	var result := {"winner": state["winner"], "time": elapsed,
			"bottom_aura": ArmySpawner.surviving_aura(tree, 1), "top_aura": ArmySpawner.surviving_aura(tree, 2),
			"fingerprint": fingerprint(tree, steps), "gains": ArmySpawner.collect_match_gains(tree)}
	if tracker != null:
		result["unit_stats"] = tracker.by_army(where)
	clear(host)
	return result


## A short code summing up how a fight ended: every unit's team, name, cell and health
## (dead units included), plus how many physics steps it took. Two computers that played
## the same fight get the same code; any difference means the fights drifted apart.
static func fingerprint(tree: SceneTree, steps: int) -> String:
	var parts := PackedStringArray([str(steps)])
	for node in tree.get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null:
			continue
		var name: String = unit.data.display_name if unit.data != null else str(unit.name)
		parts.append("%d|%s|%d,%d|%.3f" % [unit.team, name, unit.cell.x, unit.cell.y, unit.health])
	return "|".join(parts).md5_text().substr(0, 12)


static func clear(host: Node) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()


## Per-unit totals for one fight, kept like the damage meter keeps them (it answers the same
## "damage_tracker" calls): damage dealt (a summon's counts for its summoner), support
## (healing plus shielding given) and tank (health lost plus shield soaked).
class UnitStatTracker extends Node:
	var _stats := {}   # unit instance id -> {damage, support, tank}

	func _ready() -> void:
		add_to_group("damage_tracker")

	func _add(unit_id: int, key: String, amount: float) -> void:
		if amount <= 0.0:
			return
		var entry: Dictionary = _stats.get(unit_id, {"damage": 0.0, "support": 0.0, "tank": 0.0})
		entry[key] += amount
		_stats[unit_id] = entry

	func record_damage(unit_id: int, amount: float, _lifesteal: bool = true, _source = null) -> void:
		_add(unit_id, "damage", amount)

	func record_healing(unit_id: int, amount: float, _source = null) -> void:
		_add(unit_id, "support", amount)

	func record_shielding(unit_id: int, amount: float, _source = null) -> void:
		_add(unit_id, "support", amount)

	func record_taken(unit_id: int, amount: float, _damage_type: int) -> void:
		_add(unit_id, "tank", amount)

	## {team: {army index: {damage, support, tank}}} for the army units in `where`.
	func by_army(where: Dictionary) -> Dictionary:
		var result := {1: {}, 2: {}}
		for id in where:
			var spot: Array = where[id]
			var entry: Dictionary = _stats.get(id, {"damage": 0.0, "support": 0.0, "tank": 0.0})
			result[spot[0]][spot[1]] = {"damage": snappedf(entry["damage"], 0.1),
					"support": snappedf(entry["support"], 0.1), "tank": snappedf(entry["tank"], 0.1)}
		return result
