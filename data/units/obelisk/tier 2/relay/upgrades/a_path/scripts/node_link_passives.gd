class_name NodeLinkPassive
extends Passive
## Relay's A path: each upgrade adds one of these, and each gives every Node Relay summons
## (as it joins the fight) a status of its own:
##   A  (Voltage > 0): when the Node plays its Gambit, the nearest non-Construct ally gets
##                    Voltage Voltage.
##   A1 (Relay Charge > 0): when the Node plays its Gambit, Relay gains Relay Charge Charge.
##   A2 (Beams on): the Node's attacks become Beams, with Hit Effect: deal Hit Damage +
##                  Hit Might Scaling x the Node's Might extra Might damage.

@export var voltage: float = 0.0
@export var relay_charge: float = 0.0
@export var beams: bool = false
@export var hit_damage: float = 20.0
@export_range(0.0, 2.0, 0.05) var hit_might_scaling: float = 0.2
## A2: how long a Node's Beam charges up after switching targets.
@export var retarget_delay: float = 0.4
## A2: its Nodes' Beam hum's note (BeamTone.NOTES: 0 Root, 1 Minor 3rd, 2 4th, 3 5th, 4 Minor 7th, 5 Octave).
@export_range(0, 5) var note: int = 2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LinkSource.new(self))


## On Relay: hands its Node statuses to each Node it summons.
class LinkSource extends Status:
	var passive: NodeLinkPassive

	func _init(p_passive: NodeLinkPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_summoned(unit: BattleUnit, summon: BattleUnit) -> void:
		if int(summon.get_meta(NodeSummonGambit.NODE_META, 0)) != unit.get_instance_id():
			return
		if passive.voltage > 0.0:
			summon.add_status(VoltageOut.new(passive.voltage))
		if passive.relay_charge > 0.0:
			summon.add_status(ChargeBack.new(unit, passive.relay_charge))
		if passive.beams:
			var beam := NodeBeam.new(passive.retarget_delay)
			beam.note = passive.note
			var hit := BeamHit.new(passive.hit_damage, passive.hit_might_scaling)
			beam.source_name = DamageSource.name_of(passive)   # the Node's damage is put down to this
			hit.source_name = beam.source_name
			summon.add_status(beam)
			summon.add_status(hit)


## A: the Node's Gambit sends Voltage to the nearest non-Construct ally, as a zigzag bolt.
class VoltageOut extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		var best: BattleUnit = null
		var best_distance := 999999
		for n in unit.get_tree().get_nodes_in_group("units"):
			var ally := n as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team or ally.is_summon:
				continue
			var distance := unit.grid.get_distance(unit.cell, ally.cell)
			if distance < best_distance:
				best_distance = distance
				best = ally
		if best == null:
			return
		VoltageStatus.ensure(best).add(amount)
		if KeepsakeVfx.enabled():
			var bolt := Zigzag.new()
			bolt.start = unit.global_position
			bolt.end = best.global_position
			bolt.z_index = 12
			unit.get_parent().add_child(bolt)
			bolt.global_position = Vector2.ZERO


## A1: the Node's Gambit gives Relay Charge.
class ChargeBack extends Status:
	var relay   # untyped: may be freed
	var amount: float

	func _init(p_relay: BattleUnit, p_amount: float) -> void:
		relay = p_relay
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(_unit: BattleUnit) -> void:
		if is_instance_valid(relay) and relay.alive:
			relay.gain_charge(amount)


## A2: the Node's attack Beam, in Relay's orange.
class NodeBeam extends BeamStatus:
	func beam_color(_unit: BattleUnit) -> Color:
		return RelayCopyPassive.COLOR


## A2: the Beam's Hit Effect.
class BeamHit extends Status:
	var damage: float
	var scaling: float

	func _init(p_damage: float, p_scaling: float) -> void:
		damage = p_damage
		scaling = p_scaling

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		var hit := ExtraHit.new(Stats.scaled(damage, scaling, unit.get_stat(Stats.Stat.MIGHT)), unit)
		hit.set_meta(&"source_name", source_name if source_name != "" else "Node beam")
		return hit


class ExtraHit extends HitEffect:
	var amount: float
	var source   # untyped: may be freed
	var credit_id: int

	func _init(p_amount: float, p_source: BattleUnit) -> void:
		amount = p_amount
		source = p_source
		credit_id = p_source.get_credit_id()

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(target) or not target.alive:
			return
		var attacker := source as BattleUnit if is_instance_valid(source) else null
		var dealt := target.take_damage(amount, 0, Stats.DamageType.MIGHT, false, attacker, false)
		target.add_running_damage("node_hit", dealt, Stats.damage_color(Stats.DamageType.MIGHT))
		target.get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, self)


## A zigzag bolt of Voltage, in Relay's orange, flashing for a moment.
class Zigzag extends Node2D:
	const TIME := 0.3
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _age / TIME
		var length := start.distance_to(end)
		var dir := (end - start) / maxf(length, 1.0)
		var side := dir.orthogonal()
		var points := PackedVector2Array([start])
		var steps := maxi(int(length / 13.0), 2)
		for i in range(1, steps):
			points.append(start + dir * length * i / steps + side * (6.0 if i % 2 == 1 else -6.0))
		points.append(end)
		draw_polyline(points, Color(RelayCopyPassive.COLOR, fade), 2.5, true)
		draw_polyline(points, Color(RelayCopyPassive.LIGHT, fade), 1.0, true)
