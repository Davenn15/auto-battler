class_name DamageTracker
extends PanelContainer
## A damage meter: each team's units ranked by damage dealt (or Support given, or damage
## taken), one bar each, biggest at the top. In Damage and Tank mode each bar is split by
## damage type, sized by how much of each type that unit dealt or took. In Support mode it's
## healing on the left and shielding on the right. Bars are scaled to the highest total on
## either team, so the two columns can be compared.
##
## Click a unit's bar to unfold the sources behind it (Attacks, its Gambit, each Passive,
## Ascension and Keepsake, Bleed, ...), biggest first, each with its amount and share; in
## Tank mode the sources are the enemy abilities that hit it. Click again to fold it.
##
## In a match it's docked top-left at all times (see dock_left) as a window that folds
## down to its title bar: click the title to expand or collapse it.

const TEAM_NAMES := {1: "Team 1", 2: "Team 2"}
const TEAM_COLORS := {
	1: Color(0.4, 0.65, 1.0),   # blue
	2: Color(1.0, 0.4, 0.4),    # red
}

const MODES := {"damage": "Damage", "support": "Support", "tank": "Tank"}
const HEALING_COLOR := Color(0.35, 0.8, 0.4)
const SHIELDING_COLOR := Color(0.85, 0.9, 0.95)
## Which entry key holds the per-damage-type split for each split-by-type mode.
const TYPE_KEYS := {"damage": "types", "tank": "taken_types"}

const FRAME_COLOR := Color(0.09, 0.09, 0.11, 0.92)
const BORDER_COLOR := Color(0.38, 0.38, 0.44)
const COLUMN_WIDTH := 190.0
## In planning the meter sits in the strip left of the board, as wide as the unit info
## panel (two columns of this plus the gap and frame).
const PLANNING_COLUMN_WIDTH := 139.0
const PLANNING_TOP := 36.0   # just under the match's top bar

var _stats: Dictionary = {}     # unit instance id -> {name, team, damage, healing, shielding, support, tank, types, taken_types, sources}
## Unit ids whose bars are unfolded to show their sources.
var _open: Dictionary = {}
## Damage taken that hasn't been put down to a source yet: take_damage reports what the
## victim took, then the attacker reports what it dealt and what dealt it. [victim id,
## amount, damage type], or empty.
var _pending_taken: Array = []
## Sources shown under an unfolded bar; the rest are summed into one "Other" row.
const MAX_SOURCES := 8
var _columns: Dictionary = {}   # team -> VBoxContainer of MeterRows
var _titles: Dictionary = {}    # team -> its column's title Label
var _waiting: Label
var _legend: HBoxContainer          # damage types (Damage and Tank)
var _support_legend: HBoxContainer  # healing and shielding (Support)
var _header: Label    # "Last combat", shown in planning
var _mode: String = "damage"
var _dirty: bool = false
var _planning := false
## Docked: a title bar that folds the rest away (a match). Off: the plain corner meter.
var _docked := false
var expanded := true
var _title_button: Button
var _body: Array[Control] = []   # everything under the title bar
## Sent when the window folds or unfolds, so the screen can make room around it.
signal expanded_changed(expanded: bool)


func _ready() -> void:
	add_to_group("damage_tracker")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _frame_style())
	# Top-right corner, growing left and down as the meter fills.
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	add_child(layout)

	# The title bar, docked only: click it to fold the meter away or bring it back.
	_title_button = Button.new()
	_title_button.flat = true
	_title_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_button.focus_mode = Control.FOCUS_NONE
	_title_button.add_theme_font_size_override("font_size", 14)
	_title_button.tooltip_text = "Click to expand or collapse the damage meter."
	_title_button.pressed.connect(func(): set_expanded(not expanded))
	_title_button.visible = false
	layout.add_child(_title_button)

	_header = Label.new()
	_header.text = "Last combat"
	_header.add_theme_font_size_override("font_size", 12)
	_header.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	_header.visible = false
	layout.add_child(_header)

	# Tab buttons: only one can be pressed at a time.
	var tabs := HBoxContainer.new()
	layout.add_child(tabs)
	_body.append(tabs)
	var group := ButtonGroup.new()
	for mode in MODES:
		var button := Button.new()
		button.text = MODES[mode]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = (mode == _mode)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_set_mode.bind(mode))
		tabs.add_child(button)

	_waiting = Label.new()
	_waiting.text = "Appears once the fight starts."
	_waiting.add_theme_font_size_override("font_size", 12)
	_waiting.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	layout.add_child(_waiting)
	_body.append(_waiting)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	layout.add_child(row)
	_body.append(row)
	for team in TEAM_COLORS:
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
		column.add_theme_constant_override("separation", 2)
		var title := Label.new()
		title.text = TEAM_NAMES.get(team, "Team %d" % team)
		title.add_theme_color_override("font_color", TEAM_COLORS[team])
		title.add_theme_font_size_override("font_size", 13)
		column.add_child(title)
		row.add_child(column)
		_columns[team] = column
		_titles[team] = title

	_legend = HBoxContainer.new()
	_legend.add_theme_constant_override("separation", 10)
	for damage_type in Stats.DAMAGE_TYPE_COLORS:
		_legend.add_child(_legend_entry(Stats.DAMAGE_TYPE_NAMES[damage_type], Stats.DAMAGE_TYPE_COLORS[damage_type]))
	layout.add_child(_legend)
	_body.append(_legend)
	_support_legend = HBoxContainer.new()
	_support_legend.add_theme_constant_override("separation", 10)
	_support_legend.add_child(_legend_entry("Healing", HEALING_COLOR))
	_support_legend.add_child(_legend_entry("Shielding", SHIELDING_COLOR))
	layout.add_child(_support_legend)
	_body.append(_support_legend)
	_refresh()


## Docks the meter top-left, `top` pixels down, as a window that folds to its title bar,
## at the narrow width that matches the unit info panel. It stays there in planning and
## combat alike.
func dock_left(top: float) -> void:
	_docked = true
	_title_button.visible = true
	for team in _columns:
		(_columns[team] as Control).custom_minimum_size.x = PLANNING_COLUMN_WIDTH
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	offset_top = top
	grow_horizontal = Control.GROW_DIRECTION_END
	_refresh()


## Folds the meter down to its title bar (false) or opens it again (true). Docked only.
func set_expanded(on: bool) -> void:
	if on == expanded:
		return
	expanded = on
	_refresh()
	reset_size()
	expanded_changed.emit(on)


## The screen y of the meter's bottom edge, for stacking things under it.
func bottom_edge() -> float:
	return global_position.y + get_combined_minimum_size().y


func _frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = FRAME_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	return style


## A small coloured square and a name, for the key under the bars.
func _legend_entry(text: String, color: Color) -> HBoxContainer:
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 4)
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.custom_minimum_size = Vector2(10, 10)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entry.add_child(swatch)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	entry.add_child(label)
	return entry


## Clears old numbers. Call once at the start of a battle.
## Renames the columns (e.g. {1: "You", 2: "Opponent"}); with `swap_colors` team 1 shows
## red and team 2 blue, for when the local player is team 2.
func set_team_titles(names: Dictionary, swap_colors: bool = false) -> void:
	for team in _titles:
		var title: Label = _titles[team]
		title.text = names.get(team, TEAM_NAMES.get(team, "Team %d" % team))
		var shown: int = (3 - team) if swap_colors else team
		title.add_theme_color_override("font_color", TEAM_COLORS.get(shown, Color.WHITE))


func reset() -> void:
	_stats.clear()
	_open.clear()
	_pending_taken.clear()
	_refresh()


## True once a fight has filled the meter (it keeps the last fight's numbers until reset).
func has_results() -> bool:
	return not _stats.is_empty()


## Planning layout (`on`): the last fight's numbers, titled "Last combat", in the strip
## left of the board and narrowed to fit. Off: the full meter in the top-right corner.
func set_planning(on: bool) -> void:
	_planning = on
	_header.visible = on and (not _docked or expanded)
	if _docked:   # stays where it's docked; only the "Last combat" line changes
		_refresh()
		reset_size()
		return
	for team in _columns:
		(_columns[team] as Control).custom_minimum_size.x = PLANNING_COLUMN_WIDTH if on else COLUMN_WIDTH
	if on:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 8)
		offset_top = PLANNING_TOP
		grow_horizontal = Control.GROW_DIRECTION_END
	else:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_refresh()


## Adds a unit to the meter (at 0) so it shows even if it never deals damage.
func register(unit: BattleUnit) -> void:
	var unit_name: String = unit.data.get_title() if unit.data != null else str(unit.name)
	_stats[unit.get_instance_id()] = {"name": unit_name, "team": unit.team, "damage": 0.0,
			"healing": 0.0, "shielding": 0.0, "support": 0.0, "tank": 0.0, "types": {}, "taken_types": {},
			"sources": {"damage": {}, "support": {}, "tank": {}}, "id": unit.get_instance_id()}
	_refresh()


## `source`: what dealt it (see DamageSource), for the unit's breakdown.
func record_damage(unit_id: int, amount: float, _lifesteal: bool = true, source = null) -> void:
	# Every damage report comes straight after the hit, so this is that hit's type.
	var damage_type := BattleUnit.last_damage_type
	var label := DamageSource.name_of(source, unit_id)
	var entry = _stats.get(unit_id)
	if entry != null:
		entry["types"][damage_type] = entry["types"].get(damage_type, 0.0) + amount
		_add_source(entry, "damage", label, damage_type, amount)
	if not _pending_taken.is_empty():   # the hit this report follows: the victim's Tank source
		var who: String = entry["name"] if entry != null else ""
		_settle_taken((who + " – " + label) if who != "" else label)
	_add_stat(unit_id, "damage", amount)


func record_healing(unit_id: int, amount: float, source = null) -> void:
	var entry = _stats.get(unit_id)
	if entry != null:
		_add_source(entry, "support", DamageSource.name_of(source, unit_id), HEALING, amount)
	_add_stat(unit_id, "healing", amount)
	_add_stat(unit_id, "support", amount)


func record_shielding(unit_id: int, amount: float, source = null) -> void:
	var entry = _stats.get(unit_id)
	if entry != null:
		_add_source(entry, "support", DamageSource.name_of(source, unit_id), SHIELDING, amount)
	_add_stat(unit_id, "shielding", amount)
	_add_stat(unit_id, "support", amount)


## Damage a unit took (health lost plus shield soaked), for the Tank tab. Its source comes
## from the attacker's damage report straight after (see record_damage).
func record_taken(unit_id: int, amount: float, damage_type: int) -> void:
	var entry = _stats.get(unit_id)
	if entry != null:
		entry["taken_types"][damage_type] = entry["taken_types"].get(damage_type, 0.0) + amount
		_settle_taken(DamageSource.OTHER)   # an earlier hit nobody claimed
		_pending_taken = [unit_id, amount, damage_type]
	_add_stat(unit_id, "tank", amount)


## Keys for the Support split inside a source (Damage and Tank use damage types).
const HEALING := -1
const SHIELDING := -2

## Adds `amount` to `entry`'s `label` source in `mode`, under `kind` (a damage type, or
## HEALING / SHIELDING).
func _add_source(entry: Dictionary, mode: String, label: String, kind: int, amount: float) -> void:
	if amount <= 0.0:
		return
	var sources: Dictionary = entry["sources"][mode]
	var source: Dictionary = sources.get_or_add(label, {"total": 0.0, "parts": {}})
	source["total"] += amount
	source["parts"][kind] = source["parts"].get(kind, 0.0) + amount
	if _open.has(entry["id"]) and mode == _mode:
		_dirty = true


## Puts the pending damage taken down to `label` on the victim's Tank breakdown.
func _settle_taken(label: String) -> void:
	if _pending_taken.is_empty():
		return
	var entry = _stats.get(_pending_taken[0])
	if entry != null:
		_add_source(entry, "tank", label, _pending_taken[2], _pending_taken[1])
	_pending_taken = []


func _add_stat(unit_id: int, key: String, amount: float) -> void:
	var entry = _stats.get(unit_id)
	if entry == null:
		return
	entry[key] += amount
	if key == _mode:
		_dirty = true   # redraw once per frame, not once per record


func _set_mode(mode: String) -> void:
	_mode = mode
	_refresh()


func _process(_delta: float) -> void:
	_settle_taken(DamageSource.OTHER)   # anything still unclaimed by now never will be
	if _dirty:
		_dirty = false
		_refresh()


## Rebuilds both columns: rows sorted biggest first, every bar scaled to the top total.
func _refresh() -> void:
	if _docked:
		_title_button.text = ("▾  " if expanded else "▸  ") + "Damage meter"
		for part in _body:
			part.visible = expanded
		_header.visible = _planning and expanded
		if not expanded:
			return
	_waiting.text = "Appears once the fight starts." if not _planning else "Shows the last fight once there's been one."
	_waiting.visible = _stats.is_empty()
	_legend.visible = TYPE_KEYS.has(_mode) and not _stats.is_empty()
	_support_legend.visible = _mode == "support" and not _stats.is_empty()
	var top := 1.0
	for entry in _stats.values():
		top = maxf(top, entry[_mode])
	for team in _columns:
		var column: VBoxContainer = _columns[team]
		var rows: Array = _stats.values().filter(func(e): return e["team"] == team)
		rows.sort_custom(func(a, b): return a[_mode] > b[_mode])
		# Reuse the row nodes already there; add or remove only what's needed.
		var needed := rows.size() + 1   # +1 for the team title
		while column.get_child_count() > needed:
			var extra := column.get_child(column.get_child_count() - 1)
			column.remove_child(extra)
			extra.queue_free()
		while column.get_child_count() < needed:
			var block := UnitBlock.new()
			block.toggled.connect(_toggle)
			column.add_child(block)
		for i in rows.size():
			(column.get_child(i + 1) as UnitBlock).show_entry(rows[i], _mode, top, _open.has(rows[i]["id"]))


## Unfolds or folds a unit's sources.
func _toggle(entry: Dictionary) -> void:
	if _open.has(entry["id"]):
		_open.erase(entry["id"])
	else:
		_open[entry["id"]] = true
	_refresh()
	reset_size()
	expanded_changed.emit(expanded)   # its height changed: the screen re-stacks under it


## A unit's bar and, when unfolded, its sources under it.
class UnitBlock extends VBoxContainer:
	signal toggled(entry: Dictionary)
	var row := MeterRow.new()
	var details := VBoxContainer.new()
	var _entry = null

	func _init() -> void:
		add_theme_constant_override("separation", 2)
		details.add_theme_constant_override("separation", 1)
		add_child(row)
		add_child(details)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.tooltip_text = "Click to see where this came from."
		row.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _entry != null:
				row.accept_event()
				toggled.emit(_entry))

	func show_entry(entry: Dictionary, mode: String, top: float, open: bool) -> void:
		_entry = entry
		row.open = open
		row.show_entry(entry, mode, top)
		details.visible = open
		if not open:
			return
		var sources: Array = []
		for label in entry["sources"][mode]:
			sources.append([label, entry["sources"][mode][label]])
		sources.sort_custom(func(a, b): return a[1]["total"] > b[1]["total"])
		if sources.size() > DamageTracker.MAX_SOURCES:   # the smallest go into one row
			var rest := {"total": 0.0, "parts": {}}
			for extra in sources.slice(DamageTracker.MAX_SOURCES - 1):
				rest["total"] += extra[1]["total"]
				for kind in extra[1]["parts"]:
					rest["parts"][kind] = rest["parts"].get(kind, 0.0) + extra[1]["parts"][kind]
			sources = sources.slice(0, DamageTracker.MAX_SOURCES - 1)
			sources.append(["Other (%d more)" % (entry["sources"][mode].size() - sources.size()), rest])
		var needed := maxi(sources.size(), 1)
		while details.get_child_count() > needed:
			var extra := details.get_child(details.get_child_count() - 1)
			details.remove_child(extra)
			extra.queue_free()
		while details.get_child_count() < needed:
			details.add_child(SourceRow.new())
		var total: float = entry[mode]
		var biggest: float = sources[0][1]["total"] if not sources.is_empty() else 1.0
		if sources.is_empty():
			(details.get_child(0) as SourceRow).show_source("Nothing yet", {"total": 0.0, "parts": {}}, 1.0, 1.0)
		for i in sources.size():
			(details.get_child(i) as SourceRow).show_source(sources[i][0], sources[i][1], biggest, total)


## One source under an unfolded bar: its name, then its amount and share of the unit's
## total, over a bar scaled to the unit's biggest source and split like the unit's bar.
class SourceRow extends Control:
	const HEIGHT := 13.0
	const FONT_SIZE := 10
	const INDENT := 10.0
	const TRACK_COLOR := Color(1, 1, 1, 0.04)
	const BAR_ALPHA := 0.55
	var _label := ""
	var _value := ""
	var _segments: Array = []   # [length fraction, color]

	func _init() -> void:
		custom_minimum_size = Vector2(0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_source(label: String, source: Dictionary, biggest: float, total: float) -> void:
		_label = label
		var amount: float = source["total"]
		_value = "%d · %d%%" % [roundi(amount), roundi(100.0 * amount / maxf(total, 1.0))] if amount > 0.0 else ""
		_segments.clear()
		var parts: Dictionary = source["parts"]
		for kind in [DamageTracker.HEALING, DamageTracker.SHIELDING]:
			if parts.has(kind):
				_segments.append([parts[kind] / maxf(biggest, 1.0),
						DamageTracker.HEALING_COLOR if kind == DamageTracker.HEALING else DamageTracker.SHIELDING_COLOR])
		for damage_type in Stats.DAMAGE_TYPE_COLORS:
			if parts.has(damage_type):
				_segments.append([parts[damage_type] / maxf(biggest, 1.0), Stats.DAMAGE_TYPE_COLORS[damage_type]])
		for damage_type in parts:   # any type without a colour of its own (Pure, ...)
			if damage_type >= 0 and not Stats.DAMAGE_TYPE_COLORS.has(damage_type):
				_segments.append([parts[damage_type] / maxf(biggest, 1.0), Stats.damage_color(damage_type)])
		queue_redraw()

	func _draw() -> void:
		var width := size.x - INDENT
		draw_rect(Rect2(INDENT, 0, width, size.y), TRACK_COLOR)
		var x := INDENT
		for segment in _segments:
			var w: float = segment[0] * width
			if w > 0.0:
				draw_rect(Rect2(x, 1.0, w, size.y - 2.0), Color(segment[1], BAR_ALPHA))
			x += w
		var font := ThemeDB.fallback_font
		var baseline := (size.y + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0
		var value_width := font.get_string_size(_value, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_text(font, Vector2(INDENT + 3, baseline), _fit(font, _label, width - value_width - 12.0), HORIZONTAL_ALIGNMENT_LEFT, width - value_width - 12.0)
		_text(font, Vector2(INDENT + 3, baseline), _value, HORIZONTAL_ALIGNMENT_RIGHT, width - 6.0)

	## `text` cut short with an ellipsis so it fits in `width`.
	func _fit(font: Font, text: String, width: float) -> String:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x <= width:
			return text
		while text.length() > 1 and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width:
			text = text.left(-1)
		return text.strip_edges() + "…"

	func _text(font: Font, pos: Vector2, text: String, align: HorizontalAlignment, width: float) -> void:
		draw_string_outline(font, pos, text, align, width, FONT_SIZE, 3, Color(0, 0, 0, 0.85))
		draw_string(font, pos, text, align, width, FONT_SIZE, Color(0.92, 0.92, 0.92))


## One bar: the unit's name on the left, its total on the right, over a bar whose length
## is its share of the top total. In Damage and Tank mode the bar is split by damage type;
## in Support mode it's healing, then shielding.
## The bar and number glide toward new values rather than jumping (purely visual).
class MeterRow extends Control:
	const HEIGHT := 16.0
	const FONT_SIZE := 11
	const TRACK_COLOR := Color(1, 1, 1, 0.06)
	## How fast the shown bar closes the gap to the real value: the share of the gap closed
	## each second is about 1 - e^-SMOOTHING (8 = most of the way in about a quarter second).
	const SMOOTHING := 8.0
	## Below this (in fractions of the bar / points), it just lands on the real value.
	const SETTLE := 0.0005

	var _name: String = ""
	var _total: float = 0.0          # real total
	var _shown_total: float = 0.0    # the number drawn, easing toward _total
	var _targets: Array = []         # [length fraction, color] per segment, the real lengths
	var _shown: Array = []           # the lengths drawn, one per segment, easing toward _targets
	var _entry = null                # which unit's entry this row showed last (to snap on a swap)
	var _mode: String = ""
	var open := false                # its sources are unfolded under it (▾) or not (▸)

	func _init() -> void:
		custom_minimum_size = Vector2(0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_entry(entry: Dictionary, mode: String, top: float) -> void:
		_name = entry["name"]
		_total = entry[mode]
		_targets.clear()
		# Always the same segments in the same order (zero-length when unused), so each one
		# eases from its own old length.
		if DamageTracker.TYPE_KEYS.has(mode):
			var types: Dictionary = entry[DamageTracker.TYPE_KEYS[mode]]
			for damage_type in Stats.DAMAGE_TYPE_COLORS:   # Might, Insight, Celerity
				var amount: float = types.get(damage_type, 0.0)
				_targets.append([amount / top, Stats.DAMAGE_TYPE_COLORS[damage_type]])
		else:   # Support: healing on the left, shielding on the right
			_targets.append([entry["healing"] / top, DamageTracker.HEALING_COLOR])
			_targets.append([entry["shielding"] / top, DamageTracker.SHIELDING_COLOR])
		# A different unit in this row (rankings changed) or another tab: start there at once.
		var snap := not is_same(entry, _entry) or mode != _mode or _shown.size() != _targets.size()
		_entry = entry
		_mode = mode
		if snap:
			_shown.clear()
			for target in _targets:
				_shown.append(target[0])
			_shown_total = _total
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		var weight := 1.0 - exp(-SMOOTHING * delta)
		var moving := false
		for i in _shown.size():
			var target: float = _targets[i][0]
			if absf(target - _shown[i]) < SETTLE:
				_shown[i] = target
			else:
				_shown[i] = lerpf(_shown[i], target, weight)
				moving = true
		if absf(_total - _shown_total) < 0.5:
			_shown_total = _total
		else:
			_shown_total = lerpf(_shown_total, _total, weight)
			moving = true
		queue_redraw()
		if not moving:
			set_process(false)   # settled: nothing to animate until the next change

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), TRACK_COLOR)
		var x := 0.0
		for i in _shown.size():
			var width: float = _shown[i] * size.x
			if width > 0.0:
				draw_rect(Rect2(x, 1.0, width, size.y - 2.0), _targets[i][1])
			x += width
		var font := ThemeDB.fallback_font
		var baseline := (size.y + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0
		_draw_shadowed(font, Vector2(4, baseline), ("▾ " if open else "▸ ") + _name, HORIZONTAL_ALIGNMENT_LEFT)
		_draw_shadowed(font, Vector2(4, baseline), str(roundi(_shown_total)), HORIZONTAL_ALIGNMENT_RIGHT)

	## White text with a dark outline, readable over any bar colour.
	func _draw_shadowed(font: Font, pos: Vector2, text: String, align: HorizontalAlignment) -> void:
		var width := size.x - 8.0
		draw_string_outline(font, pos, text, align, width, FONT_SIZE, 3, Color(0, 0, 0, 0.85))
		draw_string(font, pos, text, align, width, FONT_SIZE, Color.WHITE)
