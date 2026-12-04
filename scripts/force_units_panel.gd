class_name ForceUnitsPanel
extends PanelContainer
## The random battle scene's Force units window: every unit's portrait, by faction. Click
## one, choose Team 1 or Team 2, then a path (Random, Base, A, A1...) to force it onto that
## team. Forced units are listed per team (click one to remove it) and outlined in their
## team's colour in the grid. "Roll with these" rolls new teams around them.
##
## The picks live in `picks` (static), so they last through New teams but not past closing
## the game. Each pick is {"data": UnitData, "path": Array or null (a random path)}.

signal roll_pressed
signal picks_changed

const PORTRAIT := 40.0
const FRAME_COLOR := LineupPanel.FRAME_COLOR
const BORDER_COLOR := LineupPanel.BORDER_COLOR
const PICKED_COLOR := Color(0.91, 0.78, 0.29)

## team (1 or 2) -> Array of picks.
static var picks := {1: [], 2: []}

var roster: Array[UnitData] = []
var _selected: UnitData = null
var _team := 1
var _portraits := {}   # UnitData -> Button
var _choice_row: HBoxContainer   # name, team buttons, path buttons for the selected unit
var _team_lists := {}  # team -> HFlowContainer


static func count() -> int:
	return picks[1].size() + picks[2].size()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", _style(FRAME_COLOR, BORDER_COLOR, 2, 6, 10))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(640, 0)
	_build()
	_refresh()


func _build() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Force units"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("Close", hide))
	column.add_child(header)

	# The roster, one row of portraits per faction, by tier then name.
	var by_faction := {}
	for data in roster:
		var faction := MatchRules.faction_of(data)
		if not by_faction.has(faction):
			by_faction[faction] = []
		by_faction[faction].append(data)
	for faction in MatchRules.factions():
		if not by_faction.has(faction):
			continue
		var units: Array = by_faction[faction]
		units.sort_custom(func(a, b): return a.tier < b.tier if a.tier != b.tier else a.get_title() < b.get_title())
		var label := Label.new()
		label.text = faction
		label.add_theme_color_override("font_color", LineupPanel.ITEM_COLOR)
		column.add_child(label)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		for data in units:
			row.add_child(_portrait(data))
		column.add_child(row)

	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 4)
	column.add_child(_choice_row)

	for team in [1, 2]:
		var box := HBoxContainer.new()
		var label := Label.new()
		label.text = "Team %d:" % team
		label.add_theme_color_override("font_color", DamageTracker.TEAM_COLORS.get(team, Color.WHITE))
		label.custom_minimum_size = Vector2(64, 0)
		box.add_child(label)
		var list := HFlowContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("h_separation", 4)
		box.add_child(list)
		_team_lists[team] = list
		column.add_child(box)

	var footer := HBoxContainer.new()
	var hint := Label.new()
	hint.text = "Click a forced unit to remove it. The ARV goes up if they cost more."
	hint.add_theme_color_override("font_color", LineupPanel.DEAD_COLOR.lightened(0.2))
	hint.add_theme_font_size_override("font_size", 12)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	footer.add_child(_button("Clear all", func():
		picks = {1: [], 2: []}
		_refresh()))
	footer.add_child(_button("Roll with these", roll_pressed.emit))
	column.add_child(footer)


func _portrait(data: UnitData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	button.icon = data.sprite
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = "%s (tier %d)" % [data.get_title(), data.tier]
	button.pressed.connect(func(): _select(data))
	_portraits[data] = button
	return button


## Shows the team and path choices for `data`.
func _select(data: UnitData) -> void:
	_selected = data
	_refresh()


func _refresh_choices() -> void:
	for child in _choice_row.get_children():
		child.queue_free()
	if _selected == null:
		var hint := Label.new()
		hint.text = "Click a unit to force it onto a team."
		hint.add_theme_color_override("font_color", LineupPanel.ITEM_COLOR)
		_choice_row.add_child(hint)
		return
	var name_label := Label.new()
	name_label.text = _selected.get_title()
	name_label.custom_minimum_size = Vector2(110, 0)
	_choice_row.add_child(name_label)
	for team in [1, 2]:
		var button := _button("Team %d" % team, func():
			_team = team
			_refresh())
		var color: Color = DamageTracker.TEAM_COLORS.get(team, Color.WHITE)
		button.add_theme_color_override("font_color", color)
		if team == _team:
			button.add_theme_stylebox_override("normal", _style(Color(color, 0.25), color, 2, 4, 4))
		_choice_row.add_child(button)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 0)
	_choice_row.add_child(spacer)
	_choice_row.add_child(_button("Random", func(): _add(null)))
	# Base, then each path followed by its own upgrades: A, A1, A2, B, B1, B2.
	var paths: Array = [[]]
	for i in _selected.upgrades.size():
		paths.append([i])
		for j in _selected.upgrades[i].next_choices.size():
			paths.append([i, j])
	for path in paths:
		var label := RandomTeams.path_label(path)
		_choice_row.add_child(_button("Base" if label == "base" else label, func(): _add(path)))


func _add(path) -> void:
	picks[_team].append({"data": _selected, "path": path})
	_refresh()


func _refresh() -> void:
	picks_changed.emit()
	_refresh_choices()
	var forced_on := {}   # UnitData -> team
	for team in [1, 2]:
		var list: HFlowContainer = _team_lists[team]
		for child in list.get_children():
			child.queue_free()
		if picks[team].is_empty():
			var none := Label.new()
			none.text = "random"
			none.add_theme_color_override("font_color", LineupPanel.DEAD_COLOR)
			list.add_child(none)
		for i in picks[team].size():
			var pick: Dictionary = picks[team][i]
			var d: UnitData = pick["data"]
			forced_on[d] = team if forced_on.get(d, team) == team else 3   # 3: forced on both teams
			var path_text := "random path" if pick["path"] == null else RandomTeams.path_label(pick["path"])
			var chip := _button("%s · %s  ×" % [pick["data"].get_title(), "Base" if path_text == "base" else path_text], func():
				picks[team].remove_at(i)
				_refresh())
			list.add_child(chip)
	for data in _portraits:
		var button: Button = _portraits[data]
		if forced_on.has(data):
			var color: Color = DamageTracker.TEAM_COLORS.get(forced_on[data], Color.WHITE)   # white: both teams
			button.add_theme_stylebox_override("normal", _style(Color(0.16, 0.16, 0.2), color, 2, 4, 2))
		elif data == _selected:
			button.add_theme_stylebox_override("normal", _style(Color(0.16, 0.16, 0.2), PICKED_COLOR, 2, 4, 2))
		else:
			button.remove_theme_stylebox_override("normal")


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_press)
	return button


static func _style(bg: Color, border: Color, width: int, radius: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
