class_name MatchRules
extends RefCounted
## The rules of a match, as numbers and small functions: money, the shop, items, the board
## and damage. Both the screen and the computer opponent go through these, so they always
## play by the same rules.

const START_HP := 90
const START_RESERVE := 10
## Loss damage starts from this, plus half the round number (see round_damage).
const ROUND_DAMAGE_BASE := 3

# Match Aura, new numbers (Economy.tier_rework) and old ones.
const NEW_START_AURA := 10
const OLD_START_AURA := 6
## The most Aura a player is ever given in a match, counting the starting Aura.
const NEW_MAX_AURA_RECEIVED := 90
const OLD_MAX_AURA_RECEIVED := 48
## Aura paid after each player combat (1st, 2nd, ...). With the 10 to start they add up to
## exactly the 90 cap on the 8th combat. Later combats keep paying the last amount, which
## only comes in while a raised cap (Max Aura bonuses) has room left.
const NEW_AURA_INCOME: Array[int] = [4, 6, 8, 9, 11, 12, 14, 16]
## Loss damage from survivors is their Aura divided by this, rounded down.
const NEW_SURVIVOR_DIVISOR := 5.0
## Win streaks: flat damage added to the round part of a loss, by the winner's wins in a
## row before this one (1 = their 2nd win in a row). Past the end, the last entry holds.
const WIN_STREAK_DAMAGE: Array[int] = [0, 2, 3, 5]
const OLD_SURVIVOR_DIVISOR := 3.0


static func start_aura() -> int:
	return NEW_START_AURA if Economy.tier_rework else OLD_START_AURA


## The most Aura `player` is given this match (start Aura included): the base cap, changed by
## their Ascensions (Aura Maxing). Without a player, the base cap.
static func max_aura_received(player: PlayerState = null) -> int:
	var cap := NEW_MAX_AURA_RECEIVED if Economy.tier_rework else OLD_MAX_AURA_RECEIVED
	cap += Dimension.max_aura_bonus()   # Telpario
	if player != null:
		cap += player.max_aura_bonus   # Challenge rewards
		for ascension in player.ascensions:
			cap += ascension.max_aura_bonus
	return cap


# ---------- The Aura sink ----------

## Each Aura sunk raises every unit's attributes and max health by this much (0.02 = 2%).
const AURA_SINK_SHARE := 0.02


## True once all Aura has been granted: leftover Aura can then go into the army-wide boost.
static func aura_sink_open(player: PlayerState) -> bool:
	return player.aura_received >= max_aura_received(player)


static func can_sink_aura(player: PlayerState) -> bool:
	return aura_sink_open(player) and player.aura > 0


## The army-wide boost `player` has: a share of attributes and max health (0.1 = +10%).
static func army_boost(player: PlayerState) -> float:
	return player.sunk_aura * AURA_SINK_SHARE


## Sinks all of `player`'s Aura into the army-wide boost (for the rest of the match, on
## every unit they have or buy later). False if they can't.
static func sink_aura(player: PlayerState) -> bool:
	if not can_sink_aura(player):
		return false
	var amount := player.aura
	player.sunk_aura += amount
	player.aura = 0
	sync_army_boost(player)
	player.spent(amount, 0)
	return true


## Copies `player`'s boost onto each of their units, so it goes wherever the army goes.
static func sync_army_boost(player: PlayerState) -> void:
	var boost := army_boost(player)
	for unit in player.units:
		unit.army_boost = boost

const UNIT_OFFERS := 3
const SHARD_OFFERS := 3
const SHARD_COST := 3
const SHARD_SELL := 2
## From this combat on (4th combat = round 5), the shop also offers one random full
## Keepsake at a discount. It rerolls and locks with the rest of the shop.
const KEEPSAKE_FIRST_COMBAT := 4
const KEEPSAKE_COST := 4
## A loose keepsake sells for this share of what it cost.
const KEEPSAKE_SELL_SHARE := 2.0 / 3.0
const REROLL_START := 1
const REROLL_STEP := 1

## Which upcoming combat (1st, 2nd, ...) each tier starts appearing in the shop.
const TIER_FIRST_COMBAT := {1: 1, 2: 1, 3: 3, 4: 5}

## Size of the board. Must match the BattleGrid in the match scene.
const GRID_COLUMNS := 8
const GRID_ROWS := 8

const UNITS_DIR := "res://data/units"
const ASCENSIONS_DIR := "res://data/ascensions"
const KEEPSAKES_DIR := "res://data/keepsakes"

static var _roster: Array[UnitData] = []
static var _glossary_roster: Array[UnitData] = []   # the roster plus units not in the game yet
static var _pools: Dictionary = {}
static var _ascension_pools: Dictionary = {}   # faction name ("" = Neutral) -> Array[Ascension]
static var _ascensions_by_key: Dictionary = {}  # Ascension.key -> Ascension


static func roster() -> Array[UnitData]:
	if _roster.is_empty():
		_roster = RandomTeams.load_roster(UNITS_DIR)
	return _roster


# ---------- Factions ----------
# A unit's faction is the folder it lives in: data/units/<faction>/<tier>/<unit>/.

const DEFAULT_FACTION := "Sword Court"
## The faction pickers' "Random" choice: a random faction (with units), picked anew each
## time a match starts (see resolve_faction).
const RANDOM_FACTION := "Random"


## Playable factions that aren't finished yet: they can be picked by name, but a Random
## choice never lands on them (user's rule, 2026-12-18: ADM until it's done).
const UNFINISHED_FACTIONS := ["Admonistration"]


## The factions a Random choice picks from: every playable one but the unfinished.
static func random_factions() -> PackedStringArray:
	var names := PackedStringArray()
	for name in factions():
		if not UNFINISHED_FACTIONS.has(name):
			names.append(name)
	return names


## `choice` as a real faction: itself, or a random faction when it's RANDOM_FACTION.
static func resolve_faction(choice: String) -> String:
	if choice != RANDOM_FACTION:
		return choice
	var names := random_factions()
	return names[randi() % names.size()] if not names.is_empty() else DEFAULT_FACTION


## "Sword Court" for res://data/units/sword-court/tier 1/garth/garth.tres.
static func faction_of(data: UnitData) -> String:
	var folder := data.resource_path.trim_prefix(UNITS_DIR + "/").get_slice("/", 0)
	return faction_name(folder)


## A faction folder's name as players see it: "sword-court" -> "Sword Court".
static func faction_name(folder: String) -> String:
	var words := folder.replace("_", " ").replace("-", " ").split(" ", false)
	for i in words.size():
		words[i] = words[i].capitalize()
	return " ".join(words)


## Every faction that has at least one unit, the default first, then by name.
static func factions() -> PackedStringArray:
	var names := PackedStringArray()
	for data in roster():
		var name := faction_of(data)
		if not names.has(name):
			names.append(name)
	names.sort()
	if names.has(DEFAULT_FACTION):
		names.remove_at(names.find(DEFAULT_FACTION))
		names.insert(0, DEFAULT_FACTION)
	return names


## Factions still being made: no units or Ascensions yet, but the Glossary keeps a place
## for them (an empty panel in Factions, a pool in Ascensions).
const UPCOMING_FACTIONS: Array[String] = []   # Admonistration became playable 2026-12-18


## Every faction the Glossary lists: those with units (as factions()), then the upcoming ones.
static func glossary_factions() -> PackedStringArray:
	var names := factions()
	for name in UPCOMING_FACTIONS:
		if not names.has(name):
			names.append(name)
	return names


## Every unit the Glossary shows: the roster plus units not in the game yet.
static func glossary_roster() -> Array[UnitData]:
	if _glossary_roster.is_empty():
		_glossary_roster = RandomTeams.load_roster(UNITS_DIR, true)
	return _glossary_roster


## `faction`'s units in the Glossary (with any not in the game yet).
static func glossary_roster_for(faction: String) -> Array[UnitData]:
	return glossary_roster().filter(func(d): return faction_of(d) == faction)


## The units a player of `faction` can buy.
static func roster_for(faction: String) -> Array[UnitData]:
	return roster().filter(func(d): return faction_of(d) == faction)


static func shards() -> Array:
	return _keepsake_pools()["shards"]


static func keepsakes() -> Array:
	return _keepsake_pools()["keepsakes"]


static func _keepsake_pools() -> Dictionary:
	if _pools.is_empty():
		_pools = RandomTeams.load_keepsakes(KEEPSAKES_DIR)
	return _pools


# ---------- Rounds and money ----------

## Combats are rounds 2, 4, 6, ... (an Encounter round between each). Income and loss
## damage are sized as when combats were rounds 3, 5, 7, ..., so they use this paced round:
## 3 for round 2, 5 for round 4, and so on (the same numbers per combat as before).
static func paced_round(round_number: int) -> int:
	return round_number + 1


## Reserve each player gets after a player combat in round `round_number`.
static func combat_income(round_number: int) -> int:
	return paced_round(round_number)


## Aura each player gets after a player combat in round `round_number` (before the cap).
## With the tier rework it's that combat's entry in NEW_AURA_INCOME (combats are rounds
## 2, 4, 6, ...), the last entry after that; otherwise the paced round.
static func aura_income(round_number: int) -> int:
	if not Economy.tier_rework:
		return paced_round(round_number)
	@warning_ignore("integer_division")
	var combat := round_number / 2 - 1   # 0 for the first combat (round 2)
	if combat < 0:
		return 0
	return NEW_AURA_INCOME[mini(combat, NEW_AURA_INCOME.size() - 1)]   # pay_income stops it at the cap


## Pays both kinds of income. Aura stops once the player has been given max_aura_received().
static func pay_income(player: PlayerState, round_number: int) -> Dictionary:
	var income := combat_income(round_number)
	var aura := clampi(aura_income(round_number), 0, maxi(max_aura_received(player) - player.aura_received, 0))
	player.aura += aura
	player.aura_received += aura
	player.reserve += income
	return {"aura": aura, "reserve": income}


## Damage to the loser of a player combat in round `round_number`, when the winner has
## `surviving_aura` Aura of units left (upgrades count; summons and keepsakes don't):
## the round part plus the survivor part.
## `win_streak`: the winner's wins in a row before this one (see round_damage).
static func loss_damage(round_number: int, surviving_aura: int, win_streak := 0) -> int:
	return round_damage(round_number, win_streak) + survivor_damage(surviving_aura)


## The part of a loss that comes from the winner's surviving units: their Aura divided by
## 5 (3 before the tier rework), rounded down.
static func survivor_damage(surviving_aura: int) -> int:
	return floori(surviving_aura / (NEW_SURVIVOR_DIVISOR if Economy.tier_rework else OLD_SURVIVOR_DIVISOR))


## The part of a loss that comes from the round: starts higher and grows half as fast
## as the paced round (4 for the first combat, 5 for the second, 6 for the third, ...).
## A winner on a streak (`win_streak` wins in a row before this one) adds streak_bonus.
static func round_damage(round_number: int, win_streak := 0) -> int:
	return ROUND_DAMAGE_BASE + floori(paced_round(round_number) / 2.0) + streak_bonus(win_streak)


## Extra loss damage for a winner with `win_streak` wins in a row before this one:
## +2 on a 2nd win in a row, +3 on a 3rd, +5 on a 4th and every one after.
static func streak_bonus(win_streak: int) -> int:
	return WIN_STREAK_DAMAGE[clampi(win_streak, 0, WIN_STREAK_DAMAGE.size() - 1)]


## After a decided combat: the winner's streak grows, the loser's ends.
static func record_win(winner: PlayerState, loser: PlayerState) -> void:
	winner.win_streak += 1
	loser.win_streak = 0


## Draws: each player takes half of what they'd take for losing, rounded down.
static func draw_damage(round_number: int, enemy_surviving_aura: int) -> int:
	return floori(loss_damage(round_number, enemy_surviving_aura) / 2.0)


## The health `player` actually loses to `damage`: all of it, unless it would take them to
## 0 or below and they have a Last Chance save left (an Ascension's death_saves not yet
## used), which then leaves them at 1 and is spent. Call it once per hit, before
## subtracting: it spends the save.
static func health_loss(player: PlayerState, damage: int) -> int:
	if damage < player.hp or player.hp <= 0 or not has_death_save(player):
		return damage
	player.death_saves_used += 1
	return player.hp - 1


## True while `player` has a Last Chance save left.
static func has_death_save(player: PlayerState) -> bool:
	var saves := 0
	for ascension in player.ascensions:
		saves += ascension.death_saves
	return player.death_saves_used < saves


# ---------- Units and upgrades ----------

static func max_level(data: UnitData) -> int:
	return RandomTeams.paths_by_level(data).size() - 1


## What the next upgrade for `unit` can be: [{index, upgrade}].
static func upgrade_choices(unit: ArmyUnit) -> Array:
	var choices := []
	var options: Array[Upgrade] = []
	if unit.level() == 0:
		options = unit.data.upgrades
	elif unit.level() == 1:
		options = unit.data.upgrades[unit.path[0]].next_choices
	for i in options.size():
		choices.append({"index": i, "upgrade": options[i]})
	return choices


# Upgrades are bought from an owned unit's upgrade menu for Aura, during planning only. A
# shop copy of a unit you own buys its Reserve stat buff. (The old system, where the shop
# copy was the upgrade, is gone.)


## Aura the next upgrade of `unit` costs (the same tier prices the shop used). -1 if maxed.
static func upgrade_cost(unit: ArmyUnit) -> int:
	if unit.is_maxed():
		return -1
	return Economy.tier_aura_costs(unit.data.tier)[unit.level() + 1]


## Whether `player` can buy `unit`'s next upgrade from its upgrade menu right now.
static func can_buy_upgrade(player: PlayerState, unit: ArmyUnit) -> bool:
	return player.units.has(unit) and not unit.is_maxed() and player.aura >= upgrade_cost(unit)


## Buys `unit`'s next upgrade from its menu, `choice` picking the path (an index
## from upgrade_choices). Returns false if it isn't allowed.
static func buy_upgrade(player: PlayerState, unit: ArmyUnit, choice: int) -> bool:
	if not can_buy_upgrade(player, unit):
		return false
	if choice < 0 or choice >= upgrade_choices(unit).size():
		return false
	var cost := upgrade_cost(unit)
	player.aura -= cost
	unit.path.append(choice)
	player.spent(cost, 0)
	return true


static func buff_cost(tier: int, buffs_bought: int) -> int:
	return 2 * tier * (buffs_bought + 1)


## What buying `data` from the shop means for this player:
## {kind: "buy" | "buff", aura: cost, reserve: cost}: a new unit, or a Reserve stat buff
## for one you own.
static func offer_info(player: PlayerState, data: UnitData) -> Dictionary:
	var owned := player.find_unit(data)
	var costs: Array = Economy.tier_aura_costs(data.tier)
	if owned == null:
		return {"kind": "buy", "aura": costs[0], "reserve": 0}
	return {"kind": "buff", "aura": 0, "reserve": owned.next_buff_cost()}


static func can_afford(player: PlayerState, info: Dictionary) -> bool:
	return player.aura >= info["aura"] and player.reserve >= info["reserve"]


## True if `player` could buy `unit`'s next upgrade from its menu right now. Planning
## shows these units with a cyan glow and arrow.
static func upgrade_affordable(player: PlayerState, unit: ArmyUnit) -> bool:
	return unit != null and can_buy_upgrade(player, unit)


## Buys shop slot `slot`: a new unit, or a Reserve stat buff for one you own. Returns
## false if it isn't allowed. (`choice` is unused, kept so older callers still work.)
static func buy_unit_offer(player: PlayerState, slot: int, _choice: int = -1) -> bool:
	if slot < 0 or slot >= player.unit_offers.size():
		return false
	var data := player.unit_offers[slot]
	var info := offer_info(player, data)
	if not can_afford(player, info):
		return false
	match info["kind"]:
		"buy":
			player.units.append(ArmyUnit.new(data))
			player.units[-1].army_boost = army_boost(player)
		"buff":
			player.find_unit(data).buffs += 1
	player.aura -= info["aura"]
	player.reserve -= info["reserve"]
	player.unit_offers.remove_at(slot)
	player.spent(info["aura"], info["reserve"])
	return true


# ---------- Rounds and Encounters ----------
# Dimension (round 1) -> Combat (2) -> Encounter (3) -> Combat (4) -> Encounter (5) -> ...

enum EncounterKind { FACTION, NEUTRAL }
## Ascensions offered at each Encounter.
const ASCENSION_OFFERS := 3
## Rerolling one of an Encounter's Ascensions: each card can be rerolled once. The first
## reroll of an Encounter costs the first price, the second the next, and so on (Reserve).
## An Ascension rerolled away isn't offered again at that Encounter. All back to the start
## at the next Encounter (reset_ascension_rerolls).
const ASCENSION_REROLL_COSTS := [0, 2, 4]
const ASCENSION_REROLL_START := 0   # ASCENSION_REROLL_COSTS[0]
## Each type's Encounters offer tier 1, 2, 3, 4 in turn; after that, that type's
## Encounters are skipped.
const MAX_ASCENSION_TIER := 4
## How likely a unit-specific Ascension is to be offered, next to an army-wide one (1):
## when you own one of its units (bench counts), and when you own none of them.
const OWNED_UNIT_WEIGHT := 3.0
const UNOWNED_UNIT_WEIGHT := 1.0 / 3.0


## The round number players see, which counts combats: the Opening Shop and the first
## combat are Round 1, the next Encounter and the second combat Round 2, and so on. Only
## for showing; the rules all use the internal round_number.
static func display_round(round_number: int) -> int:
	@warning_ignore("integer_division")
	return (round_number + 1) / 2


static func is_combat_round(round_number: int) -> bool:
	return round_number >= 2 and round_number % 2 == 0


static func is_encounter_round(round_number: int) -> bool:
	return round_number >= 3 and round_number % 2 == 1


## 1 for the first Encounter (round 3), 2 for the second (round 5), ...
static func encounter_number(round_number: int) -> int:
	@warning_ignore("integer_division")
	return (round_number - 1) / 2


## Faction Ascensions at the 1st Encounter, Neutral at the 2nd, then the cycle repeats.
static func encounter_kind(number: int) -> EncounterKind:
	return EncounterKind.FACTION if number % 2 == 1 else EncounterKind.NEUTRAL


## The tier an Encounter offers: Faction Encounters are the odd-numbered ones and Neutral
## the even, so each type's 1st is tier 1, its 2nd tier 2, and so on.
static func encounter_tier(number: int) -> int:
	@warning_ignore("integer_division")
	return (number + 1) / 2


static func encounter_title(kind: EncounterKind, faction: String) -> String:
	return "%s Ascension" % faction if kind == EncounterKind.FACTION and has_ascension_pool(faction) else "Neutral Ascension"


## Whether `faction` has Ascensions of its own yet. One without (Admonistration, for now)
## gets Neutral Ascensions at its Faction Encounters too.
static func has_ascension_pool(faction: String) -> bool:
	return not ascension_pool(faction).is_empty()


## Every Ascension of `faction`'s pool ("" for the Neutral pool).
static func ascension_pool(faction: String) -> Array[Ascension]:
	if _ascension_pools.is_empty():
		for folder in DirAccess.get_directories_at(ASCENSIONS_DIR):
			if folder == "scripts":
				continue
			var key := "" if folder == "neutral" else faction_name(folder)
			var pool: Array[Ascension] = []
			_collect_ascensions(ASCENSIONS_DIR.path_join(folder), pool)
			_ascension_pools[key] = pool
	var found: Array[Ascension] = []
	found.assign(_ascension_pools.get(faction, []))
	return found


## Forgets the loaded pools, so the next ascension_pool reads the folders again (after the
## balance editor adds or removes a version, see AscensionFamilyEdit).
static func reload_ascensions() -> void:
	_ascension_pools.clear()
	_ascensions_by_key.clear()


## Every Ascension in `dir` and the folders inside it (e.g. "tier 1"). An AscensionFamily
## file adds each of its versions.
static func _collect_ascensions(dir: String, pool: Array[Ascension]) -> void:
	for listed in DirAccess.get_files_at(dir):
		var file := listed.trim_suffix(".remap")   # exported builds list "x.tres.remap"
		if not file.ends_with(".tres"):
			continue
		var path := dir.path_join(file)
		var loaded := load(path)
		if loaded is Ascension:
			_register_ascension(loaded, path, null, pool)
		elif loaded is AscensionFamily:
			for i in loaded.versions.size():
				if loaded.versions[i] != null:
					_register_ascension(loaded.versions[i], "%s#%d" % [path, i], loaded, pool)
	for sub in DirAccess.get_directories_at(dir):
		_collect_ascensions(dir.path_join(sub), pool)


static func _register_ascension(ascension: Ascension, key: String, family: AscensionFamily, pool: Array[Ascension]) -> void:
	ascension.key = key
	ascension.family = family
	_ascensions_by_key[key] = ascension
	pool.append(ascension)
	for i in ascension.quests.size():   # its quests can be saved and sent, but aren't offered
		var quest := ascension.quests[i]
		if quest != null:
			quest.key = "%s~quest%d" % [key, i]
			quest.quest_of = ascension
			_ascensions_by_key[quest.key] = quest


## The Ascension saved or sent as `key` (see Ascension.key), or null.
static func ascension_by_key(key: String) -> Ascension:
	ascension_pool("")   # loads every pool the first time
	if _ascensions_by_key.has(key):
		return _ascensions_by_key[key]
	return load(key) as Ascension if ResourceLoader.exists(key) else null


## Up to ASCENSION_OFFERS random Ascensions for the Encounter of `round_number`: that
## Encounter's tier only, leaving out any version of one the player already has. Never two
## Hero Ascensions for the same unit at once (see Ascension.shares_hero_with). Leans toward
## one of each kind, Hero, Pillar and Generic (KIND_REPEAT_WEIGHT). Empty past
## tier 4 or when that pool has none left (the Encounter is then skipped).
static func roll_ascension_offers(player: PlayerState, round_number: int, exclude: Array = []) -> void:
	var pool := _offerable(player, round_number).filter(func(a): return not exclude.has(a))
	var weights: Array = pool.map(func(a): return ascension_weight(player, a))
	player.ascension_offers.clear()
	while player.ascension_offers.size() < ASCENSION_OFFERS and not pool.is_empty():
		var pick := _weighted_pick(_lean_by_kind(pool, weights, player.ascension_offers))
		var picked: Ascension = pool[pick]
		player.ascension_offers.append(picked)
		for i in range(pool.size() - 1, -1, -1):   # it, and any other Hero for its unit(s)
			if i == pick or pool[i].shares_hero_with(picked):
				pool.remove_at(i)
				weights.remove_at(i)


## A random index into `weights`, each as likely as its weight.
static func _weighted_pick(weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return weights.size() - 1


## Every Ascension the Encounter of `round_number` could offer `player`: its tier, none
## they own a version of, none they can't benefit from or pick a unit for, and no Hero
## Ascension for a unit they already have one for (see Ascension.shares_hero_with).
static func _offerable(player: PlayerState, round_number: int) -> Array[Ascension]:
	var number := encounter_number(round_number)
	var kind := encounter_kind(number)
	var tier := encounter_tier(number)
	var faction_pool := kind == EncounterKind.FACTION and has_ascension_pool(player.faction)
	var pool := ascension_pool(player.faction if faction_pool else "")
	pool = pool.filter(func(a): return a.offered_at(tier) and not player.ascensions.any(func(owned): return a.same_family(owned) or a.shares_hero_with(owned)) \
			and (not a.is_chosen() or player.units.any(func(u): return a.can_pick(u))))
	pool = pool.filter(func(a): return ascension_weight(player, a) > 0.0)   # never one they can't use
	var result: Array[Ascension] = []
	result.assign(pool)
	return result


## What rerolling the card in `slot` could bring: offerable, not on offer, not rerolled away
## this Encounter, and no Hero for a unit another card's Hero is for (the card being
## rerolled doesn't count: it's going).
static func _reroll_pool(player: PlayerState, round_number: int, slot: int) -> Array[Ascension]:
	var staying: Array = []
	for i in player.ascension_offers.size():
		if i != slot:
			staying.append(player.ascension_offers[i])
	var result: Array[Ascension] = []
	result.assign(_offerable(player, round_number).filter(func(a): return not player.ascension_offers.has(a) \
			and not player.ascension_rerolled_away.has(a) and not staying.any(func(o): return a.shares_hero_with(o))))
	return result


## True if rerolling some card that can still be rerolled would show an Ascension not
## already on offer (or rerolled away).
static func can_reroll_ascensions(player: PlayerState, round_number: int) -> bool:
	for slot in player.ascension_offers.size():
		if slot_rerollable(player, slot) and not _reroll_pool(player, round_number, slot).is_empty():
			return true
	return false


## True if the card in `slot` hasn't been rerolled yet this Encounter.
static func slot_rerollable(player: PlayerState, slot: int) -> bool:
	return slot >= 0 and slot < player.ascension_offers.size() and not player.ascension_rerolled_slots.has(slot)


## Back to no rerolls and the first price, for a new Encounter.
static func reset_ascension_rerolls(player: PlayerState) -> void:
	player.ascension_rerolled_slots.clear()
	player.ascension_rerolled_away.clear()
	player.ascension_reroll_cost = ASCENSION_REROLL_COSTS[0]


## Rerolls the Ascension in `slot` for the current price; the next reroll costs the next
## price. Each card rerolls once, and the one it replaces isn't offered again this
## Encounter. The other cards stay. False if that card was rerolled already, they can't
## pay, or nothing new is left.
static func reroll_ascension(player: PlayerState, round_number: int, slot: int) -> bool:
	if not slot_rerollable(player, slot):
		return false
	var pool := _reroll_pool(player, round_number, slot)
	if player.reserve < player.ascension_reroll_cost or pool.is_empty():
		return false
	var staying := player.ascension_offers.filter(func(o): return o != player.ascension_offers[slot])
	var weights := _lean_by_kind(pool, pool.map(func(a): return ascension_weight(player, a)), staying)
	player.reserve -= player.ascension_reroll_cost
	player.spent(0, player.ascension_reroll_cost)
	player.ascension_rerolled_away.append(player.ascension_offers[slot])
	player.ascension_rerolled_slots.append(slot)
	var count := player.ascension_rerolled_slots.size()
	player.ascension_reroll_cost = ASCENSION_REROLL_COSTS[mini(count, ASCENSION_REROLL_COSTS.size() - 1)]
	player.ascension_offers[slot] = pool[_weighted_pick(weights)]
	return true


## How likely `ascension` is to be offered to `player`; 0 = never (they couldn't benefit).
## Army-wide ones: 1. Unit-specific ones (a unit, a Beam, a branch): 3x if a unit they own
## benefits or still can on its path (with Aura they'll have for its upgrades), 1/3x if
## they'd have to buy one they can still afford, 0 if neither. A pair (needs all): 3x
## with both owned, 1x with one, 1/3x with none, 0 if the missing ones can't be afforded.
## Shard Ascensions (the Neutral ones that buff a kind of Shard): 0 once the player owns
## any, so they only ever take one per game.
## Hero Ascensions: HERO_ASCENSION_REPEAT_WEIGHT as likely for each Hero one already owned.
static func ascension_weight(player: PlayerState, ascension: Ascension) -> float:
	if ascension.granted_shards > 0 and player.ascensions.any(func(a): return a.granted_shards > 0):
		return 0.0
	var weight := _unit_weight(player, ascension)
	if ascension.is_hero():
		var heroes := player.ascensions.filter(func(a): return a.is_hero()).size()
		weight *= pow(HERO_ASCENSION_REPEAT_WEIGHT, heroes)
	return weight


## Each Hero Ascension a player owns makes every other Hero Ascension this much as likely.
const HERO_ASCENSION_REPEAT_WEIGHT := 0.75


## The three kinds of Ascension a selection leans toward offering one of each (see
## KIND_REPEAT_WEIGHT): Hero (for particular units), Pillar (touches one of its faction's
## pillars, as the glossary's pillar view sorts them) and Generic (the rest).
enum AscensionKind { HERO, PILLAR, GENERIC }

## Each card of a kind already in the selection makes further cards of that kind this much
## as likely, so selections lean toward one Hero, one Pillar and one Generic Ascension
## without ever ruling a kind out.
const KIND_REPEAT_WEIGHT := 0.6

static var _kinds := {}   # Ascension key -> AscensionKind (the pillar check reads its text)

static func ascension_kind(ascension: Ascension) -> AscensionKind:
	var id: String = ascension.key if ascension.key != "" else str(ascension.get_instance_id())
	if not _kinds.has(id):
		if ascension.is_hero():
			_kinds[id] = AscensionKind.HERO
		elif not Pillars.of_ascension(ascension, ascension.faction_name()).is_empty():
			_kinds[id] = AscensionKind.PILLAR
		else:
			_kinds[id] = AscensionKind.GENERIC
	return _kinds[id]


## `weights` (one per Ascension in `pool`) leaned away from kinds already among `shown`.
static func _lean_by_kind(pool: Array, weights: Array, shown: Array) -> Array:
	var counts := {}
	for offer in shown:
		var kind := ascension_kind(offer)
		counts[kind] = counts.get(kind, 0) + 1
	var result := []
	for i in pool.size():
		result.append(weights[i] * pow(KIND_REPEAT_WEIGHT, counts.get(ascension_kind(pool[i]), 0)))
	return result


static func _unit_weight(player: PlayerState, ascension: Ascension) -> float:
	if not ascension.has_unit_requirement():
		return 1.0
	var budget := aura_budget(player)
	if ascension.needs_all_affected:
		var owned := 0
		var cost := 0
		for data in ascension.affected_units:
			var unit := player.find_unit(data)
			var need := _cost_to_benefit(ascension, data, unit)
			if need < 0:
				return 0.0
			cost += need
			owned += int(unit != null)
		if cost > budget:
			return 0.0
		if owned == ascension.affected_units.size():
			return OWNED_UNIT_WEIGHT
		return 1.0 if owned > 0 else UNOWNED_UNIT_WEIGHT
	for unit in player.units:
		var need := _cost_to_benefit(ascension, unit.data, unit)
		if need >= 0 and need <= budget:
			return OWNED_UNIT_WEIGHT
	for data in roster_for(player.faction):
		if player.find_unit(data) != null:
			continue   # owned: covered above (and no duplicates)
		var need := _cost_to_benefit(ascension, data, null)
		if need >= 0 and need <= budget:
			return UNOWNED_UNIT_WEIGHT
	return 0.0


## The Aura `player` has or will still be given this match (up to the cap): the most they
## could spend on new units and upgrades from here.
static func aura_budget(player: PlayerState) -> int:
	return player.aura + maxi(max_aura_received(player) - player.aura_received, 0)


## The Aura it would take for a unit of `data` (`owned`, or bought if null) to benefit from
## `ascension`: buying it and/or the upgrades it still needs. -1 if it never could.
static func _cost_to_benefit(ascension: Ascension, data: UnitData, owned: ArmyUnit) -> int:
	var path: Array = owned.path if owned != null else []
	var level := ascension.level_to_benefit(data, path)
	if level < 0:
		return -1
	var have := Economy.unit_aura_value(data.tier, owned.level()) if owned != null else 0
	return Economy.unit_aura_value(data.tier, level) - have


## Takes the offered Ascension at `slot`; the rest of the offer goes away. A chosen-unit
## one also needs `unit_index`, the unit in player.units it's given to. One with quests
## (Glorious Quest) gives the unit `quest` instead (one of its quests; a random one if
## none is given, as the computer takes them).
static func take_ascension(player: PlayerState, slot: int, unit_index: int = -1, quest: Ascension = null) -> bool:
	if slot < 0 or slot >= player.ascension_offers.size():
		return false
	var offered := player.ascension_offers[slot]
	var ascension := offered
	if offered.has_quests():
		if quest == null or not offered.quests.has(quest):
			var rolled := offered.roll_quests()
			if rolled.is_empty():
				return false
			quest = rolled[randi() % rolled.size()]
		ascension = quest
	if ascension.is_chosen():
		if unit_index < 0 or unit_index >= player.units.size() or not offered.can_pick(player.units[unit_index]):
			return false
		player.units[unit_index].ascensions.append(ascension)
	player.ascensions.append(ascension)
	for i in ascension.random_shards:
		var pool := shards()
		if not pool.is_empty():
			player.inventory.append(pool[randi() % pool.size()])
	for i in ascension.granted_keepsakes:   # e.g. Fabrication
		var made := keepsakes()
		if not made.is_empty():
			player.inventory.append(made[randi() % made.size()])
	for i in ascension.granted_shards:   # a Shard Ascension: Shards of its own kind
		var shard := Keepsake.shard_of(ascension.shard_kind)
		if shard != null:
			player.inventory.append(shard)
	player.reserve += ascension.granted_reserve   # Open the Reserves
	player.aura += ascension.granted_aura   # Aura Farming: on top of the income cap, not counted in it
	player.ascension_offers.clear()
	# Buffs a unit they don't own yet: their next fresh shop is sure to offer it.
	var faction_units := roster_for(player.faction)
	for data in ascension.affected_units:
		if data != null and player.find_unit(data) == null and faction_units.has(data) and not player.promised_units.has(data):
			player.promised_units.append(data)
	return true


## The computer's pick for a chosen-unit Ascension: the eligible unit with the most Aura in
## it (tier and upgrades), then the most items. -1 if none can take it.
static func guess_unit_index(player: PlayerState, ascension: Ascension) -> int:
	var best := -1
	for i in player.units.size():
		var unit := player.units[i]
		if not ascension.can_pick(unit):
			continue
		if best < 0 or unit.aura_value() > player.units[best].aura_value() \
				or (unit.aura_value() == player.units[best].aura_value() and unit.items.size() > player.units[best].items.size()):
			best = i
	return best


## The unit in `army` a chosen-unit Ascension was given to, or null.
static func holder_of(army: Array[ArmyUnit], ascension: Ascension) -> ArmyUnit:
	for unit in army:
		if unit.ascensions.has(ascension):
			return unit
	return null


# ---------- The shop ----------

## Fills the shop for a new planning phase and resets the reroll price. A locked shop is
## kept as it was left (bought slots stay empty) instead, and the lock comes off.
static func start_planning(player: PlayerState, combat_number: int) -> void:
	player.reroll_cost = REROLL_START
	player.keepsake_bought = false   # the discounted Keepsake can be bought once a round
	if player.shop_locked:
		player.shop_locked = false
		return   # a promised unit waits for the next fresh shop
	roll_unit_offers(player, combat_number, player.promised_units)
	player.promised_units.clear()
	roll_shard_offers(player)
	roll_keepsake_offer(player, combat_number)


static func tier_unlocked(tier: int, combat_number: int) -> bool:
	return combat_number >= TIER_FIRST_COMBAT.get(tier, 1)


## Three different units of the player's faction, from the tiers unlocked for `combat_number`.
## Units in `promised` (whose tier is unlocked) are sure to be among them.
static func roll_unit_offers(player: PlayerState, combat_number: int, promised: Array[UnitData] = []) -> void:
	var pool := roster_for(player.faction).filter(func(d): return tier_unlocked(d.tier, combat_number))
	pool.shuffle()
	var offers: Array[UnitData] = []
	for data in promised:
		if pool.has(data) and offers.size() < UNIT_OFFERS:
			offers.append(data)
			pool.erase(data)
	offers.append_array(pool.slice(0, UNIT_OFFERS - offers.size()))
	offers.shuffle()   # so the promised one isn't always in the first slot
	player.unit_offers.assign(offers)


## Three different Shards.
static func roll_shard_offers(player: PlayerState) -> void:
	var pool := shards().duplicate()
	pool.shuffle()
	player.shard_offers.assign(pool.slice(0, SHARD_OFFERS))


## One random Keepsake once they're unlocked for `combat_number`, else none.
## Once it's been bought this round, rerolls don't bring another until the next round.
static func roll_keepsake_offer(player: PlayerState, combat_number: int) -> void:
	player.keepsake_offer = keepsakes().pick_random() \
			if keepsake_unlocked(combat_number) and not player.keepsake_bought else null


static func keepsake_unlocked(combat_number: int) -> bool:
	return combat_number >= KEEPSAKE_FIRST_COMBAT


## Rerolls the units, the Shards and the Keepsake together. The price goes up each time.
static func reroll(player: PlayerState, combat_number: int) -> bool:
	if player.reserve < player.reroll_cost:
		return false
	player.reserve -= player.reroll_cost
	player.spent(0, player.reroll_cost)
	player.reroll_cost += REROLL_STEP
	roll_unit_offers(player, combat_number)
	roll_shard_offers(player)
	roll_keepsake_offer(player, combat_number)
	return true


static func buy_shard_offer(player: PlayerState, slot: int) -> bool:
	if slot < 0 or slot >= player.shard_offers.size() or player.reserve < SHARD_COST:
		return false
	player.reserve -= SHARD_COST
	player.spent(0, SHARD_COST)
	player.inventory.append(player.shard_offers[slot])
	player.shard_offers.remove_at(slot)
	return true


static func buy_keepsake_offer(player: PlayerState) -> bool:
	if player.keepsake_offer == null or player.reserve < KEEPSAKE_COST:
		return false
	player.reserve -= KEEPSAKE_COST
	player.spent(0, KEEPSAKE_COST)
	player.inventory.append(player.keepsake_offer)
	player.keepsake_offer = null
	player.keepsake_bought = true
	return true


# ---------- Items ----------

static func sell_value(item: Keepsake) -> int:
	if item.is_shard:
		return SHARD_SELL
	var value := floori(item.base_keepsake().get_reserve_value() * KEEPSAKE_SELL_SHARE)
	return value + (SHARD_SELL if item.is_empowered() else 0)   # empowered: its Shard too


## Sells a Shard or keepsake from the inventory (keepsakes on a unit stay on it).
static func sell_item(player: PlayerState, index: int) -> bool:
	if index < 0 or index >= player.inventory.size():
		return false
	player.reserve += sell_value(player.inventory[index])
	player.inventory.remove_at(index)
	return true


## The keepsake two Shards make, or null.
static func combine_result(a: Keepsake, b: Keepsake) -> Keepsake:
	if a == null or b == null or not a.is_shard or not b.is_shard:
		return null
	for keepsake in keepsakes():
		var k := keepsake as Keepsake
		if (k.first_shard == a.first_shard and k.second_shard == b.first_shard) \
				or (k.first_shard == b.first_shard and k.second_shard == a.first_shard):
			return k
	return null


## Combines two Shards from the inventory into their keepsake, which goes in the inventory.
static func combine(player: PlayerState, index_a: int, index_b: int) -> bool:
	if index_a == index_b or index_a < 0 or index_b < 0 \
			or index_a >= player.inventory.size() or index_b >= player.inventory.size():
		return false
	var result := combine_result(player.inventory[index_a], player.inventory[index_b])
	if result == null:
		return false
	for index in [maxi(index_a, index_b), mini(index_a, index_b)]:   # higher first, so the lower index stays right
		player.inventory.remove_at(index)
	player.inventory.append(result)
	return true


# ---------- Keepsake Empowering ----------

## Players can empower Keepsakes from this round on (round 9 is the second Neutral
## Encounter, so the first chance is the planning before round 10's combat).
const EMPOWER_ROUND := 9


static func empowering_open(round_number: int) -> bool:
	return round_number >= EMPOWER_ROUND


## How many empowered Keepsakes an army may own in round `round_number` (on its units and
## loose): none before EMPOWER_ROUND, then 1, plus 1 after each later Neutral Encounter.
static func empowered_limit(round_number: int) -> int:
	if not empowering_open(round_number):
		return 0
	var limit := 1
	for r in range(EMPOWER_ROUND + 1, round_number + 1):
		if is_encounter_round(r) and encounter_kind(encounter_number(r)) == EncounterKind.NEUTRAL:
			limit += 1
	return limit


## Empowered Keepsakes the player owns: on its units and in its inventory.
static func empowered_owned(player: PlayerState) -> int:
	var count := 0
	for unit in player.units:
		count += unit.empowered_count()
	for item in player.inventory:
		if item != null and item.is_empowered():
			count += 1
	return count


## The empowered Keepsake a finished Keepsake and a Shard make (in either order), or null.
## Rules about the round and the unit wearing it are checked by can_empower.
static func empower_result(a: Keepsake, b: Keepsake) -> Keepsake:
	if a == null or b == null or a.is_shard == b.is_shard:
		return null
	var keepsake := b if a.is_shard else a
	var shard := a if a.is_shard else b
	return keepsake.empowered(shard.first_shard)


## True if `keepsake` (worn by `wearer`, or null if it's loose) may be empowered by `shard`
## in round `round_number`. The wearer may carry only so many empowered Keepsakes, and the
## army only empowered_limit in all (`player`; null skips that check).
static func can_empower(keepsake: Keepsake, shard: Keepsake, wearer: ArmyUnit, round_number: int, player: PlayerState = null) -> bool:
	if not empowering_open(round_number) or empower_result(keepsake, shard) == null:
		return false
	if player != null and empowered_owned(player) >= empowered_limit(round_number):
		return false
	return wearer == null or wearer.empowered_count() < wearer.empowered_cap()


## Empowers `keepsake` with `shard`, both found in the player's inventory or on their units.
## The Shard is used up; the empowered copy takes the Keepsake's place. Returns that copy,
## or null if it couldn't be done.
static func empower(player: PlayerState, keepsake: Keepsake, shard: Keepsake, round_number: int) -> Keepsake:
	var wearer := wearer_of(player, keepsake)
	if not can_empower(keepsake, shard, wearer, round_number, player):
		return null
	if not player.inventory.has(shard):
		return null   # only loose Shards: one on a unit comes off first
	var result := empower_result(keepsake, shard)
	if wearer != null:
		wearer.items[wearer.items.find(keepsake)] = result
	else:
		var at := player.inventory.find(keepsake)
		if at == -1:
			return null
		player.inventory[at] = result
	player.inventory.remove_at(player.inventory.find(shard))
	return result


## The unit carrying `item`, or null if none does.
static func wearer_of(player: PlayerState, item: Keepsake) -> ArmyUnit:
	for unit in player.units:
		if unit.items.has(item):
			return unit
	return null


## Moves an item from the inventory onto a unit. Keepsakes stay on for good.
static func equip(player: PlayerState, unit: ArmyUnit, index: int) -> bool:
	if index < 0 or index >= player.inventory.size() or unit.items.size() >= unit.keepsake_slots():
		return false
	if not unit.accepts(player.inventory[index]):
		return false   # never two of the same completed Keepsake, nor too many empowered ones
	unit.items.append(player.inventory[index])
	player.inventory.remove_at(index)
	return true


## Takes a Shard off a unit, back to the inventory. Keepsakes can't come off.
static func unequip(player: PlayerState, unit: ArmyUnit, item_index: int) -> bool:
	if item_index < 0 or item_index >= unit.items.size() or not unit.items[item_index].is_shard:
		return false
	player.inventory.append(unit.items[item_index])
	unit.items.remove_at(item_index)
	return true


# ---------- The board ----------

## The player's own cells (the bottom half), back row first, each row left to right.
static func own_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for r in range(GRID_ROWS - 1, floori(GRID_ROWS / 2.0) - 1, -1):
		var q_start := -floori(r / 2.0)
		for i in GRID_COLUMNS:
			cells.append(Vector2i(q_start + i, r))
	return cells


static func is_own_cell(cell: Vector2i) -> bool:
	return own_cells().has(cell)


## The cell straight across the board: how the other player's army is laid out on your
## screen, since both players see themselves at the bottom.
static func mirror_cell(cell: Vector2i) -> Vector2i:
	var r := GRID_ROWS - 1 - cell.y
	var column := cell.x + floori(cell.y / 2.0)
	var mirrored_column := GRID_COLUMNS - 1 - column
	return Vector2i(mirrored_column - floori(r / 2.0), r)


## Places a unit, swapping with whoever stood there. Bench units moved off a cell go to
## the bench; a unit that already stood somewhere swaps cells with the occupant.
static func place(player: PlayerState, unit: ArmyUnit, cell: Vector2i) -> bool:
	if not is_own_cell(cell):
		return false
	var other := player.unit_at(cell)
	if other != null and other != unit:
		if unit.placed:
			other.cell = unit.cell
		else:
			other.placed = false
	unit.cell = cell
	unit.placed = true
	return true


static func bench(unit: ArmyUnit) -> void:
	unit.placed = false


## Puts every bench unit on the board: the leftmost free cell of the back row, then the
## next row forward, and so on.
static func auto_place_bench(player: PlayerState) -> void:
	for unit in player.bench_units():
		for cell in own_cells():
			if player.unit_at(cell) == null:
				unit.cell = cell
				unit.placed = true
				break
