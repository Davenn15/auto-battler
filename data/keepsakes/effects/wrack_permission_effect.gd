class_name WrackPermissionEffect
extends Passive
## Lets one kind of the unit's effects wrack: Gambit damage (that's one instance of the
## Spellwrack keyword, see Spellwrack), control and debuff effects, or heals and shields.

@export var kind: Stats.EffectKind = Stats.EffectKind.GAMBIT_DAMAGE


func on_battle_start(unit: BattleUnit) -> void:
	if kind == Stats.EffectKind.GAMBIT_DAMAGE:
		Spellwrack.grant(unit)
	else:
		unit.add_status(Permit.new(self))


class Permit extends Status:
	var effect: WrackPermissionEffect

	func _init(p_effect: WrackPermissionEffect) -> void:
		effect = p_effect

	func lets_wrack(_unit: BattleUnit, kind: Stats.EffectKind) -> bool:
		return kind == effect.kind
