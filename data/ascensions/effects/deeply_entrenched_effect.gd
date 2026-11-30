class_name DeeplyEntrenchedEffect
extends Passive
## An Ascension effect (Deeply Entrenched) for Barrage and Firewall fighting together:
## whenever one of Barrage's missiles deals damage (either path's missiles), Firewall gains
## Shield Share of it as a Shield for Shield Duration seconds; whenever Firewall plays its
## Gambit, Barrage gains Celerity for Celerity Duration seconds.

@export var barrage: UnitData
@export var firewall: UnitData
## Share of each missile's damage Firewall gains as Shield (0.25 = 25%).
@export_range(0.0, 2.0, 0.05) var shield_share: float = 0.25
@export var shield_duration: float = 4.0
@export var celerity: float = 40.0
@export var celerity_duration: float = 4.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	if unit.data == barrage:
		unit.add_status(BarrageStatus.new(self))
	elif unit.data == firewall:
		unit.add_status(FirewallStatus.new(self))


## On Barrage: hears the battle's damage reports and shields Firewall for its missiles' hits.
class BarrageStatus extends Status:
	var effect: DeeplyEntrenchedEffect
	var _listener: Listener

	func _init(p_effect: DeeplyEntrenchedEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_listener = Listener.new()
		_listener.status = self
		_listener.barrage = unit
		unit.get_parent().add_child(_listener)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_listener):
			_listener.queue_free()

	func missile_hit(unit: BattleUnit, dealt: float) -> void:
		var target := PartnerSupportEffect.ally_of(unit, effect.firewall)
		if target != null:
			target.add_shield(dealt * effect.shield_share, effect.shield_duration, unit.get_instance_id(), false, false, self)


## Hears every damage report in the battle (it's in the "damage_tracker" group).
class Listener extends Node:
	var status: BarrageStatus
	var barrage   # untyped: may be freed

	func _ready() -> void:
		add_to_group("damage_tracker")

	func _physics_process(_delta: float) -> void:
		var manager := get_tree().get_first_node_in_group("battle_manager") as BattleManager
		if manager == null or manager.phase != BattleManager.Phase.COMBAT:
			queue_free()

	func record_damage(unit_id: int, amount: float, _lifesteal: bool = true, source = null) -> void:
		if amount <= 0.0 or not is_instance_valid(barrage) or not barrage.alive:
			return
		if not (source is BarrageMissile or source is InjectorMissile):
			return
		if unit_id != barrage.get_credit_id() and unit_id != barrage.get_instance_id():
			return
		status.missile_hit(barrage, amount)

	func record_taken(_unit_id: int, _amount: float, _damage_type: int) -> void:
		pass

	func record_healing(_unit_id: int, _amount: float, _source = null) -> void:
		pass

	func record_shielding(_unit_id: int, _amount: float, _source = null) -> void:
		pass


## On Firewall: each Gambit played gives Barrage a burst of Celerity.
class FirewallStatus extends Status:
	var effect: DeeplyEntrenchedEffect

	func _init(p_effect: DeeplyEntrenchedEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		var target := PartnerSupportEffect.ally_of(unit, effect.barrage)
		if target == null:
			return
		var burst := TimedStatStatus.new(Stats.Stat.CELERITY, effect.celerity, effect.celerity_duration)
		burst.source_name = "Deeply Entrenched"
		target.add_status(burst)
		target.show_float_text("+%d Celerity" % roundi(effect.celerity), Keyphrases.color_of(Shard.Kind.CELERITY))
