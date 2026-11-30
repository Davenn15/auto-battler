class_name SubGrouserEffect
extends Passive
## Grouser's hero Ascension (Sub-Grouser): at the start of combat he summons a Sub-Grouser
## beside him. It's a copy of him (his upgrades, so his Passive and Gambit on either path)
## with Health Share of his max health and stats, whose Passive and Gambit numbers (damage,
## amounts, shreds, shields and scalings; not counts, ranges or timings) are Effectiveness
## of his. Summons never summon again.

const UNIT_SCENE := preload("res://scenes/battle_unit.tscn")
## Words in a Passive's or Gambit's property names that mark the numbers Effectiveness scales.
const SCALED_WORDS := ["damage", "amount", "scaling", "shred", "shield", "heal"]

@export var health_share: float = 0.5
@export var stat_share: float = 0.5
@export var effectiveness: float = 0.5


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	var status := SummonStatus.new()
	status.effect = self
	unit.add_status(status)


## A copy of `ability` (a Passive or Gambit) with its scaled numbers multiplied by `share`.
static func weakened(ability: Resource, share: float) -> Resource:
	if ability == null:
		return null
	var copy := ability.duplicate()
	for property in copy.get_property_list():
		if not (property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) or property["type"] != TYPE_FLOAT:
			continue
		var prop_name: String = property["name"]
		if SCALED_WORDS.any(func(word): return word in prop_name):
			copy.set(prop_name, copy.get(prop_name) * share)
	return copy


class SummonStatus extends Status:
	var effect: SubGrouserEffect
	var done := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## On his first tick in combat, once everyone is placed.
	func tick(unit: BattleUnit, _delta: float) -> void:
		if done or not unit.active or not unit.alive:
			return
		done = true
		var cells := Replicator.free_cells_near(unit.grid, unit.cell, 1)
		if cells.is_empty():
			return   # no room beside him
		var copy := SubGrouserEffect.UNIT_SCENE.instantiate() as BattleUnit
		copy.setup_as_summon(unit, effect.health_share)
		for stat in SegDuplicatePassive.STATS:
			copy._summon_stats[stat] = copy._summon_stats.get(stat, 0.0) * effect.stat_share
		copy.summon_keeps_gambit = true
		copy.upgrade_path.assign(unit.upgrade_path)
		copy.buffs = unit.buffs
		unit.get_parent().add_child(copy)   # builds his Passive and Gambit from his upgrades
		copy.gambit = SubGrouserEffect.weakened(copy.gambit, effect.effectiveness) as Gambit
		var passives: Array[Passive] = []
		for passive in copy.passives:
			passives.append(SubGrouserEffect.weakened(passive, effect.effectiveness) as Passive)
		copy.passives = passives
		copy.place_at(cells[0])
		unit.get_tree().call_group("battle_manager", "add_summon", copy)
		if not is_instance_valid(copy) or copy.is_queued_for_deletion():
			return
		copy.show_float_text("Sub-Grouser", Color(0.6, 0.85, 1.0))
