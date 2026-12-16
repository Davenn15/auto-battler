@tool
class_name BattleGrid
extends Node2D
## Pointy-top hex grid using axial coordinates (q = Vector2i.x, r = Vector2i.y).
## Owns three things: coordinate conversion, pathfinding, and who stands where.

@export var columns: int = 8:
	set(value):
		columns = maxi(value, 1)
		_rebuild()
@export var rows: int = 8:
	set(value):
		rows = maxi(value, 1)
		_rebuild()
@export var hex_size: float = 32.0:   # center-to-corner distance in pixels
	set(value):
		hex_size = maxf(value, 1.0)
		_rebuild()
@export var show_debug: bool = true:  # draws hex outlines
	set(value):
		show_debug = value
		queue_redraw()
		if is_instance_valid(_backing):
			_backing.queue_redraw()

## Faint colour over each half of the board: blue for the bottom (your) half, red for the top.
@export var tint_halves: bool = true:
	set(value):
		tint_halves = value
		queue_redraw()
const BOTTOM_TINT := Color(0.3, 0.5, 1.0, 0.08)
const TOP_TINT := Color(1.0, 0.3, 0.3, 0.08)

const SQRT3 := 1.7320508075688772
# The six axial neighbor offsets.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

var _astar := AStar2D.new()
var _ids: Dictionary = {}          # Vector2i cell -> int astar id
var _cells_by_id: Dictionary = {}  # int astar id -> Vector2i cell
var _occupants: Dictionary = {}    # Vector2i cell -> BattleUnit
var _hover_cell := Vector2i(-1, -1)   # cell to highlight; (-1, -1) is off-grid, so "none"
var _built := false


func _enter_tree() -> void:
	add_to_group("battle_grid")   # units find the grid through this group


func _ready() -> void:
	_ensure_built()
	queue_redraw()
	_backing = Backing.new()
	_backing.grid = self
	_backing.z_index = BACKING_Z
	if Engine.is_editor_hint():
		add_child(_backing)   # in the editor the grid simply draws itself, as before
		return
	# In the game the board is drawn on its own layer below everything else, so nothing
	# (health bars, effects, anything on a lower layer) can ever end up behind it. The
	# layer follows the camera, so the board still sits exactly where the grid is.
	_board_layer = CanvasLayer.new()
	_board_layer.name = "BoardLayer"
	_board_layer.layer = BOARD_LAYER
	_board_layer.follow_viewport_enabled = true
	add_child(_board_layer)
	_board_layer.add_child(_backing)
	_drawer = BoardDrawer.new()
	_drawer.grid = self
	_board_layer.add_child(_drawer)
	draw.connect(_redraw_board_layer)   # whenever the grid redraws, the board layer does too
	_sync_board_layer()
	set_process(true)


## The board's own layer: the lowest of all. Every other layer must stay above it.
const BOARD_LAYER := -100
var _board_layer: CanvasLayer
var _drawer: Node2D


func _process(_delta: float) -> void:
	if is_instance_valid(_drawer):
		_sync_board_layer()


## Keeps the board layer's drawing lined up with the grid (it may move or turn).
func _sync_board_layer() -> void:
	_drawer.global_transform = global_transform
	_backing.global_transform = global_transform


## Adds `node` to the board's own layer, above the board but under the units and every
## effect (the countdown before a fight draws there). Positions are the grid's world ones.
func add_board_overlay(node: Node) -> void:
	if is_instance_valid(_board_layer):
		_board_layer.add_child(node)
	else:
		add_child(node)


## The middle of the board, in world coordinates.
func board_center() -> Vector2:
	var corners := board_corners()
	return (corners[0] + corners[1]) / 2.0 if corners.size() == 2 else global_position


## Two opposite corners of the box around every cell's centre, in world coordinates.
func board_corners() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if _ids.is_empty():
		return result
	var box := Rect2(cell_to_world(_ids.keys()[0]), Vector2.ZERO)
	for cell in _ids:
		box = box.expand(cell_to_world(cell))
	result.assign([box.position, box.end])
	return result


func _redraw_board_layer() -> void:
	if is_instance_valid(_drawer):
		_drawer.queue_redraw()
	if is_instance_valid(_backing):
		_backing.queue_redraw()


## Draws the board (tints, outlines, hover) for the grid, on the board layer.
class BoardDrawer extends Node2D:
	var grid: BattleGrid

	func _draw() -> void:
		if is_instance_valid(grid):
			grid._draw_board(self)


# Throws away the built grid so it regenerates with the new settings.
# This also clears occupancy, so it's meant for editing, not for use mid-battle.
func _rebuild() -> void:
	_astar.clear()
	_ids.clear()
	_cells_by_id.clear()
	_occupants.clear()
	_built = false
	if is_inside_tree():   # setters also fire while the scene is loading, before we're ready
		_ensure_built()
		queue_redraw()
		if is_instance_valid(_backing):
			_backing.queue_redraw()


# Units call into the grid during their own _ready(), which may run before ours,
# so every public method makes sure the grid exists first.
func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var id := 0
	for r in rows:
		# Shifting q's start by floor(r/2) turns the skewed axial layout
		# into a rectangle on screen.
		var q_start := -floori(r / 2.0)
		for i in columns:
			var cell := Vector2i(q_start + i, r)
			_ids[cell] = id
			_cells_by_id[id] = cell
			_astar.add_point(id, cell_to_local(cell))
			id += 1

	for cell in _ids:
		for dir in DIRECTIONS:
			var neighbor: Vector2i = cell + dir
			# Only connect once per pair (connect_points is bidirectional).
			if _ids.has(neighbor) and _ids[neighbor] > _ids[cell]:
				_astar.connect_points(_ids[cell], _ids[neighbor])


# ---------- Coordinate conversion ----------

func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2(
		hex_size * (SQRT3 * cell.x + SQRT3 / 2.0 * cell.y),
		hex_size * 1.5 * cell.y)


func local_to_cell(p: Vector2) -> Vector2i:
	var q := (SQRT3 / 3.0 * p.x - p.y / 3.0) / hex_size
	var r := (2.0 / 3.0 * p.y) / hex_size
	return _axial_round(q, r)

func cell_spacing() -> float:
	return hex_size * SQRT3

func cell_to_world(cell: Vector2i) -> Vector2:
	return to_global(cell_to_local(cell))


func world_to_cell(p: Vector2) -> Vector2i:
	return local_to_cell(to_local(p))


# Fractional axial coords -> nearest whole hex, via cube coordinates (q + r + s = 0).
func _axial_round(q: float, r: float) -> Vector2i:
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	# Fix whichever coordinate was rounded the most so the sum stays zero.
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


# ---------- Queries ----------

## Every cell on the board.
func all_cells() -> Array:
	_ensure_built()
	return _ids.keys()


func has_cell(cell: Vector2i) -> bool:
	_ensure_built()
	return _ids.has(cell)


func get_distance(a: Vector2i, b: Vector2i) -> int:
	var dq := a.x - b.x
	var dr := a.y - b.y
	@warning_ignore("integer_division")
	return (absi(dq) + absi(dq + dr) + absi(dr)) / 2


func is_occupied(cell: Vector2i) -> bool:
	return _occupants.has(cell)


## The unit standing in `cell`, or null. The explicit return type is what lets
## callers write `var unit := grid.unit_at(cell)` without a type-inference error.
func unit_at(cell: Vector2i) -> BattleUnit:
	if not _occupants.has(cell):
		return null
	var occupant: Variant = _occupants[cell]
	# (A freed object compares equal to null, so check validity, not null.)
	if not is_instance_valid(occupant):
		_release(cell)   # a freed unit that never let its cell go: the cell is free
		return null
	return occupant as BattleUnit


## True if `cell` exists and nobody is standing in it.
func can_place(cell: Vector2i) -> bool:
	return has_cell(cell) and not is_occupied(cell)


## Highlights one cell (used while dragging). Pass an off-grid cell to clear it.
func set_hover(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	_hover_cell = cell
	queue_redraw()


# ---------- Occupancy ----------

func occupy(cell: Vector2i, unit: Node) -> void:
	_ensure_built()
	_occupants[cell] = unit
	_astar.set_point_disabled(_ids[cell], true)   # pathfinding now routes around it


func vacate(cell: Vector2i, unit: Node) -> void:
	# Only release the cell if this unit is the one holding it.
	if _occupants.get(cell) == unit:
		_release(cell)


## Lets go of every cell `unit` holds (when it leaves the board for good).
func vacate_all(unit: Node) -> void:
	for cell in _occupants.keys():
		if _occupants[cell] == unit:
			_release(cell)


func _release(cell: Vector2i) -> void:
	_occupants.erase(cell)
	_astar.set_point_disabled(_ids[cell], false)


## Frees every cell, for when the whole board is cleared and set up again.
func clear_occupants() -> void:
	for cell in _occupants.keys():
		_astar.set_point_disabled(_ids[cell], false)
	_occupants.clear()


# ---------- Pathfinding ----------

## Returns the next cell to step into on the way from `from` to `to`,
## or `from` itself if there is no path (e.g. fully blocked).
func get_next_step(from: Vector2i, to: Vector2i) -> Vector2i:
	_ensure_built()
	if not _ids.has(from) or not _ids.has(to):
		return from

	var from_id: int = _ids[from]
	var to_id: int = _ids[to]

	# The mover and its target both occupy their cells (so both are disabled).
	# A* can't start or end on a disabled point, so enable them for this query only.
	var from_was_disabled := _astar.is_point_disabled(from_id)
	var to_was_disabled := _astar.is_point_disabled(to_id)
	_astar.set_point_disabled(from_id, false)
	_astar.set_point_disabled(to_id, false)
	var path := _astar.get_id_path(from_id, to_id)
	_astar.set_point_disabled(from_id, from_was_disabled)
	_astar.set_point_disabled(to_id, to_was_disabled)

	if path.size() < 2:
		return from
	return _cells_by_id[path[1]]   # path[0] is `from`


## A cell's six corners in world space (for effects that highlight exact cells).
func hex_corners_world(cell: Vector2i) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in _hex_points(cell, 6):
		points.append(to_global(point))
	return points


# ---------- Debug drawing ----------

func _hex_points(cell: Vector2i, count: int) -> PackedVector2Array:
	var center := cell_to_local(cell)
	var points := PackedVector2Array()
	for i in count:
		var angle := deg_to_rad(60.0 * i - 30.0)
		points.append(center + Vector2(cos(angle), sin(angle)) * hex_size)
	return points


## The dark rounded backing behind the board, filling the gaps the hexes leave at its
## edges: its colour, how far it reaches past the outer hexes, and its corner radius.
const BACKING_COLOR := Color(0.17, 0.17, 0.19)
const BACKING_MARGIN := 6.0
const BACKING_CORNER := 12


## The backing's own layer, well below the board, so effects drawn on the ground (under
## the units, at z -1) stay above it, as they were before it existed.
const BACKING_Z := -10
var _backing: Node2D

## Placeholder faction borders (until hand-drawn ones exist): a coloured edge around each
## team's half of the board, in its faction's colour. Factions without one get no edge.
const FACTION_BORDER_COLORS := {
	"Sword Court": Color(1.0, 0.78, 0.25),   # gold
	"Obelisk": Color(0.25, 0.9, 1.0),        # cyan
	"Admonistration": Color("b0406f"),       # wine (burgundy purple)
}
const FACTION_BORDER_WIDTH := 3.0
## Team (1 = bottom rows, 2 = top) -> faction name, e.g. {1: "Sword Court", 2: "Obelisk"}.
var team_factions: Dictionary = {}:
	set(value):
		team_factions = value
		if is_instance_valid(_backing):
			_backing.queue_redraw()


class Backing extends Node2D:
	var grid: BattleGrid

	func _draw() -> void:
		if not is_instance_valid(grid) or not grid.show_debug or grid._ids.is_empty():
			return
		var box := Rect2(grid.cell_to_local(grid._ids.keys()[0]), Vector2.ZERO)
		for cell in grid._ids:
			for point in grid._hex_points(cell, 6):
				box = box.expand(point)
		var backing := StyleBoxFlat.new()
		backing.bg_color = BattleGrid.BACKING_COLOR if Dimension.current == Dimension.NONE else Dimension.background_color()   # placeholder Dimension look
		backing.set_corner_radius_all(BattleGrid.BACKING_CORNER)
		backing.anti_aliasing = true
		var outer := box.grow(BattleGrid.BACKING_MARGIN)
		draw_style_box(backing, outer)
		for team in grid.team_factions:
			var color: Variant = BattleGrid.FACTION_BORDER_COLORS.get(grid.team_factions[team])
			if color != null:
				_half_border(outer, team == 1, color)

	## The edge around one half of the backing: down its sides from the middle and along
	## its far edge, round at the corners like the backing. Open at the middle line.
	func _half_border(outer: Rect2, bottom: bool, color: Color) -> void:
		var inset := BattleGrid.FACTION_BORDER_WIDTH / 2.0
		var rect := outer.grow(-inset)
		var radius := maxf(BattleGrid.BACKING_CORNER - inset, 0.0)
		var mid := rect.get_center().y
		var edge := rect.end.y if bottom else rect.position.y
		var inward := -1.0 if bottom else 1.0   # from the far edge back toward the middle
		var left := rect.position.x
		var right := rect.end.x
		var points := PackedVector2Array([Vector2(left, mid)])
		# Left corner, then right corner, as quarter circles.
		var steps := 8
		for i in steps + 1:
			var a := PI / 2.0 * i / steps
			points.append(Vector2(left + radius - radius * cos(a), edge + inward * (radius - radius * sin(a))))
		for i in steps + 1:
			var a := PI / 2.0 * i / steps
			points.append(Vector2(right - radius + radius * sin(a), edge + inward * (radius - radius * cos(a))))
		points.append(Vector2(right, mid))
		draw_polyline(points, color, BattleGrid.FACTION_BORDER_WIDTH, true)


func _draw() -> void:
	if is_instance_valid(_drawer):
		return   # in the game the board layer draws it (see _ready)
	_draw_board(self)


## The board itself, drawn onto `canvas` (the grid in the editor, the board layer's
## drawer in the game), in the grid's own coordinates.
func _draw_board(canvas: CanvasItem) -> void:
	if show_debug and tint_halves:
		# Team 1's half (the bottom rows) blue, team 2's red; swapped while the battle is
		# watched turned around, so your own half is always the blue one.
		var swap := not Engine.is_editor_hint() and BattleUnit.swap_team_colors
		for cell in _ids:
			var bottom: bool = cell.y >= floori(rows / 2.0)
			canvas.draw_colored_polygon(_hex_points(cell, 6), BOTTOM_TINT if bottom != swap else TOP_TINT)
	if show_debug:
		var line := Color(1, 1, 1, 0.25)
		if Dimension.current != Dimension.NONE and not Engine.is_editor_hint():
			line = Dimension.line_color()
			line.a = 0.45   # placeholder Dimension look
		for cell in _ids:
			canvas.draw_polyline(_hex_points(cell, 7), line, 1.0, true)   # 7 points closes it; smoothed, so every border looks the same width at any window scale
	if _ids.has(_hover_cell):
		canvas.draw_colored_polygon(_hex_points(_hover_cell, 6), Color(0.3, 0.6, 1.0, 0.35))

## Free cells within `range_cells` of `center`: spots a unit could attack from.
func free_cells_in_range(center: Vector2i, range_cells: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dq in range(-range_cells, range_cells + 1):
		for dr in range(-range_cells, range_cells + 1):
			var c := center + Vector2i(dq, dr)
			if get_distance(center, c) <= range_cells and can_place(c):
				result.append(c)
	return result
