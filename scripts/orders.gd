class_name Orders
extends RefCounted
## The Orders keyword (an Admonistration pillar): one unit making another act. Every effect
## that Orders a unit calls Orders.give, so effects that react to receiving Orders
## (Puniform's Orderly) see it, whatever gave them.


## `unit` has just been Ordered, by `by` (a unit, or null).
static func give(unit: BattleUnit, by = null) -> void:
	if not is_instance_valid(unit) or not unit.alive:
		return
	for status in unit._with(&"on_ordered"):
		status.on_ordered(unit, by)
