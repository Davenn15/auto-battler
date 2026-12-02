class_name CrimsonHostEffect
extends Passive
## An Ascension effect (Crimson Host) for Gormant and Cerceval fighting together:
## Cerceval's attacks gain the Hit Effect: heal Gormant for Heal Share of Gormant's max
## health. When Gormant dies, Cerceval gains Might, Celerity and Vampirism for the rest
## of combat.

@export var gormant: UnitData
@export var cerceval: UnitData
@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.04
@export var might: float = 40.0
@export var celerity: float = 40.0
@export_range(0.0, 1.0, 0.01) var vampirism: float = 0.15

const COLOR := Color(0.78, 0.2, 0.24)


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon or unit.data != cerceval:
		return
	unit.add_status(HostStatus.new(self))


## The Gormant fighting beside `unit` (its first living one on that side), or null.
func _gormant_of(unit: BattleUnit) -> BattleUnit:
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other != null and other.alive and other.team == unit.team and other.data == gormant and not other.is_summon:
			return other
	return null


## On Cerceval: the Hit Effect while Gormant lives, and the payoff when he dies.
class HostStatus extends Status:
	var effect: CrimsonHostEffect
	var _gormant   # untyped: freed when he dies
	var _hit: HealGormantHit

	func _init(p_effect: CrimsonHostEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if _gormant == null and unit.active:
			var found := effect._gormant_of(unit)
			if found != null:
				_gormant = found
				_hit = HealGormantHit.new(effect, found, unit)
				found.died.connect(func(_dead): _on_gormant_died(unit))


	func get_hit_effect(_unit: BattleUnit) -> HitEffect:
		return _hit if _hit != null and is_instance_valid(_gormant) and _gormant.alive else null

	func _on_gormant_died(unit: BattleUnit) -> void:
		if not is_instance_valid(unit) or not unit.alive:
			return
		unit.add_status(HostFuryStatus.new(effect))
		unit.show_float_text("Crimson Host", CrimsonHostEffect.COLOR)


## The Hit Effect: heals Gormant for Heal Share of his max health.
class HealGormantHit extends HitEffect:
	var effect: CrimsonHostEffect
	var gormant   # untyped: may be freed
	var cerceval_id: int

	func _init(p_effect: CrimsonHostEffect, p_gormant: BattleUnit, cerceval: BattleUnit) -> void:
		effect = p_effect
		gormant = p_gormant
		cerceval_id = cerceval.get_instance_id()

	func apply(_target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if is_instance_valid(gormant) and gormant.alive:
			gormant.heal(gormant.max_health * effect.heal_share, cerceval_id, true, false, "Crimson Host")


## Cerceval after Gormant falls: Might, Celerity and Vampirism for the rest of combat.
class HostFuryStatus extends Status:
	var effect: CrimsonHostEffect

	func _init(p_effect: CrimsonHostEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func is_permanent_stat_gain() -> bool:
		return true

	func get_permanent_stat_gains() -> Dictionary:
		return {Stats.Stat.MIGHT: effect.might, Stats.Stat.CELERITY: effect.celerity, Stats.Stat.VAMPIRISM: effect.vampirism}

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		match stat:
			Stats.Stat.MIGHT:
				return value + effect.might
			Stats.Stat.CELERITY:
				return value + effect.celerity
			Stats.Stat.VAMPIRISM:
				return value + effect.vampirism
		return value
