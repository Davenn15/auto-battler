class_name Lovebugs
extends RefCounted
## The Lovebugs keyword: two allies Matrimite bonds as combat starts (LovebugsPassive). Its
## Gambits and upgrades act on them through here. With Matrimite A2 (SelfLoveStatus on it),
## Matrimite counts as a Lovebug for every bonus too.

const COLOR := Color(0.95, 0.5, 0.65)


## The bond on `matrimite`, or null.
static func bond_of(matrimite: BattleUnit) -> BondStatus:
	if not is_instance_valid(matrimite):
		return null
	for status in matrimite.statuses:
		if status is BondStatus:
			return status
	return null


## Everyone who gets Lovebug bonuses from `matrimite`: its living Lovebugs, plus Matrimite
## itself with A2.
static func members(matrimite: BattleUnit) -> Array:
	var bond := bond_of(matrimite)
	if bond == null:
		return []
	var found: Array = []
	for bug in bond.pair:
		if is_instance_valid(bug) and bug.alive:
			found.append(bug)
	if bond.self_love and matrimite.alive:
		found.append(matrimite)
	return found


## Matrimite A2: a marker that Matrimite gets every Lovebug bonus.
class SelfLoveStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false


## Matrimite A1: Overhealth for every member whenever a Lovebug casts its Gambit.
class CastOverhealthStatus extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false


## On Matrimite: picks the pair on its first tick (once every unit has started combat) and
## shares their stats.
class BondStatus extends Status:
	var share: float
	var pair: Array = []   # the two Lovebugs (untyped entries: may be freed)
	var self_love := false
	var _holder: BattleUnit
	var _formed := false

	func _init(p_share: float) -> void:
		share = p_share

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, _delta: float) -> void:
		if _formed or not unit.active:
			return
		_formed = true
		_form(unit)

	func _form(unit: BattleUnit) -> void:
		var allies: Array = []
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally != null and ally != unit and ally.alive and ally.team == unit.team and not ally.is_summon:
				allies.append(ally)
		if allies.is_empty():
			return
		allies.sort_custom(func(a, b): return a.max_health > b.max_health)
		var tank: BattleUnit = allies[0]
		allies.sort_custom(func(a, b): return a.get_stat(Stats.Stat.INSIGHT) > b.get_stat(Stats.Stat.INSIGHT))
		var mind: BattleUnit = null
		for ally in allies:
			if ally != tank:
				mind = ally
				break
		pair = [tank] if mind == null else [tank, mind]
		self_love = unit.statuses.any(func(s): return s is SelfLoveStatus)
		# What each one has before any sharing, so the order doesn't matter.
		var health := {}
		var insight := {}
		var givers: Array = pair.duplicate()
		for bug in givers:
			health[bug] = bug.max_health
			insight[bug] = bug.get_stat(Stats.Stat.INSIGHT)
		var takers: Array = pair.duplicate()
		if self_love:
			takers.append(unit)
		for taker in takers:
			var gain_health := 0.0
			var gain_insight := 0.0
			for giver in givers:
				if giver != taker:
					gain_health += health[giver] * share
					gain_insight += insight[giver] * share
			taker.add_status(LovebugStatus.new(unit, gain_insight))
			if gain_health > 0.0:
				taker.resize_health(taker.max_health + gain_health, taker.health + gain_health)
		for bug in pair:
			bug.gambit_cast.connect(_on_bug_cast)
			KeepsakeVfx.burst(bug, Lovebugs.COLOR)
		if pair.size() == 2 and unit.get_parent() != null:
			VfxMarkers.tether(unit.get_parent(), pair[0], pair[1], Lovebugs.COLOR)

	## A1: a Lovebug started casting.
	func _on_bug_cast(_bug: BattleUnit) -> void:
		if not is_instance_valid(_holder):
			return
		for status in _holder.statuses:
			if status is CastOverhealthStatus:
				for member in Lovebugs.members(_holder):
					Overhealth.give(member, status.amount)
				return


## On each Lovebug (and Matrimite with A2): its share of Insight, and B2's thorns.
class LovebugStatus extends Status:
	var matrimite   # untyped: may be freed
	var insight: float

	func _init(p_matrimite: BattleUnit, p_insight: float) -> void:
		matrimite = p_matrimite
		insight = p_insight

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func is_combat_stat_change() -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + insight if stat == Stats.Stat.INSIGHT else value

	## B2: a Lovebug's attack fires a thorn at its target and the other Lovebug's target.
	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		if not is_instance_valid(matrimite) or unit == matrimite:
			return null
		var thorns := matrimite.gambit as ThornsGambit
		if thorns == null or thorns.attack_thorns <= 0.0:
			return null
		return AttackThornsHit.new(matrimite, unit, thorns)


class AttackThornsHit extends HitEffect:
	var matrimite   # untyped: may be freed
	var bug         # untyped: may be freed
	var thorns: ThornsGambit

	func _init(p_matrimite, p_bug, p_thorns: ThornsGambit) -> void:
		matrimite = p_matrimite
		bug = p_bug
		thorns = p_thorns

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(bug) or not is_instance_valid(matrimite):
			return
		var marks: Array = []
		if is_instance_valid(target) and target.alive:
			marks.append(target)
		var bond := Lovebugs.bond_of(matrimite)
		if bond != null:
			for other in bond.pair:
				if is_instance_valid(other) and other != bug and other.alive and other._is_valid_target(other.target):
					marks.append(other.target)
		for mark in marks:
			thorns.fire_thorn(matrimite, bug, mark)
