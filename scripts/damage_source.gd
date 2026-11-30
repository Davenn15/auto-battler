class_name DamageSource
## Turns whatever caused some damage, healing or shielding into the name the damage meter
## shows for it ("Attacks", a Gambit's or Passive's name, an Ascension's or Keepsake's name).
## Callers pass a String, or the object doing it (usually `self`): a Gambit, a Passive, a
## Status, a projectile or any helper. Helpers are traced back to their Gambit or Passive
## where they keep one; failing that, a Status uses the name of whatever added it (see
## BattleUnit.origin), and anything else uses the credited unit's Gambit (for scripts in a
## Gambit's folder) or its own class name.

const ATTACKS := "Attacks"
const OTHER := "Other"
## Properties a helper may keep its owning ability in, checked in this order.
const OWNER_PROPERTIES := [&"source", &"effect", &"passive", &"gambit", &"owner_effect", &"parent_effect"]


static func name_of(source, unit_id: int = 0, depth: int = 0) -> String:
	if source == null:
		return OTHER
	if source is String or source is StringName:
		return String(source) if String(source) != "" else OTHER
	if not (source is Object) or not is_instance_valid(source):
		return OTHER
	if source.has_meta(&"source_name"):   # set by whoever made it (Ascensions, Keepsakes, hit effects)
		return source.get_meta(&"source_name")
	if source is Gambit:
		return UnitInfoPanel._ability_name(source, source.gambit_name, "Gambit")
	if source is Passive:
		return UnitInfoPanel._ability_name(source, source.passive_name, "Passive")
	if source is Status and source.source_name != "":
		return source.source_name
	if depth < 3:
		for property in OWNER_PROPERTIES:
			if property in source:
				var owner = source.get(property)
				if owner is Gambit or owner is Passive or owner is Status:
					return name_of(owner, unit_id, depth + 1)
	var script := source.get_script() as Script
	var path := script.resource_path if script != null else ""
	var unit := instance_from_id(unit_id) as BattleUnit if unit_id != 0 else null
	if unit != null and unit.gambit != null and ("/gambit/" in path or "gambit" in path.get_file()):
		return name_of(unit.gambit, unit_id, depth + 1)
	if unit != null and "/passive/" in path and not unit.passives.is_empty():
		return name_of(unit.passives[0], unit_id, depth + 1)
	if script != null and script.get_global_name() != "":
		return String(script.get_global_name()).trim_suffix("Status").trim_suffix("Effect").capitalize()
	if path != "":
		return path.get_file().get_basename().capitalize()
	return OTHER
