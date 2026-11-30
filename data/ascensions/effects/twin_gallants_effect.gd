class_name TwinGallantsEffect
extends Passive
## An Ascension effect (Twin Gallants) for a pair fighting together: the first time the
## Guardian (Brogaine) falls below Health Threshold of his max health, the Duelist (Wesper)
## gains Celerity and Vampirism for the rest of combat; the first time the Duelist has
## killed Kills Needed enemies, the Guardian gains Glory (if he's alive).

@export var guardian: UnitData    # Brogaine
@export var duelist: UnitData     # Wesper
@export_range(0.0, 1.0, 0.01) var health_threshold: float = 0.5
@export var celerity: float = 30.0
@export_range(0.0, 1.0, 0.01) var vampirism: float = 0.15
@export var kills_needed: int = 3


func on_battle_start(unit: BattleUnit) -> void:
	if unit.data == guardian:
		unit.add_status(GuardianStatus.new(self))
	elif unit.data == duelist:
		unit.add_status(DuelistStatus.new(self))


## On the Guardian: watches for his first drop below the threshold.
class GuardianStatus extends Status:
	var effect: TwinGallantsEffect
	var _done := false

	func _init(p_effect: TwinGallantsEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if _done or not unit.alive or unit.health >= unit.max_health * effect.health_threshold:
			return
		_done = true
		var duelist := PartnerSupportEffect.ally_of(unit, effect.duelist)
		if duelist != null:
			duelist.add_status(RousedStatus.new(effect))
			duelist.show_float_text("Twin Gallants!", Color(1.0, 0.85, 0.35))


## On the Duelist once roused: Celerity and Vampirism for the rest of combat.
class RousedStatus extends Status:
	var effect: TwinGallantsEffect

	func _init(p_effect: TwinGallantsEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.CELERITY:
			return value + effect.celerity
		if stat == Stats.Stat.VAMPIRISM:
			return value + effect.vampirism
		return value


## On the Duelist: counts kills (attacks or Gambit damage); the Kills Needed-th gives the
## Guardian Glory, once.
class DuelistStatus extends Status:
	var effect: TwinGallantsEffect
	var _counted := {}   # victims already counted, so a kill never counts twice
	var _done := false

	func _init(p_effect: TwinGallantsEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_kill(unit: BattleUnit, victim: BattleUnit) -> void:
		_count(unit, victim)

	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, _amount: float) -> void:
		if not target.alive:
			_count(unit, target)

	func _count(unit: BattleUnit, victim: BattleUnit) -> void:
		if _done:
			return
		_counted[victim.get_instance_id()] = true
		if _counted.size() < effect.kills_needed:
			return
		_done = true
		var guardian := PartnerSupportEffect.ally_of(unit, effect.guardian)
		if guardian != null:
			guardian.gain_glory()
