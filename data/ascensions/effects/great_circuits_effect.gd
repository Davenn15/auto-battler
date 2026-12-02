class_name GreatCircuitsEffect
extends Passive
## Relay's hero Ascension (Great Circuits): as combat starts, Relay also gets copies of the
## Keepsakes (and Shards) of the ally whose passive it copies (see RelayCopyPassive), in
## extra slots past its usual limit. The ally keeps its own.


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon or not unit.is_inside_tree():
		return
	var source := RelayCopyPassive.nearest_ally(unit)
	if source == null or source.keepsakes.is_empty():
		return
	for keepsake in source.keepsakes.duplicate():
		unit.swap_keepsake_in_combat(keepsake)
	if not unit.previewing:
		unit.show_float_text("Great Circuits", RelayCopyPassive.LIGHT)
