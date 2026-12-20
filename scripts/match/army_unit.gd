class_name ArmyUnit
extends RefCounted
## One unit a player owns, between battles: which unit, its upgrade path, where it stands,
## what it carries and how many Reserve buffs it has. Battles are built from these and
## thrown away afterwards, so the army always comes back exactly as it was.

var data: UnitData
var path: Array[int] = []      # upgrade choices: [] base, [0] = A, [1, 0] = B1, ...
var placed := false            # false = on the bench
var cell := Vector2i.ZERO      # where it stands, from its owner's side (the bottom half)
var items: Array[Keepsake] = []   # Shards and keepsakes on the unit
var buffs := 0                 # Reserve buffs bought once it was fully upgraded
## Chosen-unit Ascensions given to this unit (also in its owner's ascensions list).
var ascensions: Array[Ascension] = []
## Stats it has gained for the rest of the match ({Stats.Stat: amount}; Codger B's kills).
var match_stats: Dictionary = {}
## Stacks of Glory it has gained for the rest of the match (Codger B2).
var glory: int = 0
## Its owner's Aura-sink boost (0.1 = +10% attributes and max health), copied onto every unit
## so it travels with the army (see MatchRules.sink_aura).
var army_boost := 0.0
## Reserve in its owner's bank (PlayerState keeps it in step), so a fight knows it (Taxman).
var bank := 0
## Stays the same for this unit all match, through copies, saves and the network, so the
## same unit can be found in another copy of its army (Detractive B compares the opponent's
## last fielded army with their current one). Random, so armies built apart don't clash.
var uid: int = 0


func _init(p_data: UnitData = null) -> void:
	data = p_data
	uid = (randi() & 0xFFFFF) * 4294967296 + randi()   # under 2^52: exact through JSON


## How many items it can carry: the usual BattleUnit.MAX_KEEPSAKES, plus any extra slots
## its Ascensions give (a chosen-unit one given to it).
func keepsake_slots() -> int:
	var slots := BattleUnit.MAX_KEEPSAKES
	for ascension in ascensions:
		if ascension != null:
			slots += ascension.keepsake_slots
	for passive in _passives():
		if passive != null:
			slots += passive.extra_keepsake_slots()   # Furnace B1
	return slots


## Keepsake Empowering: how many empowered Keepsakes the unit may carry. One, plus any its
## passives (and its upgrades') or Ascensions allow.
func empowered_cap() -> int:
	var cap := 1
	for ascension in ascensions:
		if ascension != null:
			cap += ascension.empowered_keepsakes
	for passive in _passives():
		if passive != null:
			cap += passive.extra_empowered_keepsakes()
	return maxi(cap, 0)


func empowered_count() -> int:
	return items.filter(func(k): return k != null and k.is_empowered()).size()


## The unit's passives: its own and those of the upgrades on its path.
func _passives() -> Array:
	var list: Array = data.passives.duplicate()
	var choices := data.upgrades
	for index in path:
		if index < 0 or index >= choices.size():
			break
		list.append_array(choices[index].passives)
		choices = choices[index].next_choices
	return list


## True if `item` may go on this unit, slots aside: never two of the same completed
## Keepsake, and no more empowered Keepsakes than empowered_cap.
func accepts(item: Keepsake) -> bool:
	if not Keepsake.allowed_with(item, items):
		return false
	return item == null or not item.is_empowered() or empowered_count() < empowered_cap()


func level() -> int:
	return path.size()


func is_maxed() -> bool:
	return level() >= MatchRules.max_level(data)


## Aura spent on the unit: its buy cost plus its upgrades.
func aura_value() -> int:
	return Economy.unit_aura_value(data.tier, level())


func next_buff_cost() -> int:
	return MatchRules.buff_cost(data.tier, buffs)


func display_name() -> String:
	return data.get_title()


## "Garth A1": name and path.
func label() -> String:
	return "%s %s" % [display_name(), RandomTeams.path_label(path)]


func copy() -> ArmyUnit:
	var other := ArmyUnit.new(data)
	other.path = path.duplicate()
	other.placed = placed
	other.cell = cell
	other.items = items.duplicate()
	other.buffs = buffs
	other.ascensions = ascensions.duplicate()
	other.match_stats = match_stats.duplicate()
	other.glory = glory
	other.army_boost = army_boost
	other.bank = bank
	other.uid = uid
	return other


# ---------- Saving to text, for the computer opponent's battle simulations ----------

func to_dict() -> Dictionary:
	return {
		"unit": data.resource_path, "path": Array(path), "placed": placed,
		"cell": [cell.x, cell.y], "items": items.map(func(k): return k.to_ref()), "buffs": buffs,
		"ascensions": ascensions_to_array(ascensions),
		"match_stats": _stats_to_dict(match_stats), "glory": glory, "army_boost": army_boost, "bank": bank, "uid": uid,
	}


static func from_dict(d: Dictionary) -> ArmyUnit:
	var unit := ArmyUnit.new(load(d["unit"]) as UnitData)
	for step in d["path"]:
		unit.path.append(int(step))
	unit.placed = d["placed"]
	unit.cell = Vector2i(int(d["cell"][0]), int(d["cell"][1]))
	for item_path in d["items"]:
		unit.items.append(Keepsake.from_ref(item_path))
	unit.buffs = int(d["buffs"])
	unit.ascensions = ascensions_from_array(d.get("ascensions", []))
	var stats: Dictionary = d.get("match_stats", {})
	for key in stats:
		unit.match_stats[int(key)] = float(stats[key])
	unit.glory = int(d.get("glory", 0))
	unit.army_boost = float(d.get("army_boost", 0.0))
	unit.bank = int(d.get("bank", 0))
	if d.has("uid"):
		unit.uid = int(d["uid"])
	return unit


## Stat keys as text, so the dictionary survives being sent as JSON.
static func _stats_to_dict(stats: Dictionary) -> Dictionary:
	var out := {}
	for stat in stats:
		out[str(stat)] = stats[stat]
	return out


## Aura spent on `army`'s units (buy costs plus upgrades).
static func army_aura_value(army: Array[ArmyUnit]) -> int:
	var total := 0
	for unit in army:
		total += unit.aura_value()
	return total


## Reserve worth of the Shards and Keepsakes `army`'s units carry (not the inventory).
static func army_reserve_value(army: Array[ArmyUnit]) -> int:
	var total := 0
	for unit in army:
		for item in unit.items:
			if item != null:
				total += item.get_reserve_value()
	return total


static func army_to_array(army: Array[ArmyUnit]) -> Array:
	return army.map(func(u): return u.to_dict())


static func army_from_array(list: Array) -> Array[ArmyUnit]:
	var army: Array[ArmyUnit] = []
	for d in list:
		army.append(from_dict(d))
	return army


## Ascensions as text (their keys: file paths, or a family file and index), for sending
## or saving with an army.
static func ascensions_to_array(list: Array[Ascension]) -> Array:
	return list.map(func(a): return a.get_key())


static func ascensions_from_array(list: Array) -> Array[Ascension]:
	var out: Array[Ascension] = []
	for key in list:
		var ascension := MatchRules.ascension_by_key(key)
		if ascension != null:
			out.append(ascension)
	return out


static func copy_army(army: Array[ArmyUnit]) -> Array[ArmyUnit]:
	var out: Array[ArmyUnit] = []
	for unit in army:
		out.append(unit.copy())
	return out
