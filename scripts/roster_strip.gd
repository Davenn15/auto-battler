class_name RosterStrip
extends PanelContainer
## The random battle's roster: every unit's portrait in a strip along the bottom of the
## screen, filtered by faction. Pressing a portrait starts a drag (drag_started); the random
## battle scene follows the mouse and drops the unit where it's let go.

signal drag_started(data: UnitData)

const HEIGHT := 46.0
const PORTRAIT := 34.0

var _roster: Array[UnitData] = []
var _factions: Array[String] = []
var _portraits := {}    # UnitData -> Button
var _filters: Array[Button] = []
var _filter := ""       # "" shows every faction


func setup(roster: Array[UnitData], factions: Array[String]) -> void:
	_roster = roster
	_factions = factions


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP   # clicks here don't reach the board
	add_theme_stylebox_override("panel", RandomBattleSetup.frame_style(4))
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 0
	offset_right = 0
	offset_top = -HEIGHT
	offset_bottom = 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for faction in [""] + _factions:
		var button := Button.new()
		button.text = "All" if faction == "" else _short(faction)
		button.tooltip_text = "Every faction" if faction == "" else faction
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.button_pressed = faction == _filter
		button.pressed.connect(_set_filter.bind(faction))
		row.add_child(button)
		_filters.append(button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var portraits := HBoxContainer.new()
	portraits.add_theme_constant_override("separation", 2)
	scroll.add_child(portraits)
	for data in _roster:
		var button := Button.new()
		button.icon = data.sprite
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "%s  (tier %d, %s)\nDrag onto the board." % [data.get_title(), data.tier, MatchRules.faction_of(data)]
		button.button_down.connect(func(): drag_started.emit(data))
		portraits.add_child(button)
		_portraits[data] = button


## "Sword Court" -> "SC", "Obelisk" -> "OB", "Admonistration" -> "ADM": the short names the
## project uses.
const SHORT := {"Admonistration": "ADM"}

static func _short(faction: String) -> String:
	if SHORT.has(faction):
		return SHORT[faction]
	var words := faction.split(" ", false)
	if words.size() > 1:
		return "".join(PackedStringArray(Array(words).map(func(w): return w[0])))
	return faction.substr(0, 2).to_upper()


func _set_filter(faction: String) -> void:
	_filter = faction
	for i in _filters.size():
		_filters[i].set_pressed_no_signal(([""] + _factions)[i] == faction)
	for data in _portraits:
		_portraits[data].visible = faction == "" or MatchRules.faction_of(data) == faction
