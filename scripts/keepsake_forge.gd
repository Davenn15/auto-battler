class_name KeepsakeForge
extends RefCounted
## Where in-combat Shard and Keepsake making, destroying and duplicating is announced
## (Shrapnel Forge listens; all three come through the on_keepsake_created hook).
##   Created: Gift, Surplus, Scavenge, Column's Fabricator and Replication Feed.
##   Destroyed: Furnace eating a Keepsake (on a kill, Feeding Frenzy, Incinerator).
##   Duplicated: Replicator's Replicate (sharing Keepsakes) and Twin Boot, Fault A's
##   duplicate, and Recycloid's Repurposed (counting each item the copy carries).


## `unit` just created `item` (a Shard counts 1, a Keepsake 2).
static func created_item(unit: BattleUnit, item: Keepsake) -> void:
	if item != null:
		created(unit, 1 if item.is_shard else 2)


## `unit` just destroyed `item` (counts as Shard 1, Keepsake 2, as for creating).
static func destroyed_item(unit: BattleUnit, item: Keepsake) -> void:
	created_item(unit, item)


## `unit` just duplicated `items` onto a copy (each counts as Shard 1, Keepsake 2).
static func duplicated(unit: BattleUnit, items: Array) -> void:
	var pieces := 0
	for item in items:
		if item is Keepsake:
			pieces += 1 if item.is_shard else 2
	created(unit, pieces)


## `unit` just created `pieces` worth of Shards and Keepsakes.
static func created(unit: BattleUnit, pieces: int) -> void:
	if unit == null or not is_instance_valid(unit) or not unit.alive or pieces <= 0:
		return
	for status in unit.statuses.duplicate():
		status.on_keepsake_created(unit, pieces)
