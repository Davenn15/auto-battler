class_name CodeFrenzyEffect
extends Passive
## Injector's hero Ascension (Code-Frenzy): its attacks gain the Hit Effect "Injector gains a
## stack of Mono-Virus" (it infects itself), and it gains Might Per Stack and Celerity Per
## Stack for every Mono-Virus stack it carries, whoever gave them.
## The self-inflicted stacks' damage isn't credited to Injector on the damage meter (it
## keeps whoever infected it before, if anyone).

@export var stacks_per_hit: int = 1
@export var might_per_stack: float = 8.0
@export var celerity_per_stack: float = 8.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(FrenzyStatus.new(self))


class FrenzyStatus extends Status:
	var effect: CodeFrenzyEffect

	func _init(p_effect: CodeFrenzyEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return SelfInfect.new(unit, effect.stacks_per_hit)

	func modify_stat(unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		if which != Stats.Stat.MIGHT and which != Stats.Stat.CELERITY:
			return value
		var stacks := MonoVirusStatus.stacks_on(unit)
		if stacks <= 0:
			return value
		return value + stacks * (effect.might_per_stack if which == Stats.Stat.MIGHT else effect.celerity_per_stack)


## On each attack hit: the attacker (Injector) gains Mono-Virus stacks.
class SelfInfect extends HitEffect:
	var injector   # untyped: may be freed
	var amount: int

	func _init(p_injector: BattleUnit, p_amount: int) -> void:
		injector = p_injector
		amount = p_amount

	func apply(_target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(injector) or not injector.alive:
			return
		var virus := MonoVirusStatus.of(injector)
		MonoVirusStatus.infect(injector, amount, virus.credit_id if virus != null else 0)
