class_name HeraldsOfTheTideEffect
extends Passive
## An Ascension effect (Heralds of the Tide) for Byte and Bubbler fighting together: whenever
## Bubbler plays his Gambit he also sends Byte a shield bubble (his base Gambit's bubble, on
## either path), and whenever Byte plays its Gambit, Bubbler heals a share of his max health.

@export var bubbler: UnitData
@export var byte: UnitData
## Share of Bubbler's max health he heals when Byte plays its Gambit (0.08 = 8%).
@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.08


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	if unit.data == bubbler:
		unit.add_status(BubblerStatus.new(self))
	elif unit.data == byte:
		unit.add_status(ByteStatus.new(self))


## On Bubbler: each Gambit played sends Byte a bubble.
class BubblerStatus extends Status:
	var effect: HeraldsOfTheTideEffect

	func _init(p_effect: HeraldsOfTheTideEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		var target := PartnerSupportEffect.ally_of(unit, effect.byte)
		if target == null:
			return
		# His Gambit if it blows bubbles (A path keeps its upgrades), else his base one (B path).
		var bubbles := unit.gambit as PoppingGambit
		if bubbles == null:
			bubbles = unit.data.gambit as PoppingGambit
		if bubbles == null:
			return
		var damage := Stats.scaled(bubbles.pop_damage, bubbles.pop_might_scaling, unit.get_stat(Stats.Stat.MIGHT))
		bubbles._blow(unit, target, damage)


## On Byte: each Gambit played heals Bubbler.
class ByteStatus extends Status:
	var effect: HeraldsOfTheTideEffect

	func _init(p_effect: HeraldsOfTheTideEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		var target := PartnerSupportEffect.ally_of(unit, effect.bubbler)
		if target == null:
			return
		target.heal(target.max_health * effect.heal_share, unit.get_instance_id(), true, false, self)
