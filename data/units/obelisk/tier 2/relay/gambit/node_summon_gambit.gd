class_name NodeSummonGambit
extends Gambit
## Relay's base Gambit: sends out a data packet that unfolds into a Node (a Construct with
## its own fixed stats, a range-2 Might attack and the Line Shot Gambit) in the free cell
## nearest Relay. With Max Nodes of its Nodes already alive, it instead gives all of them
## full Charge.

const UNIT_SCENE := preload("uid://b3w2tay7iu387")   # scenes/battle_unit.tscn
## The meta a Node carries: the instance id of the Relay that made it.
const NODE_META := "relay_node"

@export var node_profile: UnitData
@export var max_nodes: int = 3


func can_use(caster: BattleUnit) -> bool:
	return node_profile != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var nodes := nodes_of(caster)
	if nodes.size() >= max_nodes:
		for node in nodes:
			node.fill_charge()
		if KeepsakeVfx.enabled():
			var links := ChargeLinks.new()
			links.relay = caster
			links.nodes = nodes
			links.z_index = 11
			caster.get_parent().add_child(links)
		caster.show_float_text("Charge Up", RelayCopyPassive.LIGHT)
		return
	var cells := Replicator.free_cells_near(caster.grid, caster.cell, 1)
	if cells.is_empty():
		return
	summon(caster, cells[0])


## Relay's living Nodes.
static func nodes_of(caster: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	for n in caster.get_tree().get_nodes_in_group("units"):
		var unit := n as BattleUnit
		if unit != null and unit.alive and int(unit.get_meta(NODE_META, 0)) == caster.get_instance_id():
			found.append(unit)
	return found


func summon(caster: BattleUnit, cell: Vector2i) -> void:
	var node := UNIT_SCENE.instantiate() as BattleUnit
	node.setup_as_profile_summon(node_profile, caster, 0.0)
	node.summon_keeps_gambit = true
	node._summon_max_health = node_profile.max_health
	for stat in Stats.Stat.values():
		node._summon_stats[stat] = node_profile.get_base_stat(stat)
	GambitPower.summon_stats(caster, node._summon_stats)   # Gambit Power: stronger Nodes
	node.set_meta(NODE_META, caster.get_instance_id())
	caster.get_parent().add_child(node)
	node.place_at(cell)
	caster.get_tree().call_group("battle_manager", "add_summon", node)
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	node.charge = 0.0
	if KeepsakeVfx.enabled():
		var packet := SummonPacket.new()
		packet.start = caster.global_position + Vector2(0, -10)
		packet.end = node.global_position
		packet.z_index = 12
		caster.get_parent().add_child(packet)
		packet.global_position = Vector2.ZERO
		node.scale = Vector2(0.01, 0.01)
		var tween := node.create_tween()
		tween.tween_interval(SummonPacket.FLIGHT)
		tween.tween_property(node, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	caster.show_float_text("Node", RelayCopyPassive.LIGHT)


## The packet flying from Relay to where the Node unfolds.
class SummonPacket extends Node2D:
	const FLIGHT := 0.3
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= FLIGHT:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _age / FLIGHT
		var at := start.lerp(end, t) + Vector2(0, -sin(t * PI) * 30.0)
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), RelayCopyPassive.COLOR)
		draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), RelayCopyPassive.LIGHT)


## With all its Nodes out: orange lines from Relay to each Node, fading.
class ChargeLinks extends Node2D:
	const TIME := 0.6
	var relay   # untyped: may be freed
	var nodes: Array = []
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(relay):
			return
		var fade := 1.0 - _age / TIME
		var from := to_local(relay.global_position)
		for node in nodes:
			if is_instance_valid(node):
				draw_line(from, to_local(node.global_position), Color(RelayCopyPassive.COLOR, fade), 2.0, true)
				draw_circle(to_local(node.global_position), 4.0 + 8.0 * (1.0 - fade), Color(RelayCopyPassive.LIGHT, 0.5 * fade))
