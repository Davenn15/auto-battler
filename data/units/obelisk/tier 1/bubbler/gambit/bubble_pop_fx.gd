class_name BubblePopFx
extends Node2D
## A Bubbler bubble popping: the bubble round the ally holding it swells and bursts into
## orange droplets that fly out to the edge of the area it hits (every hex within Radius
## Cells), a faint ring marks that edge, and a small "Pop!" rises and fades.

const TIME := 0.55
const DROPLETS := 10
const BURST_TIME := 0.15    # the bubble's own swell-and-burst
const TEXT_TIME := 0.4
const BUBBLE_RADIUS := 13.0
const BUBBLE_LIFT := -8.0   # the bubble sits a little above the hex centre (as its shield does)
const TEXT_COLOR := Color(1.0, 0.86, 0.67)
const TEXT_RISE_FROM := -52.0   # pixels above the hex centre: just over the unit's health bar

var grid: BattleGrid
var center: Vector2i
var radius_cells := 1
var _age := 0.0
var _font: Font


## Plays the pop at `unit`'s hex.
static func play(unit: BattleUnit, radius: int) -> void:
	if not KeepsakeVfx.enabled() or unit.grid == null:
		return
	var fx := BubblePopFx.new()
	fx.grid = unit.grid
	fx.center = unit.cell
	fx.radius_cells = radius
	fx.z_index = 14
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = unit.grid.cell_to_world(unit.cell)


func _ready() -> void:
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	_age += delta
	if _age >= TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var color: Color = BubbleZone.BUBBLE_COLOR
	var t := _age / TIME
	var fade := 1.0 - t
	var edge := grid.cell_spacing() * (radius_cells + 0.5)   # the far edge of the outer hexes
	# The bubble itself, swelling as it bursts.
	if _age < BURST_TIME:
		var b := _age / BURST_TIME
		draw_arc(Vector2(0, BUBBLE_LIFT), BUBBLE_RADIUS * (1.0 + b * 0.45), 0.0, TAU, 32, Color(color, 1.0 - b), 2.0, true)
	# Droplets flying out to the edge, easing out and shrinking.
	var reach := edge * (1.0 - pow(1.0 - t, 2.0))
	for i in DROPLETS:
		var dir := Vector2.from_angle(TAU * i / DROPLETS + 0.3)
		draw_circle(dir * reach, 3.5 * (1.0 - t * 0.5), Color(color, 0.9 * fade))
	# A faint ring following them out, so the area reads.
	draw_arc(Vector2.ZERO, edge * t, 0.0, TAU, 64, Color(color, 0.35 * fade), 1.5, true)
	# "Pop!"
	if _age < TEXT_TIME and _font != null:
		var size := 13
		var text := "Pop!"
		var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(-width / 2.0, TEXT_RISE_FROM - _age * 20.0)   # starts above the health bar
		var alpha := 1.0 - _age / TEXT_TIME
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, 0.7 * alpha))
		draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(TEXT_COLOR, alpha))
