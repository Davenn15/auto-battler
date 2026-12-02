class_name MothersMercyEffect
extends Passive
## Mother-Chip's hero Ascension (Mother's Mercy): whenever she gets a Takedown on an enemy
## carrying Mono-Virus, she gains Celerity Celerity for the rest of the match. Her own
## Mono-Virus ticks count as her damage.

@export var celerity: float = 5.0

const COLOR := Color("b8adec")


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(MercyStatus.new(self))


class MercyStatus extends Status:
	var effect: MothersMercyEffect

	func _init(p_effect: MothersMercyEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_takedown(unit: BattleUnit, victim: BattleUnit) -> void:
		if MonoVirusStatus.stacks_on(victim) <= 0:
			return
		unit.gain_match_stat(Stats.Stat.CELERITY, effect.celerity)
		unit.show_float_text("+%d Celerity" % int(effect.celerity), MothersMercyEffect.COLOR)
