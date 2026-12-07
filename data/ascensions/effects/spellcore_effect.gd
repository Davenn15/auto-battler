class_name SpellcoreEffect
extends Passive
## Dorrigan's hero Ascension (Spellcore): whenever her Gambit damage kills an enemy, she
## gains Insight Insight for the rest of the game.

@export var insight: float = 3.0

const COLOR := Color(0.7, 0.75, 1.0)


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(SpellcoreStatus.new(self))


class SpellcoreStatus extends Status:
	var effect: SpellcoreEffect
	var _claimed := {}   # instance ids of enemies already counted, so one kill pays once

	func _init(p_effect: SpellcoreEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## A Gambit hit that kills is noted as Gambit damage after it lands, so a dead target
	## here means this hit killed it.
	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, _amount: float) -> void:
		if not is_instance_valid(target) or target.alive or target.team == unit.team:
			return
		var id := target.get_instance_id()
		if _claimed.has(id):
			return
		_claimed[id] = true
		unit.gain_match_stat(Stats.Stat.INSIGHT, effect.insight)
		unit.show_float_text("+%d Insight" % int(effect.insight), SpellcoreEffect.COLOR)
