class_name LithomechanicalOnslaughtEffect
extends Passive
## An Ascension effect (Lithomechanical Onslaught) for Replicator and Gateway fighting
## together: Replicator gains Insight Share of Gateway's Insight (as it is at each moment),
## and every unit Gateway brings in (its Gatelings on A, the allies it revives on B) arrives
## carrying one of Replicator's Replication Seeds (his base Gambit's seed on either path).
## While Replicator is down, Gateway's units arrive without one.

@export var replicator: UnitData
@export var gateway: UnitData
## Share of Gateway's Insight Replicator gains (0.3 = 30%).
@export_range(0.0, 2.0, 0.05) var insight_share: float = 0.3


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	if unit.data == replicator:
		unit.add_status(ReplicatorStatus.new(self))
	elif unit.data == gateway:
		unit.add_status(GatewayStatus.new(self))


## On Replicator: a share of Gateway's Insight.
class ReplicatorStatus extends Status:
	var effect: LithomechanicalOnslaughtEffect
	var _gateway: BattleUnit

	func _init(p_effect: LithomechanicalOnslaughtEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not is_instance_valid(_gateway) or not _gateway.alive:
			_gateway = PartnerSupportEffect.ally_of(unit, effect.gateway)

	func modify_stat(_unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		if which != Stats.Stat.INSIGHT or not is_instance_valid(_gateway) or not _gateway.alive:
			return value
		return value + _gateway.get_stat(Stats.Stat.INSIGHT) * effect.insight_share


## On Gateway: seeds each unit it brings in, once.
class GatewayStatus extends Status:
	var effect: LithomechanicalOnslaughtEffect
	var _seen := {}   # instance ids of units already checked

	func _init(p_effect: LithomechanicalOnslaughtEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		var my_id := unit.get_instance_id()
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other == null or other == unit or other.team != unit.team or _seen.has(other.get_instance_id()):
				continue
			_seen[other.get_instance_id()] = true
			var summoned := other.is_summon and other.get_summoner_id() == unit.get_credit_id()
			var revived: bool = other.get_meta(GateRules.REVIVED_META, 0) == my_id
			if other.alive and (summoned or revived):
				_seed(unit, other)

	func _seed(unit: BattleUnit, host: BattleUnit) -> void:
		var planter := PartnerSupportEffect.ally_of(unit, effect.replicator)
		if planter == null or SeedStatus.has_seed(host):
			return
		# His Gambit if it plants seeds (A path keeps its upgrades), else his base one (B path).
		var seeds := planter.gambit as SeedGambit
		if seeds == null:
			seeds = planter.data.gambit as SeedGambit
		if seeds == null:
			return
		var planted := SeedStatus.new()
		planted.gambit = seeds
		planted.owner = seeds.snapshot(planter)
		host.add_status(planted)
		host.show_float_text("Seeded", Replicator.LIGHT)
