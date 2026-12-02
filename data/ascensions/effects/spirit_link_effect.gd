class_name SpiritLinkEffect
extends Passive
## M-Path's hero Ascension (Spirit Link): every Interval seconds, M-Path sends out a pulse
## that evens out its whole team's health: every living ally (summons and Constructs too)
## is set to the team's average health %. Allies above it lose the difference; allies
## below are healed up to it (as healing from M-Path, so it shows and counts as healing).

@export var interval: float = 6.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(LinkStatus.new(self))


class LinkStatus extends Status:
	var effect: SpiritLinkEffect
	var _timer := 0.0

	func _init(p_effect: SpiritLinkEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive or not unit.active:
			return
		_timer += delta
		if _timer < effect.interval:
			return
		_timer -= effect.interval
		SpiritLinkEffect.pulse(unit)


## Sets every living ally of `unit` to their average health %.
static func pulse(unit: BattleUnit) -> void:
	var allies: Array[BattleUnit] = []
	var total := 0.0
	for node in unit.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally != null and ally.alive and ally.team == unit.team and ally.max_health > 0.0:
			allies.append(ally)
			total += ally.health / ally.max_health
	if allies.size() < 2:
		return
	var share := total / allies.size()
	for ally in allies:
		var target := ally.max_health * share
		if ally.health > target:
			ally.resize_health(ally.max_health, target)
	for ally in allies:
		var target := ally.max_health * share
		if ally.health < target:
			ally.heal(target - ally.health, unit.get_instance_id(), false, false, "Spirit Link")
	for ally in allies:
		KeepsakeVfx.spirit_link_flash(ally)   # every ally flashes together: a shared heartbeat
	unit.show_float_text("Spirit Link", Color(0.6, 1.0, 0.75))
