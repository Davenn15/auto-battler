class_name Dimension
extends RefCounted
## Dimensions: round 1 picks one at random for the whole match. It changes how the match
## plays and how the board looks. Effects reach players' armies only (ArmySpawner sets
## BattleUnit.dimension_on), never Challenge enemies. Numbers: DimensionSettings.

enum Kind {KADD, ZIP_NEN, TELPARIO, MURDERWORLD, CALIL_HOARN, FORN}
const NONE := -1
const KINDS: Array[int] = [Kind.KADD, Kind.ZIP_NEN, Kind.TELPARIO, Kind.MURDERWORLD, Kind.CALIL_HOARN, Kind.FORN]
const NAMES := ["Kadd", "Zip-Nen", "Telpario", "Murderworld", "Calil Hoarn", "Forn"]
const FLAVOURS := [
	"A barren desert-steppe where weathered stone constructs battle each other endlessly.",
	"An unstable cosmic river coursing with magical energies.",
	"A shining metropolis hurtling through space on a massive comet.",
	"A delirious wasteland drowned in an addictive bloodlike fluid.",
	"A frozen mountain that is home to all kinds of vicious beasts that prey on lost travelers.",
	"A greyscale world housed on the inside of a planet. A massive spherical mechanism at its center fires random spotlights across the dimension that give powers to those who bask in their light.",
]
## Placeholder looks until the real backgrounds and board skins: [background, hex lines].
const COLORS := [
	[Color("3a2e22"), Color("c9a36b")],
	[Color("161340"), Color("7fc8ff")],
	[Color("1b2230"), Color("e8b860")],
	[Color("2a0d10"), Color("d94848")],
	[Color("1c2a36"), Color("9fd8f5")],
	[Color("2b2b2e"), Color("c8c8cc")],
]
const SETTINGS_PATH := "res://data/dimensions/dimension_settings.tres"

## The match's Dimension (NONE outside a match). Set by MatchGame, the sims and AI workers
## before any battle, since every battle in the process reads it.
static var current: int = NONE
## Forn: this round's Chosen hex, in a player's own (bottom-half) cells. Both players
## get the same one, so on the board the two are mirrored. NO_CELL outside Forn.
static var chosen_cell: Vector2i = NO_CELL
const NO_CELL := Vector2i(-999, -999)
static var _settings: DimensionSettings


static func settings() -> DimensionSettings:
	if _settings == null:
		_settings = load(SETTINGS_PATH) as DimensionSettings
		if _settings == null:
			_settings = DimensionSettings.new()
	return _settings


## A Dimension picked by the weights, from an RNG seeded with `rng_seed` (both online
## players pass the same seed, so they get the same Dimension).
static func pick(rng_seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var s := settings()
	var roll := rng.randf() * total_weight()
	for k in KINDS:
		roll -= s.weight(k)
		if roll < 0.0:
			return k
	for i in range(KINDS.size() - 1, -1, -1):   # rounding left a sliver: the last one that can come up
		if s.weight(KINDS[i]) > 0.0:
			return KINDS[i]
	return KINDS[-1]


## All the Dimensions' weights together.
static func total_weight() -> float:
	var total := 0.0
	for k in KINDS:
		total += settings().weight(k)
	return total


## Dimension `kind`'s chance of being picked, 0 to 1.
static func chance(kind: int) -> float:
	var total := total_weight()
	return settings().weight(kind) / total if total > 0.0 else 0.0


static func name_of(kind: int) -> String:
	return NAMES[kind] if kind >= 0 and kind < NAMES.size() else ""


static func effect_text(kind: int) -> String:
	var s := settings()
	match kind:
		Kind.KADD:
			return "All units gain %d%% health and %d%% Might, and %d Range (minimum 1)." % [
					roundi(s.kadd_health * 100.0), roundi(s.kadd_might * 100.0), s.kadd_range]
		Kind.ZIP_NEN:
			return "All units gain %s Insight, plus %s more every second of combat." % [
					_num(s.zip_nen_insight), _num(s.zip_nen_insight_per_second)]
		Kind.TELPARIO:
			return "Starting Aura +%d and Max Aura +%d." % [s.telpario_start_aura, s.telpario_max_aura]
		Kind.MURDERWORLD:
			return "After each Player Combat, each player's unit with the most kills gains a stack of Slaked: +%d%% Might, Celerity and Insight and -%s to each Ward for the rest of the match." % [
					roundi(s.slaked_attributes * 100.0), _num(s.slaked_wards)]
		Kind.CALIL_HOARN:
			return "%s seconds into combat, an Ice Monster drops onto a free cell on each half of the board. They attack anything in sight." % _num(s.ice_monster_drop_at)
		Kind.FORN:
			return "Every combat, a random hex on each side of the battlefield is Chosen. Units that start combat in the Chosen hex gain %d%% increased size, health, attributes and Wards." % roundi(s.forn_bonus * 100.0)
	return ""


static func _num(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else str(snappedf(x, 0.1))


static func background_color(kind: int = current) -> Color:
	return COLORS[kind][0] if kind >= 0 and kind < COLORS.size() else Color(0, 0, 0, 0)


static func line_color(kind: int = current) -> Color:
	return COLORS[kind][1] if kind >= 0 and kind < COLORS.size() else Color(1, 1, 1)


# ---------- Effects ----------

static func start_aura_bonus(kind: int = current) -> int:
	return settings().telpario_start_aura if kind == Kind.TELPARIO else 0


static func max_aura_bonus(kind: int = current) -> int:
	return settings().telpario_max_aura if kind == Kind.TELPARIO else 0


static func health_multiplier() -> float:
	return 1.0 + settings().kadd_health if current == Kind.KADD else 1.0


static func stat_multiplier(stat: Stats.Stat) -> float:
	return 1.0 + settings().kadd_might if current == Kind.KADD and stat == Stats.Stat.MIGHT else 1.0


static func range_change() -> int:
	return settings().kadd_range if current == Kind.KADD else 0


## At the start of each fight, for a unit the Dimension reaches.
static func on_battle_start(unit: BattleUnit) -> void:
	if current == Kind.ZIP_NEN:
		unit.add_status(InsightTide.new(settings().zip_nen_insight, settings().zip_nen_insight_per_second))
	if is_chosen(unit):
		unit.add_status(Chosen.new(settings().forn_bonus))


## Zip-Nen: Insight that grows over the fight.
class InsightTide extends Status:
	var start: float
	var per_second: float
	var elapsed := 0.0

	func _init(p_start: float, p_per_second: float) -> void:
		start = p_start
		per_second = p_per_second
		source_name = "Zip-Nen"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(_unit: BattleUnit, delta: float) -> void:
		elapsed += delta

	func modify_stat(_unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		return value + start + per_second * elapsed if which == Stats.Stat.INSIGHT else value


## Telpario's extra starting Aura (it also counts toward Max Aura, which rises as much).
static func give_start_aura(player: PlayerState) -> void:
	var bonus := start_aura_bonus()
	player.aura += bonus
	player.aura_received += bonus


# ---------- The round, for anything that scales with it ----------

## The round being played (MatchGame, the sims and AI copies keep it current), for the ice
## monsters' growth.
static var round_number := 2


# ---------- Murderworld: Slaked ----------

## The key in ArmyUnit.match_stats for Slaked stacks (a counter, like BattleUnit.MATCH_HEALTH).
const MATCH_SLAKED := 101

## This fight's kills and damage per army unit: Vector2i(team, army index) -> [kills, damage].
static var _tally := {}
## False for fights that don't award Slaked (Challenges).
static var _fight_counts := false


## A fight starts (BattleManager.start_battle): a fresh tally.
static func begin_fight(challenge: bool) -> void:
	_tally.clear()
	_fight_counts = not challenge and current == Kind.MURDERWORLD


static func _key(unit: BattleUnit) -> Variant:
	if unit == null or unit.is_summon or not unit.has_meta("army_index") or unit.team > 2:
		return null
	return Vector2i(unit.team, unit.get_meta("army_index"))


## `unit` landed a Kill.
static func note_kill(unit: BattleUnit) -> void:
	var key = _key(unit)
	if not _fight_counts or key == null:
		return
	if not _tally.has(key):
		_tally[key] = [0, 0.0]
	_tally[key][0] += 1


## Keeps `unit`'s damage this fight (when it dies, and at the end for the survivors).
static func note_damage(unit: BattleUnit) -> void:
	var key = _key(unit)
	if not _fight_counts or key == null:
		return
	if not _tally.has(key):
		_tally[key] = [0, 0.0]
	_tally[key][1] = maxf(_tally[key][1], unit.damage_dealt)


## The fight is over: each team's unit with the most kills (most damage breaks ties; none
## without a kill) gains a Slaked stack, added to `gains` (see ArmySpawner.collect_match_gains).
static func award_slaked(gains: Dictionary) -> void:
	if not _fight_counts:
		return
	for team in [1, 2]:
		var best = null
		for key in _tally:
			if key.x != team or _tally[key][0] <= 0:
				continue
			if best == null or _tally[key][0] > _tally[best][0] \
					or (_tally[key][0] == _tally[best][0] and _tally[key][1] > _tally[best][1]):
				best = key
		if best == null:
			continue
		if not gains.has(team):
			gains[team] = {}
		if not gains[team].has(best.y):
			gains[team][best.y] = {"stats": {}, "glory": 0, "lost": []}
		var stats: Dictionary = gains[team][best.y]["stats"]
		stats[MATCH_SLAKED] = stats.get(MATCH_SLAKED, 0.0) + 1.0
	_tally.clear()
	_fight_counts = false


## Slaked's stat change on a unit with `stacks` stacks (BattleUnit._apply_data).
static func apply_slaked(base_stats: Dictionary, stacks: float) -> void:
	if stacks <= 0.0:
		return
	var s := settings()
	for stat in [Stats.Stat.MIGHT, Stats.Stat.CELERITY, Stats.Stat.INSIGHT]:
		base_stats[stat] = base_stats.get(stat, 0.0) * (1.0 + s.slaked_attributes * stacks)
	for stat in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
		base_stats[stat] = base_stats.get(stat, 0.0) - s.slaked_wards * stacks


## A small blood-red counter at the unit's top-left corner (Glory's sits top-right).
static func slaked_badge(unit: BattleUnit) -> void:
	var stacks := int(unit.match_stats.get(MATCH_SLAKED, 0.0))
	var badge := unit.get_node_or_null("SlakedBadge") as SlakedBadge
	if stacks <= 0 or unit.sprite == null:
		if badge != null:
			badge.queue_free()
		return
	if badge == null:
		badge = SlakedBadge.new()
		badge.name = "SlakedBadge"
		badge.z_index = 13
		var size := unit.sprite.texture.get_size() * unit.sprite.scale if unit.sprite.texture != null else Vector2(32, 32)
		badge.position = Vector2(-size.x * 0.5 - 1.0, -size.y * 0.5 + 6.0)
		unit.add_child(badge)
	badge.count = stacks
	badge.queue_redraw()


class SlakedBadge extends Node2D:
	var count := 0

	func _draw() -> void:
		var text := str(count)
		var font := ThemeDB.fallback_font
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 8)
		var r := maxf(5.0, text_size.x / 2.0 + 2.0)
		draw_circle(Vector2.ZERO, r + 1.0, Color("d94848"))
		draw_circle(Vector2.ZERO, r, Color("3a0b0f"))
		draw_string(font, Vector2(-text_size.x / 2.0, font.get_ascent(8) / 2.0 - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("ffd0d0"))


# ---------- Calil Hoarn: ice monsters ----------

## The neutral team: fights everyone, and doesn't count for who wins.
const NEUTRAL_TEAM := 3
## Loaded when first needed, not preloaded: preloading unit data here would load UnitData
## while scripts that need it are still compiling (a loop through BattleManager and Synthecyst).
const ICE_MONSTER_PATH := "res://data/dimensions/ice_monster/ice_monster.tres"
const UNIT_SCENE_PATH := "uid://b3w2tay7iu387"   # scenes/battle_unit.tscn


## The Ice Monster's data as stored (shared: edits show everywhere).
static func ice_monster() -> UnitData:
	return load(ICE_MONSTER_PATH) as UnitData


## BattleManager asks every frame of a fight; true once it's time to drop the ice monsters.
static func ice_monsters_due(combat_time: float, challenge: bool) -> bool:
	return current == Kind.CALIL_HOARN and not challenge and combat_time >= settings().ice_monster_drop_at


## Drops an ice monster on a random free cell of the bottom half and one on its mirror cell
## up top. Nothing drops if no such pair of free cells is left.
static func drop_ice_monsters(manager: BattleManager) -> void:
	var grid := manager.get_tree().get_first_node_in_group("battle_grid") as BattleGrid
	if grid == null:
		return
	var pairs: Array = []
	for cell in MatchRules.own_cells():
		var mirror := MatchRules.mirror_cell(cell)
		if grid.can_place(cell) and grid.can_place(mirror) and cell != mirror:
			pairs.append(cell)
	if pairs.is_empty():
		return
	var cell: Vector2i = CombatRng.pick(pairs)
	var data := _ice_monster_data()
	var parent: Node = manager.get_parent()   # beside the armies, wherever they stand
	for node in manager.get_tree().get_nodes_in_group("units"):
		parent = node.get_parent()
		break
	for at in [cell, MatchRules.mirror_cell(cell)]:
		var unit := (load(UNIT_SCENE_PATH) as PackedScene).instantiate() as BattleUnit
		unit.data = data
		unit.team = NEUTRAL_TEAM
		unit.auto_place = false
		parent.add_child(unit)
		unit.place_at(at)
		manager.add_summon(unit)


## The ice monster, grown for the round.
static func _ice_monster_data() -> UnitData:
	@warning_ignore("integer_division")
	var step := maxi((round_number + 1) / 2 - 1, 0)   # display rounds after the first
	var scale := 1.0 + settings().ice_monster_growth_per_round * step
	var data := ice_monster().duplicate() as UnitData
	data.max_health *= scale
	data.might *= scale
	data.insight *= scale
	data.celerity *= scale
	return data


# ---------- Forn ----------

## Picks this round's Chosen hex (Forn only) from an RNG seeded with `rng_seed`: online
## both players pass the same seed, so both get the same cell.
static func pick_chosen(rng_seed: int) -> void:
	chosen_cell = NO_CELL
	if current != Kind.FORN:
		return
	var cells := MatchRules.own_cells()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	chosen_cell = cells[rng.randi() % cells.size()]


## True if `unit` stands on its side's Chosen hex: the cell itself on the bottom half,
## its mirror on the top half.
static func is_chosen(unit: BattleUnit) -> bool:
	if current != Kind.FORN or chosen_cell == NO_CELL:
		return false
	var cell := unit.cell
	return cell == chosen_cell if MatchRules.is_own_cell(cell) else cell == MatchRules.mirror_cell(chosen_cell)


## Forn: what a unit gets for starting combat on the Chosen hex: bigger, more max health,
## attributes (after everything else) and a percent Bolster to each Ward.
class Chosen extends Status:
	var bonus: float

	func _init(p_bonus: float) -> void:
		bonus = p_bonus
		source_name = "Forn"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		unit.max_health *= 1.0 + bonus
		unit.health *= 1.0 + bonus
		unit.forn_scale = 1.0 + bonus
		unit._update_sprite_size()

	func on_removed(unit: BattleUnit) -> void:
		if not is_instance_valid(unit):
			return
		unit.max_health /= 1.0 + bonus
		unit.health = minf(unit.health, unit.max_health)
		unit.forn_scale = 1.0
		unit._update_sprite_size()

	func modify_final_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat in [Stats.Stat.MIGHT, Stats.Stat.CELERITY, Stats.Stat.INSIGHT]:
			return value * (1.0 + bonus)
		return value

	func ward_percent(_unit: BattleUnit, stat: Stats.Stat) -> float:
		return bonus if Stats.is_ward(stat) else 0.0


const CHOSEN_GROUP := &"forn_chosen_marks"

## Puts the Chosen hex marks on `grid` (yours and its mirror), replacing any old ones;
## none outside Forn.
static func show_chosen(grid: BattleGrid) -> void:
	if not is_instance_valid(grid):
		return
	for mark in grid.get_tree().get_nodes_in_group(CHOSEN_GROUP):
		mark.queue_free()
	if current != Kind.FORN or chosen_cell == NO_CELL:
		return
	for cell in [chosen_cell, MatchRules.mirror_cell(chosen_cell)]:
		var mark := ChosenMark.new()
		mark.grid = grid
		mark.cell = cell
		mark.add_to_group(CHOSEN_GROUP)
		# On the board's own layer when it has one, so units always stand on top of it.
		var holder: Node = grid._drawer if is_instance_valid(grid._drawer) else grid
		holder.add_child(mark)


## The Chosen hex's look (option B, picked 2026-12-20): a pale fill with a pulsing white rim.
class ChosenMark extends Node2D:
	var grid: BattleGrid
	var cell: Vector2i
	var _age := 0.0
	const PULSE := 1.8   # seconds per pulse

	func _process(delta: float) -> void:
		_age += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(grid):
			return
		draw_colored_polygon(grid._hex_points(cell, 6), Color(0.95, 0.95, 0.95, 0.22))
		var glow := 0.4 + 0.6 * (0.5 + 0.5 * sin(_age * TAU / PULSE))
		draw_polyline(grid._hex_points(cell, 7), Color(1, 1, 1, glow), 2.5, true)
