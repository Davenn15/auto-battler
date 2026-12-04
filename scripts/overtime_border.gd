class_name OvertimeBorder
extends Node2D
## A ring of flames around the edge of the board while overtime lasts. BattleManager adds
## one to the grid when overtime starts; it fades in, and fades out and frees itself once
## the battle ends (or overtime is otherwise over).
## Purely visual, so its flicker runs on real time.
##
## Every flame goes into one triangle list drawn in a single call (drawing each tongue as
## its own polygon cost hundreds of draw calls a frame), and everything that doesn't move
## is worked out once, in _ready.

## Axial step to the neighbour across each hex edge: edge i runs from corner i to corner
## i + 1 and faces 60 * i degrees (corners sit at 60 * i - 30, pointy-top hexes).
const NEIGHBOURS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1),
		Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
## Flame tongues per hex edge.
const TONGUES_PER_EDGE := 4
const FADE_TIME := 0.6
const DEEP := Color(0.85, 0.12, 0.02)
const MID := Color(1.0, 0.45, 0.05)
const CORE := Color(1.0, 0.85, 0.3)
## The three layers of each tongue, back to front: [width, height, sway, colour, alpha].
const LAYERS := [[1.0, 1.0, 1.0, DEEP, 0.75], [0.6, 0.7, 0.7, MID, 0.85], [0.3, 0.4, 0.4, CORE, 0.9]]
## A tongue's outline, as [across (times its half width), out (times its height),
## sway share]: it bulges out above the base, then narrows to the tip, so it reads as a
## flame, not a spike. Drawn as a fan round FAN_CENTRE, a point inside it.
const OUTLINE := [[-0.8, 0.0, 0.0], [-1.05, 0.22, 0.15], [-0.8, 0.5, 0.45], [-0.3, 0.8, 0.8],
		[0.0, 1.0, 1.0], [0.3, 0.8, 0.8], [0.8, 0.5, 0.45], [1.05, 0.22, 0.15], [0.8, 0.0, 0.0]]
const FAN_CENTRE := [0.0, 0.4, 0.4]

var manager: BattleManager
var _grid: BattleGrid
var _edges: Array = []   # [from, to, outward normal], in the grid's local space
var _lines := PackedVector2Array()   # every edge's two ends, for the glowing lines
var _tongues: Array = []   # [base, outward normal, along the edge, half width, phase]
var _time := 0.0
var _alpha := 0.0
var _leaving := false
# The flames' triangle list. The triangles never change; the points move every frame and
# the colours only while fading.
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _colors_alpha := -1.0


## Adds a border to `grid` for `p_manager`'s overtime.
static func spawn(grid: BattleGrid, p_manager: BattleManager) -> OvertimeBorder:
	var border := OvertimeBorder.new()
	border.manager = p_manager
	border._grid = grid
	border.z_index = 0   # drawn right after the board, so units stay on top
	grid.add_child(border)
	return border


func _ready() -> void:
	_build_edges()
	_build_tongues()


## Every hex edge with no board cell on its far side: the outline of the board.
func _build_edges() -> void:
	_edges.clear()
	_lines.clear()
	for cell in _grid.all_cells():
		var centre := _grid.cell_to_local(cell)
		for i in 6:
			if _grid.has_cell(cell + NEIGHBOURS[i]):
				continue
			var a := centre + _corner(i)
			var b := centre + _corner(i + 1)
			_edges.append([a, b, Vector2.from_angle(deg_to_rad(60.0 * i))])
			_lines.append(a)
			_lines.append(b)


func _corner(i: int) -> Vector2:
	return Vector2.from_angle(deg_to_rad(60.0 * i - 30.0)) * _grid.hex_size


## Each tongue's fixed placement, and the triangle list's fans (they never change).
func _build_tongues() -> void:
	_tongues.clear()
	for e in _edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		for k in TONGUES_PER_EDGE:
			var base := a.lerp(b, (k + 0.5) / TONGUES_PER_EDGE)
			_tongues.append([base, e[2], (b - a).normalized(),
					(b - a).length() / TONGUES_PER_EDGE * 0.75, base.x * 0.071 + base.y * 0.113])
	var per_fan := OUTLINE.size() + 1
	var fans := _tongues.size() * LAYERS.size()
	_points.resize(fans * per_fan)
	_colors.resize(fans * per_fan)
	_indices.resize(fans * OUTLINE.size() * 3)
	var at := 0
	for f in fans:
		var centre := f * per_fan
		for i in OUTLINE.size():
			_indices[at] = centre
			_indices[at + 1] = centre + 1 + i
			_indices[at + 2] = centre + 1 + (i + 1) % OUTLINE.size()   # the last closes the fan
			at += 3


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(manager) or not manager.in_overtime \
			or manager.phase != BattleManager.Phase.COMBAT:
		_leaving = true
	_alpha = move_toward(_alpha, 0.0 if _leaving else 1.0, delta / FADE_TIME)
	if _leaving and _alpha <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var h := _grid.hex_size
	# A hot glowing line along each edge itself.
	draw_multiline(_lines, Color(DEEP, 0.55 * _alpha), h * 0.28, true)
	draw_multiline(_lines, Color(MID, 0.8 * _alpha), h * 0.1, true)
	if _tongues.is_empty():
		return
	if _alpha != _colors_alpha:
		_update_colors()
	# Flame tongues licking outward, each flickering on its own phase.
	var at := 0
	for tongue in _tongues:
		var base: Vector2 = tongue[0]
		var n: Vector2 = tongue[1]
		var side: Vector2 = tongue[2]
		var half: float = tongue[3]
		var phase: float = tongue[4]
		var flick := 0.55 + 0.25 * sin(_time * 9.0 + phase * 7.0) + 0.2 * sin(_time * 15.3 + phase * 3.0)
		var height := h * (0.35 + 0.35 * flick)
		var sway := side * sin(_time * 6.0 + phase * 5.0) * h * 0.08
		for layer in LAYERS:
			var across: Vector2 = side * half * layer[0]
			var out: Vector2 = n * height * layer[1]
			var layer_sway: Vector2 = sway * layer[2]
			_points[at] = base + out * FAN_CENTRE[1] + layer_sway * FAN_CENTRE[2]
			at += 1
			for p in OUTLINE:
				_points[at] = base + across * p[0] + out * p[1] + layer_sway * p[2]
				at += 1
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, _colors)


## Every flame point's colour: its layer's, at the border's current fade.
func _update_colors() -> void:
	_colors_alpha = _alpha
	var per_fan := OUTLINE.size() + 1
	var at := 0
	for t in _tongues.size():
		for layer in LAYERS:
			var fill := Color(layer[3], layer[4] * _alpha)
			for i in per_fan:
				_colors[at] = fill
				at += 1
