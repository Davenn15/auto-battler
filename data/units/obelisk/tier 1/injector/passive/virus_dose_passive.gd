class_name VirusDosePassive
extends Passive
## Injector's passive: every hit of its Gambit damage (darts, the B code-bomb) gives the
## enemy stacks of Mono-Virus.

## Injector's violet: Mono-Virus's own colour, and a pale lilac for the bright parts.
const COLOR := Color(0.75, 0.35, 1.0)
const LIGHT := Color(0.89, 0.72, 1.0)

## Mono-Virus stacks each Gambit hit gives.
@export var stacks_per_hit: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(DoseStatus.new(stacks_per_hit))


class DoseStatus extends Status:
	var stacks: int

	func _init(p_stacks: int) -> void:
		stacks = p_stacks

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, amount: float) -> void:
		if amount > 0.0 and is_instance_valid(target) and target.alive and target.team != unit.team:
			MonoVirusStatus.infect(target, stacks, unit.get_credit_id())
