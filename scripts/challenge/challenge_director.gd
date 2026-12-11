class_name ChallengeDirector
extends Node
## Runs one Challenge fight (see Challenge): puts the challenge's enemy on the far half as
## team 2, sends in Kreebles (Slay), keeps the score and ends the fight when time runs out
## (the BattleManager's challenge_mode ends it early only if the player's army falls).
## The match scene adds one for the player's own challenge; `fight` runs one without a
## screen, for the computer and the simulators.

signal finished(score: float)

const UNIT_SCENE := preload("uid://b3w2tay7iu387")   # scenes/battle_unit.tscn
const MIRRORED_ONE := preload("res://data/challenges/mirrored_one/mirrored_one.tres")
const KREEBLE := preload("res://data/challenges/kreeble/kreeble.tres")
const MONOLITH := preload("res://data/challenges/monolith/monolith.tres")
## Where the boss and the Monolith stand (axial cells, on the far half).
const BOSS_CELL := Vector2i(3, 1)
const MONOLITH_CELL := Vector2i(2, 2)
## Kreebles on the board when the fight starts.
const KREEBLES_AT_START := 4
const ENEMY_TEAM := 2

var kind: int = Challenge.Kind.SURVIVE
var round_number := 5
var manager: BattleManager
var grid: BattleGrid
var units_parent: Node

var time := 0.0
var kills := 0
var done := false
var score := 0.0
var _boss: BattleUnit
var _spawn_wait := 0.0
var _kreeble_data: UnitData


## Sets up the challenge and spawns its enemy. Call before manager.start_battle.
func setup(p_kind: int, p_round: int, p_manager: BattleManager, p_grid: BattleGrid, p_parent: Node) -> void:
	kind = p_kind
	round_number = p_round
	manager = p_manager
	grid = p_grid
	units_parent = p_parent
	manager.challenge_mode = true
	manager.overtime_after = 0.0   # no normal overtime: the Mirrored One has its own
	manager.battle_ended.connect(_on_battle_ended)
	var s := Challenge.settings()
	var step := Challenge.round_step(round_number)
	match kind:
		Challenge.Kind.SURVIVE:
			_boss = _spawn(_scaled(MIRRORED_ONE, 1.0 + s.survive_growth_per_round * step), BOSS_CELL)
		Challenge.Kind.EXCEL:
			_boss = _spawn(MONOLITH, MONOLITH_CELL)
			if _boss != null:
				_boss.set_meta(MonolithPassive.SCALE_META, 1.0 + s.excel_growth_per_round * step)
		Challenge.Kind.SLAY:
			_kreeble_data = _scaled(KREEBLE, 1.0 + s.slay_growth_per_round * step)
			for i in KREEBLES_AT_START:
				var cell := _free_edge_cell(false)
				if cell != Vector2i(-99, -99):
					_spawn(_kreeble_data, cell)


## A copy of `data` with its health and attributes x`scale`.
static func _scaled(data: UnitData, scale: float) -> UnitData:
	if is_equal_approx(scale, 1.0):
		return data
	var copy := data.duplicate() as UnitData
	copy.max_health = data.max_health * scale
	copy.might = data.might * scale
	copy.insight = data.insight * scale
	copy.celerity = data.celerity * scale
	return copy


func _spawn(data: UnitData, cell: Vector2i) -> BattleUnit:
	var unit := UNIT_SCENE.instantiate() as BattleUnit
	unit.data = data
	unit.team = ENEMY_TEAM
	unit.auto_place = false
	units_parent.add_child(unit)
	unit.place_at(cell)
	if kind == Challenge.Kind.SLAY:
		unit.died.connect(_on_kreeble_died)
	return unit


func _physics_process(delta: float) -> void:
	if done or manager == null or manager.phase != BattleManager.Phase.COMBAT:
		return
	time += delta
	if kind == Challenge.Kind.SLAY:
		_trickle(delta)
	if time >= Challenge.time_limit(kind):
		manager.finish(1)   # time's up: the army made it


## Slay: a Kreeble from a random free edge cell every so often, faster as the fight goes on.
func _trickle(delta: float) -> void:
	var s := Challenge.settings()
	_spawn_wait -= delta
	if _spawn_wait > 0.0:
		return
	var t := clampf(time / maxf(s.slay_time, 0.01), 0.0, 1.0)
	var step := Challenge.round_step(round_number)
	_spawn_wait += lerpf(s.slay_spawn_interval_start, s.slay_spawn_interval_end, t) / (1.0 + s.slay_spawn_rate_growth * step)
	var alive := 0
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team == ENEMY_TEAM:
			alive += 1
	if alive >= s.slay_max_alive + step:
		return
	var cell := _free_edge_cell(true)
	if cell == Vector2i(-99, -99):
		return
	var unit := _spawn(_kreeble_data, cell)
	manager.add_summon(unit)


## A random free cell on the board's edge; (-99, -99) if none. `in_combat` rolls with the
## fight's dice (CombatRng), so the same seed sends Kreebles to the same cells.
func _free_edge_cell(in_combat: bool) -> Vector2i:
	var edge: Array = []
	for cell in grid.all_cells():
		var column: int = cell.x + floori(cell.y / 2.0)
		var on_edge: bool = cell.y == 0 or cell.y == grid.rows - 1 or column == 0 or column == grid.columns - 1
		if on_edge and grid.can_place(cell):
			edge.append(cell)
	if edge.is_empty():
		return Vector2i(-99, -99)
	return CombatRng.pick(edge) if in_combat else edge[randi() % edge.size()]


func _on_kreeble_died(_unit: BattleUnit) -> void:
	if not done:
		kills += 1


func current_score() -> float:
	match kind:
		Challenge.Kind.SURVIVE:
			return minf(time, Challenge.time_limit(kind))
		Challenge.Kind.SLAY:
			return float(kills)
	return MonolithPassive.damage_taken(_boss)


func _on_battle_ended(_winner: int) -> void:
	if done:
		return
	done = true
	score = current_score()
	finished.emit(score)


## What the challenge's enemy looks like, for the planning board: the boss or the Monolith
## where it will stand, or a few Kreebles. Returns the units it put under `parent`.
static func preview(p_kind: int, p_round: int, parent: Node) -> Array[BattleUnit]:
	var shown: Array[BattleUnit] = []
	var s := Challenge.settings()
	var step := Challenge.round_step(p_round)
	var picks := []   # [data, cell]
	match p_kind:
		Challenge.Kind.SURVIVE:
			picks.append([_scaled(MIRRORED_ONE, 1.0 + s.survive_growth_per_round * step), BOSS_CELL])
		Challenge.Kind.EXCEL:
			picks.append([MONOLITH, MONOLITH_CELL])
		Challenge.Kind.SLAY:
			var data := _scaled(KREEBLE, 1.0 + s.slay_growth_per_round * step)
			for cell in [Vector2i(1, 0), Vector2i(3, 0), Vector2i(5, 0), Vector2i(0, 2)]:
				picks.append([data, cell])
	for pick in picks:
		var unit := UNIT_SCENE.instantiate() as BattleUnit
		unit.data = pick[0]
		unit.team = ENEMY_TEAM
		unit.auto_place = false
		parent.add_child(unit)
		unit.place_at(pick[1])
		shown.append(unit)
	return shown


## Runs `army` (with its Ascensions) through challenge `p_kind` at `p_round` with no
## screen, under `host` (cleared before and after, like BattleArena.fight). Returns
## {score, level}.
static func fight(host: Node, army: Array[ArmyUnit], ascensions: Array[Ascension], p_kind: int, p_round: int,
		combat_seed: int = -1) -> Dictionary:
	BattleArena.clear(host)
	var p_grid := BattleGrid.new()
	p_grid.show_debug = false
	host.add_child(p_grid)
	var p_manager := BattleManager.new()
	p_manager.auto_start = false
	p_manager.combat_seed = combat_seed
	host.add_child(p_manager)
	ArmySpawner.spawn(army, 1, false, host, ascensions)
	var director := ChallengeDirector.new()
	host.add_child(director)
	director.setup(p_kind, p_round, p_manager, p_grid, host)
	var tree := host.get_tree()
	await tree.physics_frame
	p_manager.start_battle()
	var guard := 0.0
	while not director.done and guard < Challenge.time_limit(p_kind) + 5.0:
		await tree.physics_frame
		guard += 1.0 / 60.0
	if not director.done:
		p_manager.finish(1)
	var result := {"score": director.score, "level": Challenge.level_for(p_kind, p_round, director.score)}
	BattleArena.clear(host)
	return result
