class_name RandomBattle
extends Node2D
## Test scene: set up two teams by hand or roll random ones, then press Fight to watch them.
##
## The setup lives in static `teams` and `army_ascensions` (the model): the board is rebuilt
## from it after every change, and Reset fight reloads the scene, which rebuilds the same
## board. It lasts until the game closes.
## - Setup (RandomBattleSetup) is a window with both teams: Aura and Reserve ranges, faction,
##   Generate, and every unit's path, Keepsakes, Ascensions, lock and remove.
## - The roster strip (RosterStrip) along the bottom: drag a portrait onto the board to add
##   that unit to the half it lands in. Drag a unit on the board to move it in its half, or off
##   the board to remove it.

const UNIT_SCENE := preload("uid://b3w2tay7iu387")   # scenes/battle_unit.tscn
const PICK_RADIUS := 28.0   # how near a press must be to a unit's centre to grab it
const DRAG_START := 6.0     # pixels the mouse moves before a press becomes a drag
const OFF_BOARD := Vector2i(-999, -999)
const AURA_REROLLS := 10   # tries at an Aura value a team can be built from, before giving up

## Reserve per point of ARV the balance sim gives each team by default. This scene doesn't
## use it (its teams have their own Reserve ranges); tools/balance_sim.gd reads it from here.
@export_range(0.0, 3.0, 0.25) var reserve_scale: float = 1.0
@export_dir var units_dir: String = "res://data/units"
@export_dir var keepsakes_dir: String = "res://data/keepsakes"

## Settings the Setup window edits. Ranges are Vector2i(min, max); faction "" is Random.
static var settings := {
	"aura": {1: Vector2i(10, 90), 2: Vector2i(10, 90)},
	"reserve": {1: Vector2i(10, 90), 2: Vector2i(10, 90)},
	"faction": {1: "", 2: ""},
	"faction_boards": true,     # each team from one faction; off mixes every faction
	"max_team": 8,
	"duplicates": false,
	"frontline": true,          # every random team gets at least one front-liner
	"seed": 0,                  # 0 = a new random seed each Generate
	"random_ascensions": false, # Generate rolls Ascensions: ARV / 10 - 1 Encounters
	"ignore_rules": false,      # hand edits skip slot limits, duplicates and Ascension requirements
}
## team -> Array of units: {data, path: Array, items: Array[Keepsake], ascensions:
## Array[Ascension] (chosen-unit ones), cell: Vector2i, locked: bool}.
static var teams := {1: [], 2: []}
## team -> Array[Ascension]: army-wide ones every unit of the team has.
static var army_ascensions := {1: [], 2: []}
static var last_seed := 0
static var setup_open := false
static var _started := false   # the model was filled at least once

var roster: Array[UnitData] = []
var item_pools: Dictionary = {}

@onready var battle_manager: BattleManager = $"Battle Manager"
@onready var grid: BattleGrid = $BattleGrid
@onready var units_parent: Node = $BattleUnits
@onready var ui: Control = $CanvasLayer/UI
@onready var lineup_panel: LineupPanel = $CanvasLayer/UI/LineupPanel

var setup: RandomBattleSetup
var strip: RosterStrip
var fight_button: Button
var reset_button: Button

# Dragging: a roster portrait (_drag_data set) or a unit on the board (_drag_unit set).
var _drag_data: UnitData = null
var _drag_unit: BattleUnit = null
var _press_unit: BattleUnit = null   # pressed but not yet moved far enough to drag
var _press_pos := Vector2.ZERO
var _ghost: TextureRect


func _ready() -> void:
	roster = RandomTeams.load_roster(units_dir)
	roster.sort_custom(_roster_order)
	item_pools = RandomTeams.load_keepsakes(keepsakes_dir)
	battle_manager.battle_ended.connect(_on_battle_ended)
	add_child(EscapeMenu.new())
	_build_ui()
	if not _started:
		_started = true
		generate([1, 2])   # also rebuilds the board
	else:
		rebuild_board()
	_update_header()


static func _roster_order(a: UnitData, b: UnitData) -> bool:
	var fa := MatchRules.faction_of(a)
	var fb := MatchRules.faction_of(b)
	if fa != fb:
		return fa < fb
	if a.tier != b.tier:
		return a.tier < b.tier
	return a.get_title() < b.get_title()


## Every faction in the roster, sorted.
func factions() -> Array[String]:
	var names: Array[String] = []
	for data in roster:
		var name := MatchRules.faction_of(data)
		if not names.has(name):
			names.append(name)
	names.sort()
	return names


# ---------- UI ----------

func _build_ui() -> void:
	strip = RosterStrip.new()
	strip.setup(roster, factions())
	strip.drag_started.connect(_on_roster_drag)
	ui.add_child(strip)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.anchor_left = 1.0   # bottom right, above the strip, clear of the board
	buttons.anchor_right = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_bottom = 1.0
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.offset_right = -8
	buttons.offset_bottom = -RosterStrip.HEIGHT - 6
	ui.add_child(buttons)
	var setup_button := _button(buttons, "Setup", func(): setup.visible = not setup.visible)
	setup_button.custom_minimum_size.x = 80
	fight_button = _button(buttons, "FIGHT", _on_fight_pressed)
	fight_button.custom_minimum_size.x = 80
	reset_button = _button(buttons, "Reset fight", reset_fight)
	reset_button.disabled = true

	# The lineup list sits above the roster strip instead of the screen's bottom edge.
	lineup_panel.offset_top -= RosterStrip.HEIGHT + 4
	lineup_panel.offset_bottom -= RosterStrip.HEIGHT + 4

	setup = RandomBattleSetup.new(self)
	setup.visible = setup_open
	setup.visibility_changed.connect(func(): setup_open = setup.visible)
	ui.add_child(setup)

	_ghost = TextureRect.new()
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.size = Vector2(48, 48)
	_ghost.modulate = Color(1, 1, 1, 0.75)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.visible = false
	ui.add_child(_ghost)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## "seed 123  ·  team 1: 48 Aura, 45 Reserve  ·  team 2: ..." on the lineup panel.
func _update_header() -> void:
	var parts := PackedStringArray(["seed %d" % last_seed])
	for team in [1, 2]:
		parts.append("T%d %d Aura %d Reserve" % [team, team_aura(team), team_reserve(team)])
	lineup_panel.set_header("    ".join(parts))


func message(text: String, color := Color(1.0, 0.55, 0.5)) -> void:
	if setup != null:
		setup.set_message(text, color)
	if text != "":
		lineup_panel.set_message(text, color)


# ---------- The model ----------

func is_prep() -> bool:
	return battle_manager.phase == BattleManager.Phase.PREP


## After any change to the model: rebuild the board, or after a fight, reload the scene,
## which rebuilds it with a fresh battle.
func changed() -> void:
	if is_prep():
		rebuild_board()
		_update_header()
	else:
		reset_fight()


func reset_fight() -> void:
	get_tree().reload_current_scene()


func rebuild_board() -> void:
	for child in units_parent.get_children():
		units_parent.remove_child(child)
		child.queue_free()
	grid.clear_occupants()
	for team in [1, 2]:
		for i in teams[team].size():
			_spawn(team, i)
	if setup != null:
		setup.refresh()


func _spawn(team: int, index: int) -> BattleUnit:
	var spec: Dictionary = teams[team][index]
	var unit := UNIT_SCENE.instantiate() as BattleUnit
	var given: Array[Ascension] = []
	given.assign(army_ascensions[team] + spec["ascensions"])
	unit.ascensions.assign(given)
	unit.data = spec["data"]
	unit.team = team
	unit.upgrade_path.assign(spec["path"])
	unit.auto_place = false
	unit.set_meta("army_index", index)   # lets the unit info panel follow it through rebuilds
	units_parent.add_child(unit)
	if not spec["items"].is_empty():   # after add_child: the setup recomputes stats from the data
		unit.keepsakes.assign(spec["items"])
		unit.refresh_setup()
	unit.place_at(spec["cell"])
	return unit


## The board's copy of a team's unit, or null.
func unit_node(team: int, index: int) -> BattleUnit:
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.team == team and not unit.is_summon and unit.get_meta("army_index", -1) == index:
			return unit
	return null


static func new_spec(data: UnitData, cell: Vector2i) -> Dictionary:
	return {"data": data, "path": [], "items": [], "ascensions": [], "cell": cell, "locked": false}


static func spec_aura(spec: Dictionary) -> int:
	return Economy.unit_aura_value(spec["data"].tier, spec["path"].size())


func team_aura(team: int) -> int:
	var total := 0
	for spec in teams[team]:
		total += spec_aura(spec)
	return total


func team_reserve(team: int) -> int:
	var total := 0
	for spec in teams[team]:
		for item in spec["items"]:
			total += item.get_reserve_value()
	return total


func team_of_cell(cell: Vector2i) -> int:
	return 1 if RandomTeams.half_cells(grid, 1).has(cell) else 2


func _spec_at(cell: Vector2i) -> Array:   # [team, index] or []
	for team in [1, 2]:
		for i in teams[team].size():
			if teams[team][i]["cell"] == cell:
				return [team, i]
	return []


# ---------- Hand edits (the Setup window and dragging call these) ----------
# Each returns "" when done, else why not. Unless settings.ignore_rules, the game's rules apply.

func rules() -> bool:
	return not settings["ignore_rules"]


func add_unit(team: int, data: UnitData, cell: Vector2i) -> String:
	if rules():
		if teams[team].size() >= settings["max_team"]:
			return "Team %d is full (%d units)." % [team, settings["max_team"]]
		if not settings["duplicates"] and teams[team].any(func(s): return s["data"] == data):
			return "Team %d already has %s." % [team, data.get_title()]
	teams[team].append(new_spec(data, cell))
	changed()
	return ""


func remove_unit(team: int, index: int) -> void:
	teams[team].remove_at(index)
	changed()


func set_path(team: int, index: int, path: Array) -> void:
	teams[team][index]["path"] = path.duplicate()
	changed()


func set_locked(team: int, index: int, on: bool) -> void:
	teams[team][index]["locked"] = on   # nothing on the board changes
	setup.refresh()


func add_item(team: int, index: int, item: Keepsake) -> String:
	var spec: Dictionary = teams[team][index]
	if rules():
		var unit := unit_node(team, index)
		var slots := unit.max_keepsakes() if unit != null else BattleUnit.MAX_KEEPSAKES
		if spec["items"].size() >= slots:
			return "%s has no free Keepsake slot." % spec["data"].get_title()
		if not Keepsake.allowed_with(item, spec["items"]):
			return "%s already has %s." % [spec["data"].get_title(), item.get_display_name()]
	spec["items"].append(item)
	changed()
	return ""


func remove_item(team: int, index: int, slot: int) -> void:
	teams[team][index]["items"].remove_at(slot)
	changed()


## A chosen-unit Ascension goes on the unit at `index`; an army-wide one (index -1) on the team.
func add_ascension(team: int, index: int, ascension: Ascension) -> String:
	var why := ascension_refusal(team, index, ascension)
	if why != "":
		return why
	if index < 0:
		army_ascensions[team].append(ascension)
	else:
		teams[team][index]["ascensions"].append(ascension)
	changed()
	return ""


## Why `ascension` can't go there under the game's rules, or "".
func ascension_refusal(team: int, index: int, ascension: Ascension) -> String:
	if not rules():
		return ""
	if index < 0:
		if ascension.is_chosen():
			return "%s goes on one unit." % ascension.get_display_name()
		if army_ascensions[team].has(ascension):
			return "Team %d already has %s." % [team, ascension.get_display_name()]
		return ""
	var spec: Dictionary = teams[team][index]
	if not ascension.is_chosen():
		return "%s is for the whole army." % ascension.get_display_name()
	if spec["ascensions"].has(ascension):
		return "%s already has it." % spec["data"].get_title()
	var entry := ArmyUnit.new(spec["data"])
	entry.path.assign(spec["path"])
	entry.ascensions.assign(spec["ascensions"])
	if not ascension.can_pick(entry):
		return "%s can't take %s." % [spec["data"].get_title(), ascension.get_display_name()]
	return ""


func remove_ascension(team: int, index: int, slot: int) -> void:
	if index < 0:
		army_ascensions[team].remove_at(slot)
	else:
		teams[team][index]["ascensions"].remove_at(slot)
	changed()


func clear_team(team: int) -> void:
	teams[team] = teams[team].filter(func(s): return s["locked"])
	army_ascensions[team] = []
	changed()


# ---------- Random teams ----------

## Rolls new random teams for `which` (1, 2 or both), around their locked units. One seed
## for the whole roll (settings.seed, or a new one).
func generate(which: Array) -> void:
	last_seed = settings["seed"] if settings["seed"] != 0 else randi()
	seed(last_seed)
	var failed: Array = []
	for team in which:
		if not _generate_team(team):
			failed.append(team)
	_place(which.filter(func(t): return not failed.has(t)))
	if failed.is_empty():
		message("")
	else:
		message("Couldn't build team %s from those settings. Try another range or faction." %
				" or ".join(PackedStringArray(failed.map(func(t): return str(t)))))
	changed()


func _generate_team(team: int) -> bool:
	var locked: Array = teams[team].filter(func(s): return s["locked"])
	var forced: Array = locked.map(func(s): return {"data": s["data"], "path": s["path"]})
	var aura_range: Vector2i = settings["aura"][team]
	var pool := _pool_for(team, forced)
	# Some values can't be built exactly (11 Aura, say): roll another from the range.
	var aura := 0
	var picks: Array = []
	for attempt in AURA_REROLLS:
		aura = maxi(randi_range(aura_range.x, aura_range.y), RandomTeams.min_cost(forced))
		picks = RandomTeams.make_team(pool, aura, maxi(settings["max_team"], locked.size()),
				settings["duplicates"], settings["frontline"], forced)
		if not picks.is_empty():
			break
	if picks.is_empty():
		return false

	# Reserve: the roll, less what the locked units' items are worth, on random items.
	var reserve_range: Vector2i = settings["reserve"][team]
	var reserve := RandomTeams.reserve_budget(randi_range(reserve_range.x, reserve_range.y), 1.0)
	for spec in locked:
		for item in spec["items"]:
			reserve -= item.get_reserve_value()
	var new_count := picks.size() - locked.size()
	var loadouts := RandomTeams.buy_keepsakes(item_pools, maxi(reserve, 0), new_count, BattleUnit.MAX_KEEPSAKES)
	var specs: Array = locked.duplicate()
	for j in new_count:
		var pick: Dictionary = picks[locked.size() + j]
		var spec := new_spec(pick["data"], OFF_BOARD)
		spec["path"] = pick["path"].duplicate()
		spec["items"] = loadouts[j]
		specs.append(spec)

	if settings["random_ascensions"]:
		var faction := "Mixed"
		if settings["faction_boards"]:
			faction = settings["faction"][team] if settings["faction"][team] != "" else MatchRules.faction_of(specs[0]["data"])
		var rolled := RandomTeams.roll_ascensions(specs, faction, RandomTeams.encounters_for(aura))
		army_ascensions[team] = rolled["army"]
		var extras: Array = rolled["items"]
		for i in specs.size():
			specs[i]["ascensions"] = rolled["units"][i]
			while not extras.is_empty() and specs[i]["items"].size() < BattleUnit.MAX_KEEPSAKES:
				specs[i]["items"].append(extras.pop_back())
	teams[team] = specs
	return true


func _pool_for(team: int, forced: Array) -> Array[UnitData]:
	if not settings["faction_boards"]:
		return roster
	var faction: String = settings["faction"][team]
	if faction == "":
		return RandomTeams.team_roster(roster, true, forced)
	return roster.filter(func(d): return MatchRules.faction_of(d) == faction)


## Places the units of `which` teams like a player would: locked units and the other team
## stay where they are.
func _place(which: Array) -> void:
	var picks := {}
	var fixed := {}
	for team in [1, 2]:
		picks[team] = teams[team]
		fixed[team] = {}
		for i in teams[team].size():
			var spec: Dictionary = teams[team][i]
			if spec["cell"] != OFF_BOARD and (not which.has(team) or spec["locked"]):
				fixed[team][i] = spec["cell"]
	var placement := RandomTeams.place_teams(grid, picks, fixed)
	for team in [1, 2]:
		for i in teams[team].size():
			teams[team][i]["cell"] = placement[team][i]


# ---------- Dragging ----------

func _on_roster_drag(data: UnitData) -> void:
	if not is_prep():
		message("Reset the fight before changing the board.")
		return
	_drag_data = data
	_show_ghost(data.sprite)


func _show_ghost(texture: Texture2D) -> void:
	_ghost.texture = texture
	_ghost.visible = true
	_ghost.position = get_viewport().get_mouse_position() / _ui_scale() - _ghost.size / 2


func _ui_scale() -> Vector2:
	return ui.get_global_transform_with_canvas().get_scale()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed and is_prep():
		_press_unit = _unit_at(_to_world(click.position))
		_press_pos = click.position


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _press_unit != null and _drag_unit == null and motion.position.distance_to(_press_pos) > DRAG_START:
			if is_instance_valid(_press_unit) and is_prep():
				_drag_unit = _press_unit
				_drag_unit.modulate.a = 0.3
				_show_ghost(_drag_unit.data.sprite)
			_press_unit = null
		if _ghost.visible:
			_ghost.position = motion.position / _ui_scale() - _ghost.size / 2
			var cell := grid.world_to_cell(_to_world(motion.position))
			grid.set_hover(cell if grid.has_cell(cell) else Vector2i(-1, -1))
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or click.pressed:
		return
	_press_unit = null
	if _drag_data == null and _drag_unit == null:
		return
	_drop(click.position)
	_ghost.visible = false
	grid.set_hover(Vector2i(-1, -1))
	if is_instance_valid(_drag_unit):
		_drag_unit.modulate.a = 1.0
	_drag_data = null
	_drag_unit = null


func _drop(screen: Vector2) -> void:
	if setup.visible and setup.get_global_rect().has_point(screen / _ui_scale()):
		return   # let go over the window: nothing happens
	var cell := grid.world_to_cell(_to_world(screen))
	var on_board := grid.has_cell(cell) and not strip.get_global_rect().has_point(screen / _ui_scale())
	if _drag_data != null:
		if not on_board:
			return
		if not _spec_at(cell).is_empty():
			message("That hex is taken.")
			return
		var why := add_unit(team_of_cell(cell), _drag_data, cell)
		message(why)
		return
	var team := _drag_unit.team
	var index: int = _drag_unit.get_meta("army_index", -1)
	if index < 0:
		return
	if not on_board:
		remove_unit(team, index)
		return
	if team_of_cell(cell) != team:
		message("Units stay in their own half.")
		return
	var other := _spec_at(cell)
	if not other.is_empty():   # a teammate there: swap places
		teams[team][other[1]]["cell"] = teams[team][index]["cell"]
	teams[team][index]["cell"] = cell
	changed()


func _to_world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func _unit_at(point: Vector2) -> BattleUnit:
	var best: BattleUnit = null
	var best_dist := PICK_RADIUS
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or unit.is_summon:
			continue
		var dist := point.distance_to(unit.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = unit
	return best


# ---------- Fighting ----------

func _on_fight_pressed() -> void:
	if not is_prep():
		return
	if teams[1].is_empty() or teams[2].is_empty():
		message("Both teams need a unit.")
		return
	fight_button.disabled = true
	reset_button.disabled = false
	setup.visible = false
	battle_manager.start_battle()


func _on_battle_ended(winning_team: int) -> void:
	if winning_team > 0:
		lineup_panel.set_message("Winner: team %d" % winning_team, DamageTracker.TEAM_COLORS.get(winning_team, Color.WHITE))
	else:
		lineup_panel.set_message("Draw")
