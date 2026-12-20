class_name DimensionBackdrop
extends CanvasLayer
## Very simple placeholder background animations behind the board, one per Dimension
## (picked from mockups 2026-12-20), until the real backgrounds are drawn:
## Kadd dust streaks, Zip-Nen river bands, Telpario a passing comet, Murderworld rising
## bubbles, Calil Hoarn falling snow, Forn the central sphere with sweeping spotlights.
## Drawn in the Dimension's line colour, faintly, over its background colour.

var _canvas: Control
var _time := 0.0


func _init() -> void:
	layer = BattleGrid.BOARD_LAYER - 10   # under the board (its own layer) and everything else


func _ready() -> void:
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_backdrop)
	add_child(_canvas)


func _process(delta: float) -> void:
	_time += delta
	_canvas.queue_redraw()


## A steady pseudo-random number in [0, 1) for particle `i`, so each keeps its lane.
static func _r(i: int, salt: int) -> float:
	return float(hash([i, salt]) % 10000) / 10000.0


func _draw_backdrop() -> void:
	var kind := Dimension.current
	if kind == Dimension.NONE:
		return
	var size := _canvas.size
	var line := Dimension.line_color(kind)
	match kind:
		Dimension.Kind.KADD:
			_dust(size, line)
		Dimension.Kind.ZIP_NEN:
			_river(size, line)
		Dimension.Kind.TELPARIO:
			_comet(size, line)
		Dimension.Kind.MURDERWORLD:
			_bubbles(size, line)
		Dimension.Kind.CALIL_HOARN:
			_snow(size, line)
		Dimension.Kind.FORN:
			_sphere(size, line)


func _dust(size: Vector2, color: Color) -> void:
	for i in 26:
		var speed := 120.0 + 160.0 * _r(i, 1)
		var length := 60.0 + 120.0 * _r(i, 2)
		var span := size.x + length * 2.0
		var x := fmod(_time * speed + _r(i, 3) * span, span) - length
		var y := size.y * _r(i, 4)
		draw_line_on(Vector2(x, y), Vector2(x + length, y), Color(color, 0.10 + 0.12 * _r(i, 5)), 2.0)


func _river(size: Vector2, color: Color) -> void:
	for band in 5:
		var y0 := size.y * (0.15 + 0.17 * band)
		var amp := 14.0 + 10.0 * _r(band, 6)
		var wave := 220.0 + 80.0 * _r(band, 7)
		var speed := 40.0 + 30.0 * _r(band, 8)
		var points := PackedVector2Array()
		var x := -20.0
		while x <= size.x + 20.0:
			points.append(Vector2(x, y0 + amp * sin((x - _time * speed) / wave * TAU)))
			x += 12.0
		_canvas.draw_polyline(points, Color(color, 0.13), 3.0, true)


func _comet(size: Vector2, color: Color) -> void:
	for i in 60:   # still stars
		_canvas.draw_circle(Vector2(size.x * _r(i, 9), size.y * _r(i, 10)), 1.2, Color(color, 0.25 + 0.2 * _r(i, 11)))
	var every := 9.0   # a pass every this many seconds, crossing in the first 4
	var t := fmod(_time, every) / 4.0
	if t > 1.0:
		return
	var lane := floorf(_time / every)
	var from := Vector2(-80.0, size.y * (0.15 + 0.4 * _r(int(lane), 12)))
	var to := Vector2(size.x + 80.0, from.y + size.y * 0.35)
	var head := from.lerp(to, t)
	var back := (from - to).normalized()
	for k in 12:
		_canvas.draw_circle(head + back * k * 9.0, 5.0 - k * 0.35, Color(color, 0.5 * (1.0 - k / 12.0)))
	_canvas.draw_circle(head, 5.0, Color(1.0, 0.96, 0.85, 0.9))


func _bubbles(size: Vector2, color: Color) -> void:
	for i in 30:
		var speed := 25.0 + 35.0 * _r(i, 13)
		var span := size.y + 40.0
		var y := size.y + 20.0 - fmod(_time * speed + _r(i, 14) * span, span)
		var x := size.x * _r(i, 15) + 6.0 * sin(_time * 1.5 + i)
		_canvas.draw_circle(Vector2(x, y), 3.0 + 5.0 * _r(i, 16), Color(color, 0.18))


func _snow(size: Vector2, color: Color) -> void:
	for i in 90:
		var speed := 30.0 + 40.0 * _r(i, 17)
		var span := size.y + 20.0
		var y := fmod(_time * speed + _r(i, 18) * span, span) - 10.0
		var x := size.x * _r(i, 19) + 10.0 * sin(_time * 0.8 + i)
		_canvas.draw_circle(Vector2(x, y), 1.2 + 1.6 * _r(i, 20), Color(color, 0.35))


func _sphere(size: Vector2, color: Color) -> void:
	var center := size / 2.0
	var radius := minf(size.x, size.y) * 0.62   # mostly behind the board: it peeks out round it
	var reach := size.length()
	for i in 3:   # spotlight beams sweeping round it, each its own speed and way
		var turn := (1.0 if i % 2 == 0 else -1.0) * (0.25 + 0.12 * i)
		var angle := _time * turn + TAU * i / 3.0
		var width := 0.09
		var beam := PackedVector2Array([center,
				center + Vector2.from_angle(angle - width) * reach,
				center + Vector2.from_angle(angle + width) * reach])
		_canvas.draw_colored_polygon(beam, Color(1, 1, 1, 0.05))
	_canvas.draw_circle(center, radius, Color(color.darkened(0.55), 0.55))
	_canvas.draw_arc(center, radius, 0.0, TAU, 96, Color(color, 0.35), 2.0, true)


func draw_line_on(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	_canvas.draw_line(a, b, color, width, true)
