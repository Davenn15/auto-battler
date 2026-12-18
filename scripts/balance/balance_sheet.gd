class_name BalanceSheet
extends VBoxContainer
## The Glossary's Balance tab (developer only, see BalanceStore): one sortable table per kind
## (unit base stats, Keepsake stats, Ascension stats), picked in a sidebar on the left (each
## sheet's name for all of it, its tier chips for one tier). Each cell is the
## stored value (unit stats before tier scaling), with a bar behind it measured against the
## biggest value in its column among the rows shown. Click a header to sort by it (again to
## flip), a cell to edit it. Edits share Save and Revert with the details panel.

const ROW_HEIGHT := 24.0
## Column widths per sheet, [name, each number], so each fits beside the sidebar: unit
## names are short, Keepsake and Ascension names longer, and Ascensions have a column more.
const WIDTHS := {"units": [120.0, 70.0], "keepsakes": [150.0, 66.0], "ascensions": [135.0, 60.0]}
const HEADER_COLOR := Color(0.6, 0.6, 0.68)
const CHANGED := Color(1.0, 0.6, 0.24)
const PLAIN_BAR := Color(0.5, 0.5, 0.6)
const SIDEBAR_WIDTH := 125.0   # narrower than the Ascensions tab's: the tables need the room

## Each sheet: [label, [[column title, property, percent?, colour stat or -1], ...]].
const SHEETS := {
	"units": ["Unit stats", [["Health", "max_health", false, Shard.Kind.HEALTH], ["Might", "might", false, Shard.Kind.MIGHT],
			["Celerity", "celerity", false, Shard.Kind.CELERITY], ["Insight", "insight", false, Shard.Kind.INSIGHT],
			["M.Ward", "might_ward", false, Shard.Kind.MIGHT_WARD], ["C.Ward", "celerity_ward", false, Shard.Kind.CELERITY_WARD],
			["I.Ward", "insight_ward", false, Shard.Kind.INSIGHT_WARD], ["Range", "attack_range_cells", false, -1],
			["Charge", "max_charge", false, -1], ["Start", "starting_charge", false, -1], ["Regen", "health_regen", false, Shard.Kind.HEALTH],
			["Class", "unit_class", false, -1], ["Damage", "damage_label", false, -1]]],
	"keepsakes": ["Keepsakes", [["Might", "might", false, Shard.Kind.MIGHT], ["M.Ward", "might_ward", false, Shard.Kind.MIGHT_WARD],
			["Celerity", "celerity", false, Shard.Kind.CELERITY], ["C.Ward", "celerity_ward", false, Shard.Kind.CELERITY_WARD],
			["Insight", "insight", false, Shard.Kind.INSIGHT], ["I.Ward", "insight_ward", false, Shard.Kind.INSIGHT_WARD],
			["Health", "health", false, Shard.Kind.HEALTH], ["Wr.Ch", "wrack_chance", true, Shard.Kind.WRACK],
			["Wr.Dmg", "wrack_damage", true, Shard.Kind.WRACK], ["Vamp", "vampirism", true, Shard.Kind.MIGHT], ["Grit", "grit", false, -1]]],
	"ascensions": ["Ascensions", [["Might", "might", false, Shard.Kind.MIGHT], ["Celerity", "celerity", false, Shard.Kind.CELERITY],
			["Insight", "insight", false, Shard.Kind.INSIGHT], ["M.Ward", "might_ward", false, Shard.Kind.MIGHT_WARD],
			["C.Ward", "celerity_ward", false, Shard.Kind.CELERITY_WARD], ["I.Ward", "insight_ward", false, Shard.Kind.INSIGHT_WARD],
			["Health", "health", false, Shard.Kind.HEALTH], ["Wr.Ch", "wrack_chance", true, Shard.Kind.WRACK],
			["Wr.Dmg", "wrack_damage", true, Shard.Kind.WRACK], ["Dodge", "dodge_chance", true, -1],
			["Slots", "keepsake_slots", false, -1], ["Shards", "granted_shards", false, -1]]],
}

var _sheet := "units"
var _tier := 0   # 0 = every tier
var _sort_column := -1   # -1 = by name
var _descending := true
var _grid: GridContainer
var _status: Label
var _save: Button
var _revert: Button
var _sidebar: VBoxContainer
## Called after a save or revert, so the details panel can redraw.
var on_change: Callable


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	_status = Label.new()
	_status.add_theme_color_override("font_color", HEADER_COLOR)
	bar.add_child(_status)
	_revert = Button.new()
	_revert.text = "Revert"
	_revert.pressed.connect(func(): BalanceStore.revert(); _changed())
	bar.add_child(_revert)
	_save = Button.new()
	_save.pressed.connect(_on_save)
	bar.add_child(_save)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)
	_sidebar = VBoxContainer.new()
	_sidebar.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	_sidebar.add_theme_constant_override("separation", 2)
	body.add_child(_sidebar)
	body.add_child(VSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 2)
	_grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(_grid)
	_rebuild()


func _on_save() -> void:
	var problems := BalanceStore.save()
	_status.text = "Saved." if problems.is_empty() else "Not saved: " + "; ".join(problems)
	_changed()


## Redraws after an edit, save or revert (and lets the details panel redraw).
func _changed() -> void:
	_rebuild()
	if on_change.is_valid():
		on_change.call()


func refresh() -> void:
	_rebuild()


func _rows() -> Array:
	var rows: Array = []
	match _sheet:
		"units":
			for data in MatchRules.roster():
				if _tier == 0 or data.tier == _tier:
					rows.append(data)
		"keepsakes":
			rows.append_array(MatchRules.shards())
			rows.append_array(MatchRules.keepsakes())
		"ascensions":
			var pools: Array = [""]
			pools.append_array(Array(MatchRules.factions()))
			for pool in pools:
				for ascension in MatchRules.ascension_pool(pool):
					if (_tier == 0 or ascension.tier == _tier) and _has_stats(ascension) and not rows.has(ascension):
						rows.append(ascension)
	return rows


func _has_stats(obj: Object) -> bool:
	for column in SHEETS[_sheet][1]:
		if not is_zero_approx(float(obj.get(column[1]))):
			return true
	return false


static func _name_of(obj: Object) -> String:
	if obj is UnitData:
		return obj.get_title()
	if obj is Keepsake:
		return obj.get_display_name()
	if obj is Ascension:
		return obj.get_display_name()
	return str(obj)


## The sidebar: each sheet's name (all of it) and, for sheets with tiers, a chip per tier
## in its colour (just that tier). The sheet and tier showing are lit.
func _rebuild_sidebar() -> void:
	for child in _sidebar.get_children():
		_sidebar.remove_child(child)
		child.queue_free()
	for key in SHEETS:
		var sheet: String = key
		var lit := sheet == _sheet
		var name_button := Button.new()
		name_button.text = SHEETS[sheet][0]
		name_button.flat = true
		name_button.focus_mode = Control.FOCUS_NONE
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.add_theme_font_size_override("font_size", 15)
		var ink: Color = Glossary.SIDEBAR_LIT if lit and _tier == 0 else (Glossary.NAME_COLOR if not lit else Glossary.SIDEBAR_LIT.darkened(0.25))
		name_button.add_theme_color_override("font_color", ink)
		name_button.add_theme_color_override("font_hover_color", ink.lightened(0.3))
		name_button.pressed.connect(func(): _pick(sheet, 0))
		_sidebar.add_child(name_button)
		if sheet == "keepsakes":
			continue   # Keepsakes have no tiers
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", 3)
		_sidebar.add_child(chips)
		var indent := Control.new()
		indent.custom_minimum_size = Vector2(8, 0)
		chips.add_child(indent)
		for tier in [1, 2, 3, 4]:
			var chip := Button.new()
			chip.text = Ascension.NUMERALS[tier]
			chip.focus_mode = Control.FOCUS_NONE
			chip.custom_minimum_size = Vector2(26, 20)
			chip.add_theme_font_size_override("font_size", 11)
			var picked: bool = lit and _tier == tier
			for state in ["normal", "hover", "pressed"]:
				var style := StyleBoxFlat.new()
				style.bg_color = AscensionTierLook.COLORS[tier].lightened(0.2 if state == "hover" else 0.0)
				style.set_corner_radius_all(3)
				if picked:
					style.border_color = Color.WHITE
					style.set_border_width_all(2)
				chip.add_theme_stylebox_override(state, style)
			for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
				chip.add_theme_color_override(color_name, AscensionTierLook.CHIP_INK)
			var t: int = tier
			chip.pressed.connect(func(): _pick(sheet, t))
			chips.add_child(chip)


## Shows `sheet`, all of it (tier 0) or just `tier`.
func _pick(sheet: String, tier: int) -> void:
	if sheet != _sheet:
		_sort_column = -1
	_sheet = sheet
	_tier = 0 if sheet == "keepsakes" else tier
	_rebuild()


func _rebuild() -> void:
	_rebuild_sidebar()
	var pending := BalanceStore.pending()
	_save.text = "Save (%d)" % pending if pending > 0 else "Save"
	_save.disabled = pending == 0
	_revert.disabled = pending == 0
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var columns: Array = SHEETS[_sheet][1]
	_grid.columns = columns.size() + 1
	var rows := _rows()
	if _sort_column < 0:
		rows.sort_custom(func(a, b): return _name_of(a).to_lower() < _name_of(b).to_lower())
	else:
		var prop: String = columns[_sort_column][1]
		rows.sort_custom(func(a, b):
			var va := float(a.get(prop))
			var vb := float(b.get(prop))
			if is_equal_approx(va, vb):
				return _name_of(a).to_lower() < _name_of(b).to_lower()
			return va > vb if _descending else va < vb)
	# The header: the name column, then each column (click to sort).
	_grid.add_child(_header("Name" + (" ▾" if _sort_column < 0 else ""), -1, WIDTHS[_sheet][0]))
	for i in columns.size():
		var arrow := (" ▾" if _descending else " ▴") if i == _sort_column else ""
		_grid.add_child(_header(columns[i][0] + arrow, i, WIDTHS[_sheet][1]))
	var biggest: Array = []
	for column in columns:
		var top := 0.0
		for row in rows:
			top = maxf(top, absf(float(row.get(column[1]))))
		biggest.append(top)
	for row in rows:
		var name_label := Label.new()
		name_label.text = _name_of(row)
		name_label.custom_minimum_size = Vector2(WIDTHS[_sheet][0], ROW_HEIGHT)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.tooltip_text = name_label.text   # the full name, when it's cut short
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		if row is UnitData:   # units in their faction's colour
			name_label.add_theme_color_override("font_color", BattleGrid.FACTION_BORDER_COLORS.get(MatchRules.faction_of(row), Glossary.OTHER_FACTION_COLOR))
		_grid.add_child(name_label)
		for i in columns.size():
			var column: Array = columns[i]
			var cell := Cell.new()
			cell.target = BalanceStore.make_target(row, column[1])
			cell.percent = column[2]
			cell.color = Keyphrases.color_of(column[3]).darkened(0.45) if column[3] >= 0 else PLAIN_BAR.darkened(0.45)
			cell.share = absf(float(row.get(column[1]))) / biggest[i] if biggest[i] > 0.0 else 0.0
			if not BalanceStore.choices_of(cell.target).is_empty():
				cell.share = 0.0   # a name picked from a list: no compare bar
			cell.custom_minimum_size = Vector2(WIDTHS[_sheet][1], ROW_HEIGHT)
			cell.edited.connect(func(): _changed())
			_grid.add_child(cell)


func _header(text: String, column: int, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(width, ROW_HEIGHT)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if column < 0 else HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_color_override("font_color", HEADER_COLOR)
	button.pressed.connect(func():
		if _sort_column == column:
			_descending = not _descending
		else:
			_sort_column = column
			_descending = true
		_rebuild())
	return button


## One editable number with its compare bar.
class Cell extends Control:
	signal edited
	var target: Dictionary
	var percent := false
	var color := Color.GRAY
	var share := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		gui_input.connect(func(event: InputEvent):
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				BalanceStore.open_editor(self, target, func(): edited.emit()))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.13, 0.16))
		if share > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * share, size.y)), color)
		var value := float(BalanceStore.value_of(target))
		var text := Keyphrases._number(value * 100.0) + "%" if percent else Keyphrases._number(value)
		var named := BalanceStore.choice_name(target)
		if named != "":
			text = named
		var font := get_theme_default_font()
		var font_size := 14
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var ink := BalanceSheet.CHANGED if BalanceStore.is_changed(target) else Color(0.9, 0.9, 0.95)
		if is_zero_approx(value) and not BalanceStore.is_changed(target):
			ink = Color(0.45, 0.45, 0.5)
		draw_string(font, Vector2(size.x - width - 6.0, size.y * 0.5 + font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
