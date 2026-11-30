class_name BottomFeedersEffect
extends Passive
## An Ascension effect (Bottom-Feeders) for Recycloid and Furnace fighting together: whenever
## any unit (either side, summons too) dies within Range Cells of either of them, both gain
## a Shield for a while and Might and Insight for the rest of combat.

@export var recycloid: UnitData
@export var furnace: UnitData
@export var range_cells: int = 2
@export var shield: float = 120.0
@export var shield_duration: float = 4.0
## Might and Insight each gains per death, for the rest of combat.
@export var might: float = 6.0
@export var insight: float = 6.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon or not (unit.data == recycloid or unit.data == furnace):
		return
	unit.add_status(FeederStatus.new(self))


## On Recycloid and on Furnace: listens for every unit's death (summons that appear
## mid-fight too). The one nearest... no: each death is handled once, by whichever of the
## pair's statuses hears it first, and feeds both of them.
class FeederStatus extends Status:
	var effect: BottomFeedersEffect
	var _owner: BattleUnit
	var _watched := {}   # instance ids of units whose deaths are being listened for
	## Deaths already fed, shared by the pair so a death within range of both feeds once.
	static var _fed := {}

	func _init(p_effect: BottomFeedersEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_owner = unit
		_fed.clear()   # a new combat

	func tick(unit: BattleUnit, _delta: float) -> void:
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other != null and other != unit and not _watched.has(other.get_instance_id()):
				_watched[other.get_instance_id()] = true
				other.died.connect(_on_death)

	func _on_death(dead: BattleUnit) -> void:
		var me := _owner
		if not is_instance_valid(me) or not me.alive or not me.active:
			return
		var key := dead.get_instance_id()
		if _fed.has(key):
			return
		var pair: Array[BattleUnit] = [me]
		var partner := PartnerSupportEffect.ally_of(me, effect.furnace if me.data == effect.recycloid else effect.recycloid)
		if partner != null:
			pair.append(partner)
		var near := pair.any(func(u): return u.grid.get_distance(u.cell, dead.cell) <= effect.range_cells)
		if not near:
			return
		_fed[key] = true
		for unit in pair:
			unit.add_shield(effect.shield, effect.shield_duration, me.get_instance_id(), false, false, self)
			var might_gain := PermanentStatStatus.new(Stats.Stat.MIGHT, effect.might)
			might_gain.source_name = "Bottom-Feeders"
			unit.add_status(might_gain)
			var insight_gain := PermanentStatStatus.new(Stats.Stat.INSIGHT, effect.insight)
			insight_gain.source_name = "Bottom-Feeders"
			unit.add_status(insight_gain)
			unit.show_float_text("Fed", Color(0.55, 0.85, 0.5))
