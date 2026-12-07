class_name CounterspellEffect
extends Passive
## An Ascension effect (Counterspell): Parry Chance to Parry each one-off Gambit hit (not
## damage over time). A Gambit's projectile is sent back; any other hit sends a spell bolt
## back at the caster (see BattleUnit.gambit_hit_next and SpellBolt).

@export var parry_chance: float = 0.4


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(CounterspellStatus.new(self))


class CounterspellStatus extends Status:
	var effect: CounterspellEffect

	func _init(p_effect: CounterspellEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func try_parry_gambit(unit: BattleUnit, _caster: BattleUnit) -> bool:
		if CombatRng.randf() >= effect.parry_chance:
			return false
		unit.show_float_text("Parry", DeterminationBonus.PARRY_COLOR)
		return true

	## A Gambit's projectile (one whose damage counts as Gambit damage): Parry it the usual way.
	func try_reflect(unit: BattleUnit, projectile: Projectile) -> bool:
		if not projectile.gambit_damage or CombatRng.randf() >= effect.parry_chance:
			return false
		if not projectile.reflect(unit, unit.get_stat(Stats.Stat.WRACK_CHANCE)):
			return false
		unit.show_float_text("Parry", DeterminationBonus.PARRY_COLOR)
		return true
