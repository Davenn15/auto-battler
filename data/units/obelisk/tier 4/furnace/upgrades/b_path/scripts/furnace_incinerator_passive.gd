class_name FurnaceIncineratorPassive
extends Passive
## Furnace B: as each combat starts, it eats its rightmost Keepsake (a Shard counts),
## destroying it for the rest of the game and gaining that Keepsake's stats (Health
## included) for the rest of the game (see FurnacePassive.eat).


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Core.new())


class Core extends Status:
	var _ate := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if _ate or not unit.active or unit.previewing:
			return
		_ate = true
		if not unit.keepsakes.is_empty():
			FurnacePassive.eat(unit, unit, unit.keepsakes[-1])
