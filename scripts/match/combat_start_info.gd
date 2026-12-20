class_name CombatStartInfo
extends RefCounted
## What both players are shown as a Player Combat starts, for the whole countdown
## (GameSettings.combat_countdown(), a setting players tune):
##   - each player's army worth and new Ascension picks (MatchHud.show_combat_intro), and
##   - on the enemy's units: an aura on each unit upgraded since you last saw it (your last
##     Player Combat against them), in its faction's look and sound, and a "NEW" tag on each
##     unit they've added since. Nothing on your first combat (you've seen nothing yet).
## Looks and sounds picked from mockups and sound options (2026-12-20): Sword Court a gold
## halo with rising motes and a warm horn swell; Obelisk a ring at the feet sending circuit
## lines up with a low hum and three soft blips; Admonistration a spreading crimson pool
## with rising drops and two low falling piano chords.

const SOUNDS := {
	"Sword Court": preload("res://assets/sfx/upgrade_aura_sword_court.wav"),
	"Obelisk": preload("res://assets/sfx/upgrade_aura_obelisk.wav"),
	"Admonistration": preload("res://assets/sfx/upgrade_aura_admonistration.wav"),
}
const LOOP := 2.2   # seconds per aura cycle; it repeats until the fight starts


## How each unit in `now` changed since `before` (matched by ArmyUnit.uid): {uid: "upgraded"}
## for one with more upgrade levels, {uid: "new"} for one that wasn't there. Empty when
## `before` is (nothing seen yet).
static func changes(before: Array[ArmyUnit], now: Array[ArmyUnit]) -> Dictionary:
	var result := {}
	if before.is_empty():
		return result
	var levels := {}
	for unit in before:
		levels[unit.uid] = unit.level()
	for unit in now:
		if not levels.has(unit.uid):
			result[unit.uid] = "new"
		elif unit.level() > levels[unit.uid]:
			result[unit.uid] = "upgraded"
	return result


## Marks `team`'s spawned units (spawned from `army`) that changed since `before`, and
## plays each upgraded faction's sound once. The marks go when the units are cleared, or
## by calling clear().
static func show(tree: SceneTree, team: int, army: Array[ArmyUnit], before: Array[ArmyUnit]) -> void:
	var changed := changes(before, army)
	if changed.is_empty():
		return
	var sounds := {}
	for node in tree.get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or unit.team != team or not unit.has_meta("army_index"):
			continue
		var index: int = unit.get_meta("army_index")
		if index < 0 or index >= army.size() or not changed.has(army[index].uid):
			continue
		if changed[army[index].uid] == "new":
			var tag := NewTag.new()
			tag.add_to_group("combat_start_marks")
			unit.add_child(tag)
			continue
		var faction := MatchRules.faction_of(unit.data)
		for back in [true, false]:   # the glow behind the sprite, the rising bits in front
			var aura := UpgradeAura.new()
			aura.faction = faction
			aura.back = back
			aura.add_to_group("combat_start_marks")
			unit.add_child(aura)
			if back:
				unit.move_child(aura, 0)
		sounds[faction] = true
	for faction in sounds:
		if SOUNDS.has(faction):
			Sfx.play(tree, SOUNDS[faction], 0.0, 0.0)


## Takes every mark off (the fight starts).
static func clear(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group("combat_start_marks"):
		node.queue_free()


## A unit's drawn size, unit-local: {top, foot, width}.
static func _shape(unit: BattleUnit) -> Dictionary:
	var foot := unit.sprite_foot()
	var height := 48.0
	var width := 36.0
	if unit.sprite != null and unit.sprite.texture != null:
		height = unit.sprite.texture.get_height() * absf(unit.sprite.scale.y)
		width = unit.sprite.texture.get_width() * absf(unit.sprite.scale.x)
	var foot_y := foot.y if foot != Vector2.ZERO else height * 0.5
	return {"top": foot_y - height * 0.85, "foot": foot_y, "width": minf(width, 48.0)}


## The upgrade aura, looping. `back` draws the part behind the sprite (halo, ring, pool),
## the other the part in front (motes, circuit lines, drops).
class UpgradeAura extends Node2D:
	const GOLD := Color(0.96, 0.83, 0.42)
	const MOTE := Color(1.0, 0.95, 0.77)
	const CIRCUIT := Color(0.37, 0.78, 1.0)
	const BLOOD := Color(0.56, 0.1, 0.18)
	const DROP := Color(0.7, 0.15, 0.24)
	var faction := ""
	var back := false
	var _time := 0.0
	var _shape := {}

	func _ready() -> void:
		_shape = CombatStartInfo._shape(get_parent() as BattleUnit)
		if faction != "Admonistration":   # light glows (adds); blood doesn't
			var glow := CanvasItemMaterial.new()
			glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			material = glow

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var k := fmod(_time, CombatStartInfo.LOOP) / CombatStartInfo.LOOP   # 0..1 through a cycle
		var top: float = _shape["top"]
		var foot: float = _shape["foot"]
		var w: float = _shape["width"]
		var mid := (top + foot) * 0.5
		match faction:
			"Obelisk":
				_draw_obelisk(k, top, foot, w)
			"Admonistration":
				_draw_admonistration(k, top, foot, w)
			_:
				_draw_sword_court(k, top, foot, w, mid)

	func _ellipse(center: Vector2, rx: float, ry: float, color: Color, filled := true, width := 2.0) -> void:
		var points := PackedVector2Array()
		for i in 33:
			var a := i / 32.0 * TAU
			points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		if filled:
			draw_colored_polygon(points, color)
		else:
			draw_polyline(points, color, width, true)

	func _draw_sword_court(k: float, top: float, foot: float, w: float, mid: float) -> void:
		if back:
			var swell := sin(k * PI)
			for layer in 3:   # soft edge: three fading layers
				var s := 1.0 + layer * 0.12
				_ellipse(Vector2(0, mid), w * 0.62 * s * (0.9 + 0.15 * swell), (foot - top) * 0.6 * s * (0.9 + 0.15 * swell),
						Color(GOLD, 0.32 * swell / (layer + 1)))
			return
		for i in 6:
			var p := fmod(k + i / 6.0, 1.0)
			var x := (fmod(i * 0.37, 1.0) - 0.5) * w * 0.9
			var y := foot - 4.0 - p * (foot - top) * 0.9
			draw_circle(Vector2(x, y), 1.6 + (1.0 - p), Color(MOTE, sin(p * PI)))

	func _draw_obelisk(k: float, top: float, foot: float, w: float) -> void:
		if back:
			var r := lerpf(0.3, 1.3, k)
			_ellipse(Vector2(0, foot), w * 0.55 * r, w * 0.18 * r, Color(CIRCUIT, 1.0 - k), false, 2.0)
			return
		var grow := minf(k / 0.7, 1.0)
		var fade := 1.0 - maxf((k - 0.7) / 0.3, 0.0)
		var xs := [-0.45, -0.2, 0.05, 0.3, 0.48]
		for i in xs.size():
			var x: float = xs[i] * w
			var reach := (foot - top) * (0.55 + 0.35 * fmod(i * 0.61, 1.0)) * grow
			var tip := Vector2(x, foot - reach)
			draw_line(Vector2(x, foot), tip, Color(CIRCUIT, 0.85 * fade), 1.5)
			if reach > 12.0:   # a little side trace partway up
				var at := foot - reach * 0.5
				draw_line(Vector2(x, at), Vector2(x + (6.0 if i % 2 == 0 else -6.0), at), Color(CIRCUIT, 0.85 * fade), 1.5)
			draw_circle(tip, 2.0, Color(CIRCUIT, fade))

	func _draw_admonistration(k: float, top: float, foot: float, w: float) -> void:
		if back:
			var spread := minf(k / 0.4, 1.0)
			var fade := 1.0 - maxf((k - 0.75) / 0.25, 0.0)
			_ellipse(Vector2(0, foot), w * 0.65 * spread, w * 0.15 * spread, Color(BLOOD, 0.8 * fade))
			return
		for i in 5:
			var p := fmod(k * 1.2 + i / 5.0, 1.0)
			var x := (fmod(i * 0.43, 1.0) - 0.5) * w * 0.9
			var y := foot - 2.0 - p * (foot - top) * 0.75
			var a := sin(p * PI)
			var r := 2.2
			draw_circle(Vector2(x, y), r, Color(DROP, a))
			draw_colored_polygon(PackedVector2Array([Vector2(x - r, y), Vector2(x + r, y), Vector2(x, y + r * 2.6)]), Color(DROP, a))


## "NEW" over a unit the enemy added since you last saw them: pops in, then stays until
## the fight starts.
class NewTag extends Node2D:
	const TEXT := Color(0.91, 0.91, 0.94)
	const BG := Color(0.11, 0.1, 0.15, 0.95)
	var _time := 0.0

	func _ready() -> void:
		position = Vector2(0, -62)
		z_index = 15

	func _process(delta: float) -> void:
		_time += delta
		var t := minf(_time / 0.35, 1.0)
		scale = Vector2.ONE * (t * 1.2 if t < 0.7 else lerpf(1.2, 1.0, (t - 0.7) / 0.3))
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var size := 11
		var text_size := font.get_string_size("NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		var box := Rect2(-text_size.x * 0.5 - 6.0, -text_size.y * 0.5 - 3.0, text_size.x + 12.0, text_size.y + 6.0)
		var style := StyleBoxFlat.new()
		style.bg_color = BG
		style.border_color = TEXT
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		draw_style_box(style, box)
		draw_string(font, Vector2(-text_size.x * 0.5, text_size.y * 0.5 - 3.0), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, size, TEXT)
