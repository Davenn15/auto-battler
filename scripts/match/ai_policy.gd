class_name AiPolicy
extends RefCounted
## How the computer opponent makes its candidate plans: a "strategy" of numbers (the
## genome) that biases what it buys, how often it rerolls, saves, combines and equips, and
## how it lays out its army. The planner still tests the plans in battle and keeps the
## best; the strategy decides which plans get tried. The match simulator evolves these.
##
## The default strategy is the plain one the game uses.

## Every number in the genome, with its default and the range evolution may move it in.
const RANGES := {
	"unit_rate": [3.0, 0.5, 6.0],      # weight of each affordable unit slot in the shop
	"upgrade_bias": [1.0, 0.2, 4.0],   # extra weight on upgrades of owned units
	"buff_bias": [1.0, 0.1, 4.0],      # extra weight on Reserve buffs of maxed units
	"shard_rate": [1.0, 0.1, 4.0],     # weight of each affordable Shard slot
	"reroll_rate": [0.3, 0.0, 0.9],    # chance a reroll is one of the options at each step
	"save_rate": [0.08, 0.0, 0.4],     # chance to stop shopping at each step
	"reserve_floor": [0.0, 0.0, 20.0], # Reserve it won't spend below on Shards and rerolls
	"combine_rate": [0.5, 0.0, 1.0],   # chance to combine another pair of loose Shards
	"equip_rate": [0.85, 0.0, 1.0],    # chance to put each loose item on a unit
	"layout_rate": [0.5, 0.0, 1.0],    # chance to re-lay the army front-liners first
	"front_row": [1.0, 0.0, 1.0],      # chance front-liners take the very front row (else one back)
	"back_row": [1.0, 0.0, 1.0],       # chance the others take the very back row (else one forward)
	"center_bias": [0.0, 0.0, 1.0],    # chance to fill columns from the middle outward
	"keepsake_sense": [1.5, 0.0, 4.0], # how closely items go to the units KeepsakeSense rates best, and which Shards it combines
	"shard_sense": [0.7, 0.0, 3.0],    # how much KeepsakeSense steers which Shards it buys
}

## How a plan treats Shards. Plans take turns (by variant), so each is tested every round:
##   KEEP: the old habit. Combine loose pairs only sometimes; equip Shards straight away.
##   POOL: take every Shard off the units, combine as many pairs as possible, re-equip.
##   HOLD: combine every loose pair; a leftover Shard waits loose instead of being equipped.
enum ShardHandling { KEEP, POOL, HOLD }
const SHARD_HANDLING := [ShardHandling.KEEP, ShardHandling.POOL, ShardHandling.HOLD]

var genome := {}


func _init() -> void:
	for key in RANGES:
		genome[key] = RANGES[key][0]
	genome["units"] = {}     # unit name -> buy weight multiplier
	genome["paths"] = {}     # unit name -> [chance of A at level 1, chance of the first choice at level 2]
	genome["shards"] = {}    # Shard kind name -> buy weight multiplier
	for data in MatchRules.roster():
		genome["units"][data.display_name] = 1.0
		genome["paths"][data.display_name] = [0.5, 0.5]
	for kind in Shard.NAMES:
		genome["shards"][Shard.NAMES[kind]] = 1.0


## The strategy the match simulator trained (tools/match_sim.gd --install). The computer
## opponent and real_sim use it when it's there; without it they use the default.
const TRAINED_PATH := "res://data/ai/trained_policy.json"


static func has_trained() -> bool:
	return FileAccess.file_exists(TRAINED_PATH)


## The trained strategy, or the default one if there's none (or it can't be read). Genes
## it doesn't mention (units added since it was trained) keep their defaults.
static func load_trained() -> AiPolicy:
	if not has_trained():
		return AiPolicy.new()
	var d = JSON.parse_string(FileAccess.get_file_as_string(TRAINED_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		push_warning("AiPolicy: couldn't read %s; using the default strategy." % TRAINED_PATH)
		return AiPolicy.new()
	return from_dict(d)


## Saves `genome` as the trained strategy the game uses from now on.
static func save_trained(p_genome: Dictionary) -> void:
	var file := FileAccess.open(TRAINED_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(p_genome, "  "))
	file.close()


static func from_dict(d: Dictionary) -> AiPolicy:
	var policy := AiPolicy.new()
	for key in d:
		if d[key] is Dictionary and policy.genome.get(key) is Dictionary:
			policy.genome[key].merge(d[key], true)   # units/paths/shards: keep defaults for ones it doesn't list
		else:
			policy.genome[key] = d[key]
	return policy


func to_dict() -> Dictionary:
	return genome.duplicate(true)


## A random strategy, for the first generation.
static func random() -> AiPolicy:
	var policy := AiPolicy.new()
	for key in RANGES:
		policy.genome[key] = randf_range(RANGES[key][1], RANGES[key][2])
	for name in policy.genome["units"]:
		policy.genome["units"][name] = exp(randf_range(-1.2, 1.2))
		policy.genome["paths"][name] = [randf(), randf()]
	for name in policy.genome["shards"]:
		policy.genome["shards"][name] = exp(randf_range(-1.2, 1.2))
	return policy


## A copy with small random changes.
func mutated(strength: float = 0.25) -> AiPolicy:
	var child := AiPolicy.from_dict(to_dict())
	var g := child.genome
	for key in RANGES:
		if randf() < 0.35:
			var span: float = RANGES[key][2] - RANGES[key][1]
			g[key] = clampf(g[key] + randfn(0.0, strength * span * 0.5), RANGES[key][1], RANGES[key][2])
	for name in g["units"]:
		if randf() < 0.3:
			g["units"][name] = clampf(g["units"][name] * exp(randfn(0.0, strength * 2.0)), 0.05, 20.0)
		if randf() < 0.2:
			var p: Array = g["paths"][name]
			g["paths"][name] = [clampf(p[0] + randfn(0.0, strength), 0.0, 1.0), clampf(p[1] + randfn(0.0, strength), 0.0, 1.0)]
	for name in g["shards"]:
		if randf() < 0.3:
			g["shards"][name] = clampf(g["shards"][name] * exp(randfn(0.0, strength * 2.0)), 0.05, 20.0)
	return child


## Half of each number from each parent.
static func crossover(a: AiPolicy, b: AiPolicy) -> AiPolicy:
	var child := AiPolicy.from_dict(a.to_dict())
	var g := child.genome
	for key in RANGES:
		if randf() < 0.5:
			g[key] = b.genome[key]
	for table in ["units", "paths", "shards"]:
		for name in g[table]:
			if randf() < 0.5 and b.genome[table].has(name):
				g[table][name] = b.genome[table][name]
	return child


# ---------- Making a plan ----------

## Spends `p`'s money on shop actions chosen by the strategy, then combines, equips and
## places. `variant` 0 always re-lays the army; others follow layout_rate.
func make_plan(p: PlayerState, combat_number: int, variant: int) -> Dictionary:
	var g := genome
	var stats := {"units": 0, "upgrades": 0, "buffs": 0, "shards": 0, "keepsakes": 0, "rerolls": 0, "combines": 0}
	for step in 40:
		var options: Array = []   # [weight, kind, slot]
		for slot in p.unit_offers.size():
			var data := p.unit_offers[slot]
			var info := MatchRules.offer_info(p, data)
			if not MatchRules.can_afford(p, info):
				continue
			var weight: float = g["unit_rate"] * float(g["units"].get(data.display_name, 1.0))
			if info["kind"] == "buff":
				if p.reserve - info["reserve"] < g["reserve_floor"]:
					continue
				weight *= g["buff_bias"]
			options.append([weight, "unit", slot])
		# Upgrades come from each owned unit's menu, weighted unit_rate x the unit's weight x
		# upgrade_bias.
		for index in p.units.size():
			var unit := p.units[index]
			if MatchRules.can_buy_upgrade(p, unit):
				var weight: float = g["unit_rate"] * float(g["units"].get(unit.data.display_name, 1.0)) * g["upgrade_bias"]
				options.append([weight, "upgrade", index])
		# KeepsakeSense only changes which Shards it prefers, not how many it buys: each
		# offer is rated against the average offer.
		var desires: Array = p.shard_offers.map(func(offer): return _shard_desire(p, offer))
		var average_desire := 0.0
		for d in desires:
			average_desire += d / desires.size()
		for slot in p.shard_offers.size():
			if p.reserve - MatchRules.SHARD_COST >= g["reserve_floor"]:
				var name: String = Shard.NAMES[p.shard_offers[slot].first_shard]
				var weight: float = g["shard_rate"] * float(g["shards"].get(name, 1.0))
				weight *= exp(float(g.get("shard_sense", 0.0)) * (desires[slot] - average_desire))
				options.append([weight, "shard", slot])
		# The discounted Keepsake: as likely as a Shard, then rated the same way against
		# the average Shard on offer (so a Keepsake that suits the army is wanted more).
		if p.keepsake_offer != null and p.reserve - MatchRules.KEEPSAKE_COST >= g["reserve_floor"]:
			var weight: float = g["shard_rate"]
			weight *= exp(float(g.get("shard_sense", 0.0)) * (_army_score(p, p.keepsake_offer) - average_desire))
			options.append([weight, "keepsake", 0])
		if p.reserve - p.reroll_cost >= g["reserve_floor"] + MatchRules.SHARD_COST and randf() < g["reroll_rate"]:
			options.append([1.0, "reroll", 0])
		if options.is_empty() or randf() < g["save_rate"]:
			break
		var pick: Array = _weighted(options)
		match pick[1]:
			"unit":
				var data := p.unit_offers[pick[2]]
				var owned := p.find_unit(data)
				if owned != null:
					stats["buffs"] += 1
				else:
					stats["units"] += 1
				MatchRules.buy_unit_offer(p, pick[2])
			"upgrade":
				var unit := p.units[pick[2]]
				if MatchRules.buy_upgrade(p, unit, _path_choice(unit)):
					stats["upgrades"] += 1
			"shard":
				MatchRules.buy_shard_offer(p, pick[2])
				stats["shards"] += 1
			"keepsake":
				MatchRules.buy_keepsake_offer(p)
				stats["keepsakes"] += 1
			"reroll":
				MatchRules.reroll(p, combat_number)
				stats["rerolls"] += 1
	# What to do with Shards differs from plan to plan, so the planner's test battles decide
	# whether combining pays off (see SHARD_HANDLING).
	var handling: int = SHARD_HANDLING[variant % SHARD_HANDLING.size()]
	if handling == ShardHandling.POOL:
		_pull_shards_off(p)   # every Shard the army has becomes available to combine
	var combine_all := handling != ShardHandling.KEEP
	var sense: float = g.get("keepsake_sense", 0.0)
	while combine_all or randf() < g["combine_rate"]:
		# Every pair of loose Shards, rated by how well its keepsake suits the army.
		var pairs: Array = []
		var scores: Array = []
		for i in p.inventory.size():
			for j in range(i + 1, p.inventory.size()):
				var result := MatchRules.combine_result(p.inventory[i], p.inventory[j])
				if result != null:
					pairs.append([i, j])
					scores.append(_army_score(p, result))
		if pairs.is_empty():
			break
		var pair: Array = pairs[KeepsakeSense.weighted_pick(pairs, scores, sense)]
		if MatchRules.combine(p, pair[0], pair[1]):
			stats["combines"] += 1
		else:
			break
	if MatchRules.empowering_open(combat_number * 2):   # combat n is round 2n
		stats["empowers"] = empower_all(p, combat_number * 2)
	# Items go out best first, each to a unit picked by how well it suits them.
	var order: Array = range(p.inventory.size())
	var item_scores := {}
	for i in order:
		item_scores[i] = _army_score(p, p.inventory[i])
	order.sort_custom(func(a, b): return item_scores[a] > item_scores[b])
	var placed: Array[int] = []
	for i in order:
		var open: Array = p.units.filter(func(u): return u.items.size() < u.keepsake_slots())
		if open.is_empty():
			break
		if handling == ShardHandling.HOLD and p.inventory[i].is_shard:
			continue   # a lone Shard waits loose for a partner
		var item: Keepsake = p.inventory[i]
		open = open.filter(func(u): return u.accepts(item))   # no second copy, nor too many empowered
		if open.is_empty():
			continue
		if randf() < g["equip_rate"]:
			var fits: Array = open.map(func(u): return KeepsakeSense.score_for(p.inventory[i], u))
			var unit: ArmyUnit = open[KeepsakeSense.weighted_pick(open, fits, sense)]
			unit.items.append(p.inventory[i])
			placed.append(i)
	placed.sort()
	for k in range(placed.size() - 1, -1, -1):   # highest index first, so the rest stay right
		p.inventory.remove_at(placed[k])
	if variant == 0 or randf() < g["layout_rate"]:
		lay_out(p, g)
	MatchRules.auto_place_bench(p)
	use_chosen_hex(p)   # Forn: every plan, whether it laid out afresh or kept the old layout
	# Once all Aura has been granted, whatever it didn't spend goes into the army-wide boost.
	if MatchRules.can_sink_aura(p):
		MatchRules.sink_aura(p)
	return stats


## Keepsake Empowering, the simple rule: every loose Shard that can empower a Keepsake
## does (up to the army's limit), Keepsakes already on a unit (with room for another
## empowered one) first, then loose ones. Returns how many it empowered.
static func empower_all(p: PlayerState, round_number: int) -> int:
	var done := 0
	var progress := true
	while progress:
		progress = false
		for shard in p.inventory.duplicate():
			if not shard.is_shard:
				continue
			var target := _empower_target(p, shard, round_number)
			if target != null and MatchRules.empower(p, target, shard, round_number) != null:
				done += 1
				progress = true
				break   # the inventory changed: look again
	return done


static func _empower_target(p: PlayerState, shard: Keepsake, round_number: int) -> Keepsake:
	for unit in p.units:
		for item in unit.items:
			if MatchRules.can_empower(item, shard, unit, round_number, p):
				return item
	for item in p.inventory:
		if MatchRules.can_empower(item, shard, null, round_number, p):
			return item
	return null


## How well `item` suits the best unit in the army that still has a free slot (KeepsakeSense
## scale). An army with no free slot rates everything 0.
static func _army_score(p: PlayerState, item: Keepsake) -> float:
	var best := KeepsakeSense.best_score(item, p.units)
	return best if best > -INF else 0.0


## How much the army wants a Shard on offer: the best keepsake it would make with a Shard
## already held, or failing that, how good its keepsakes are for the army on average.
static func _shard_desire(p: PlayerState, offer: Keepsake) -> float:
	var desire := -INF
	for item in p.inventory:
		var result := MatchRules.combine_result(offer, item)
		if result != null:
			desire = maxf(desire, _army_score(p, result))
	var potential := 0.0
	var recipes := 0
	for keepsake in MatchRules.keepsakes():
		if keepsake.first_shard == offer.first_shard or keepsake.second_shard == offer.first_shard:
			potential += _army_score(p, keepsake)
			recipes += 1
	if recipes > 0:
		desire = maxf(desire, potential / recipes)
	return clampf(desire, -2.0, 3.0) if desire > -INF else 0.0


## Takes every Shard off the army's units and back into the inventory. Keepsakes stay on.
static func _pull_shards_off(p: PlayerState) -> void:
	for unit in p.units:
		for i in range(unit.items.size() - 1, -1, -1):
			if unit.items[i].is_shard:
				MatchRules.unequip(p, unit, i)


func _path_choice(unit: ArmyUnit) -> int:
	var count := MatchRules.upgrade_choices(unit).size()
	if count <= 1:
		return 0
	var chances: Array = genome["paths"].get(unit.data.display_name, [0.5, 0.5])
	var first_chance: float = chances[mini(unit.level(), 1)]
	return 0 if randf() < first_chance else randi_range(1, count - 1)


static func _weighted(options: Array) -> Array:
	var total := 0.0
	for option in options:
		total += option[0]
	var roll := randf() * total
	for option in options:
		roll -= option[0]
		if roll <= 0.0:
			return option
	return options[options.size() - 1]


## Front-liners toward the front, everyone else toward the back. With a genome, it picks
## which row each group starts from and whether columns fill from the middle; without
## one, the very front and very back rows in random columns.
static func lay_out(p: PlayerState, g: Dictionary = {}) -> void:
	var front_row := floori(MatchRules.GRID_ROWS / 2.0) + (0 if randf() < float(g.get("front_row", 1.0)) else 1)
	var back_row := MatchRules.GRID_ROWS - 1 - (0 if randf() < float(g.get("back_row", 1.0)) else 1)
	var centered := randf() < float(g.get("center_bias", 0.0))
	var column_key := {}
	for cell in MatchRules.own_cells():
		var column := cell.x + floori(cell.y / 2.0)
		column_key[cell] = absf(column - (MatchRules.GRID_COLUMNS - 1) / 2.0) + randf() * 0.5 if centered else randf() * 8.0
	var cells := MatchRules.own_cells()
	cells.sort_custom(func(a, b): return absi(a.y - front_row) * 100 + column_key[a] < absi(b.y - front_row) * 100 + column_key[b])
	var back := MatchRules.own_cells()
	back.sort_custom(func(a, b): return absi(a.y - back_row) * 100 + column_key[a] < absi(b.y - back_row) * 100 + column_key[b])
	var taken := {}
	for unit in p.units:
		unit.placed = false
	for unit in p.units:
		var pick := {"data": unit.data, "path": unit.path}
		var list: Array = cells if RandomTeams.is_frontline(pick) else back
		for cell in list:
			if not taken.has(cell):
				taken[cell] = true
				unit.cell = cell
				unit.placed = true
				break


## Forn: share of plans that move a random unit onto the Chosen hex. The planner fights
## every plan it tries, so those fights settle whether it pays and which unit gains most.
const CHOSEN_TRY := 0.75


## Moves a random placed unit onto the Chosen hex (swapping with whoever stands there),
## in CHOSEN_TRY of plans. Nothing outside Forn.
static func use_chosen_hex(p: PlayerState) -> void:
	var cell := Dimension.chosen_cell
	if Dimension.current != Dimension.Kind.FORN or cell == Dimension.NO_CELL or randf() >= CHOSEN_TRY:
		return
	var placed := p.units.filter(func(u): return u.placed)
	if placed.is_empty():
		return
	var mover: ArmyUnit = placed.pick_random()
	if mover.cell == cell:
		return
	var occupant: ArmyUnit = p.unit_at(cell)
	if occupant != null:
		occupant.cell = mover.cell
	mover.cell = cell
