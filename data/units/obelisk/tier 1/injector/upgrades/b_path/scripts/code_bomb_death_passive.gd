class_name CodeBombDeathPassive
extends Passive
## Injector B2: when Injector dies it plays its Gambit, lobbing one last code-bomb at its
## target (the nearest enemy if it has none). Just the bomb: no self-infect, no B1 gain.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LastBombStatus.new())


class LastBombStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_death(unit: BattleUnit) -> void:
		var gambit := unit.gambit as CodeBombGambit
		if gambit == null or not unit.is_inside_tree():
			return
		var target := CodeBombGambit.target_for(unit)
		if target == null:
			return
		gambit.launch(unit, target)
		unit.show_float_text("Code-Bomb", VirusDosePassive.LIGHT)
