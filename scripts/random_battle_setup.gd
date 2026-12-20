class_name RandomBattleSetup
extends PanelContainer
## The random battle's Setup window: both teams side by side (team 2 on the left, team 1 on
## the right). Each team has its Aura and Reserve ranges, faction, Generate and Clear, its
## army-wide Ascensions, and a row per unit: lock, path, Keepsakes, Ascensions and remove.
## Below them, the settings both teams share. Every change goes through the RandomBattle
## scene, which keeps the setup and rebuilds the board.

const FONT_SIZE := 12
const ICON := Vector2(22, 22)
const ITEM_COLUMNS := 10
const CHIP_COLOR := Color(0.85, 0.78, 0.55)

var battle: RandomBattle
var _team_parts := {}   # team -> {"rows": VBoxContainer, "army": HFlowContainer, "totals": Label}
var _message: Label
var _item_popup: PopupPanel
var _asc_popup: PopupPanel
var _asc_filter: LineEdit
var _asc_list: ItemList
var _asc_entries: Array = []   # {"ascension", "label"} for every Ascension in the game
var _asc_shown: Array = []     # the entries in _asc_list, in order
var _target := [1, -1]         # [team, unit index or -1 for the army] the open popup adds to


func _init(p_battle: RandomBattle) -> void:
	battle = p_battle


static func frame_style(margin: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = LineupPanel.FRAME_COLOR
	style.border_color = LineupPanel.BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(margin)
	return style


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", frame_style())
	theme = Theme.new()
	theme.default_font_size = FONT_SIZE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_top = -RosterStrip.HEIGHT / 2 - 20   # centred in the space above the strip
	offset_bottom = offset_top
	_build()
	_build_popups()
	refresh()


func _build() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)

	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := Label.new()
	title.text = "Setup"
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	_button(title_row, "Close", hide)

	var teams_row := HBoxContainer.new()
	teams_row.add_theme_constant_override("separation", 10)
	column.add_child(teams_row)
	teams_row.add_child(_team_column(2))
	teams_row.add_child(VSeparator.new())
	teams_row.add_child(_team_column(1))

	column.add_child(HSeparator.new())
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 10)
	column.add_child(options)
	_button(options, "Generate both", func(): battle.generate([1, 2]))
	var group := ButtonGroup.new()
	for mixed in [false, true]:
		var toggle := Button.new()
		toggle.text = "Mixed" if mixed else "Faction boards"
		toggle.toggle_mode = true
		toggle.button_group = group
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.button_pressed = RandomBattle.settings["faction_boards"] != mixed
		toggle.toggled.connect(func(on): if on: RandomBattle.settings["faction_boards"] = not mixed)
		options.add_child(toggle)
	_spin(options, "Max team", 1, 16, RandomBattle.settings["max_team"], func(v): RandomBattle.settings["max_team"] = int(v))
	_check(options, "Duplicates", "duplicates", "A random team may have more than one of a unit.")
	_check(options, "Require frontline", "frontline", "Every random team has at least one front-liner.")

	var options_2 := HBoxContainer.new()
	options_2.add_theme_constant_override("separation", 10)
	column.add_child(options_2)
	var seed_box := _spin(options_2, "Seed", 0, 2147483647, RandomBattle.settings["seed"], func(v): RandomBattle.settings["seed"] = int(v))
	seed_box.custom_minimum_size.x = 110
	seed_box.tooltip_text = "0 rolls a new seed each Generate. The last one is on the lineup panel."
	_check(options_2, "Random Ascensions", "random_ascensions",
			"Generate also rolls each team's Ascensions: one Encounter per 10 Aura after the first (at most 8), picked at random from real offers.")
	_check(options_2, "Ignore rules", "ignore_rules",
			"Hand edits skip the Keepsake slot limit, the no-duplicates rule, Ascension requirements and max team size.",
			func(_on): refresh())

	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(400, 0)
	column.add_child(_message)


func _team_column(team: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(500, 0)
	column.add_theme_constant_override("separation", 4)

	var header := HBoxContainer.new()
	column.add_child(header)
	var name_label := Label.new()
	name_label.text = "Team %d" % team
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", DamageTracker.TEAM_COLORS.get(team, Color.WHITE))
	header.add_child(name_label)
	var totals := Label.new()
	totals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	totals.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(totals)

	var ranges := HBoxContainer.new()
	ranges.add_theme_constant_override("separation", 4)
	column.add_child(ranges)
	for key in ["aura", "reserve"]:
		_range(ranges, key.capitalize(), team, key)
	var factions := OptionButton.new()
	factions.focus_mode = Control.FOCUS_NONE
	factions.add_item("Random")
	var names := battle.factions()
	for faction in names:
		factions.add_item(faction)
	factions.selected = names.find(RandomBattle.settings["faction"][team]) + 1
	factions.tooltip_text = "With Faction boards on, the faction this team's random units come from."
	factions.item_selected.connect(func(i): RandomBattle.settings["faction"][team] = "" if i == 0 else names[i - 1])
	ranges.add_child(factions)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	scroll.add_child(rows)

	var army_row := HBoxContainer.new()
	column.add_child(army_row)
	var army_label := Label.new()
	army_label.text = "Army Ascensions:"
	army_row.add_child(army_label)
	var army := HFlowContainer.new()
	army.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	army_row.add_child(army)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	column.add_child(buttons)
	_button(buttons, "Generate team %d" % team, func(): battle.generate([team]))
	var clear := _button(buttons, "Clear team %d" % team, func(): battle.clear_team(team))
	clear.tooltip_text = "Removes every unit that isn't locked, and the army's Ascensions."
	var hint := Label.new()
	hint.text = "Locked units stay when you Generate."
	hint.add_theme_color_override("font_color", LineupPanel.ITEM_COLOR)
	buttons.add_child(hint)

	_team_parts[team] = {"rows": rows, "army": army, "totals": totals}
	return column


## "Aura [10] – [90]": the team's range for `key` ("aura" or "reserve").
func _range(parent: Control, text: String, team: int, key: String) -> void:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	var spins := []
	for end in 2:
		var value: Vector2i = RandomBattle.settings[key][team]
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 300
		spin.value = value.x if end == 0 else value.y
		spin.custom_minimum_size.x = 62
		spin.get_line_edit().add_theme_font_size_override("font_size", FONT_SIZE)
		parent.add_child(spin)
		spins.append(spin)
		if end == 0:
			var dash := Label.new()
			dash.text = "–"
			parent.add_child(dash)
	var apply := func(_v):
		var low := int(spins[0].value)
		var high := int(spins[1].value)
		if high < low:   # keep min <= max: the end being changed pushes the other
			if spins[0].has_focus() or spins[0].get_line_edit().has_focus():
				high = low
			else:
				low = high
			spins[0].set_value_no_signal(low)
			spins[1].set_value_no_signal(high)
		RandomBattle.settings[key][team] = Vector2i(low, high)
	spins[0].value_changed.connect(apply)
	spins[1].value_changed.connect(apply)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _spin(parent: Control, text: String, low: int, high: int, value: int, on_change: Callable) -> SpinBox:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.value = value
	spin.get_line_edit().add_theme_font_size_override("font_size", FONT_SIZE)
	spin.value_changed.connect(on_change)
	parent.add_child(spin)
	return spin


func _check(parent: Control, text: String, key: String, tip: String, also: Callable = Callable()) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.tooltip_text = tip
	box.focus_mode = Control.FOCUS_NONE
	box.button_pressed = RandomBattle.settings[key]
	box.toggled.connect(func(on):
		RandomBattle.settings[key] = on
		if also.is_valid():
			also.call(on))
	parent.add_child(box)
	return box


func set_message(text: String, color := Color.WHITE) -> void:
	if _message != null:
		_message.text = text
		_message.add_theme_color_override("font_color", color)


## Rebuilds both teams' unit rows, army Ascensions and totals from the setup.
func refresh() -> void:
	if _team_parts.is_empty():
		return
	for team in [1, 2]:
		var parts: Dictionary = _team_parts[team]
		parts["totals"].text = "%d units   %d Aura   %d Reserve" % [RandomBattle.teams[team].size(),
				battle.team_aura(team), battle.team_reserve(team)]
		var rows: VBoxContainer = parts["rows"]
		for child in rows.get_children():
			child.queue_free()
		for i in RandomBattle.teams[team].size():
			rows.add_child(_unit_row(team, i))
		if RandomBattle.teams[team].is_empty():
			var empty := Label.new()
			empty.text = "No units. Generate, or drag portraits from the strip below onto this team's half."
			empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty.add_theme_color_override("font_color", LineupPanel.ITEM_COLOR)
			rows.add_child(empty)
		var army: HFlowContainer = parts["army"]
		for child in army.get_children():
			child.queue_free()
		var list: Array = RandomBattle.army_ascensions[team]
		for slot in list.size():
			army.add_child(_chip(list[slot], func(): battle.remove_ascension(team, -1, slot)))
		var add := _button(army, "+", _open_ascensions.bind(team, -1))
		add.tooltip_text = "Give this team an army-wide Ascension."


func _unit_row(team: int, index: int) -> Control:
	var spec: Dictionary = RandomBattle.teams[team][index]
	var data: UnitData = spec["data"]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)

	var lock := CheckBox.new()
	lock.text = "Lock"
	lock.focus_mode = Control.FOCUS_NONE
	lock.button_pressed = spec["locked"]
	lock.tooltip_text = "Locked units stay, with their path, items and Ascensions, when this team is generated or cleared."
	lock.toggled.connect(func(on): battle.set_locked(team, index, on))
	row.add_child(lock)

	var portrait := TextureRect.new()
	portrait.texture = data.sprite
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = ICON
	row.add_child(portrait)
	var name_label := Label.new()
	name_label.text = data.get_title()
	name_label.custom_minimum_size.x = 96
	name_label.clip_text = true
	name_label.tooltip_text = "%s, tier %d, %d Aura" % [data.get_title(), data.tier, RandomBattle.spec_aura(spec)]
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)

	var paths := OptionButton.new()
	paths.focus_mode = Control.FOCUS_NONE
	paths.custom_minimum_size.x = 64
	paths.tooltip_text = "Upgrade path"
	var all_paths: Array = []
	for level in RandomTeams.paths_by_level(data):
		for path in level:
			all_paths.append(path)
			paths.add_item(RandomTeams.path_label(path))
			if path == spec["path"]:
				paths.selected = paths.item_count - 1
	paths.item_selected.connect(func(i): battle.set_path(team, index, all_paths[i]))
	row.add_child(paths)

	var items: Array = spec["items"]
	for slot in items.size():
		var item: Keepsake = items[slot]
		var icon := Button.new()
		icon.icon = item.get_icon()
		icon.expand_icon = true
		icon.custom_minimum_size = ICON
		icon.focus_mode = Control.FOCUS_NONE
		icon.tooltip_text = ItemToolbox.describe(item) + "\n(click to remove)"
		icon.pressed.connect(func(): battle.remove_item(team, index, slot))
		row.add_child(icon)
	var add_item := _button(row, "+ Item", _open_items.bind(team, index))
	add_item.tooltip_text = "Give this unit a Keepsake or Shard."
	var add_asc := _button(row, "+ Asc", _open_ascensions.bind(team, index))
	add_asc.tooltip_text = "Give this unit a chosen-unit Ascension."
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var remove := _button(row, "×", func(): battle.remove_unit(team, index))
	remove.tooltip_text = "Remove this unit."

	var owned: Array = spec["ascensions"]
	if not owned.is_empty():
		var chips := HFlowContainer.new()
		var indent := Control.new()
		indent.custom_minimum_size.x = 28
		chips.add_child(indent)
		for slot in owned.size():
			chips.add_child(_chip(owned[slot], func(): battle.remove_ascension(team, index, slot)))
		box.add_child(chips)
	return box


## A small button naming an Ascension; clicking it takes the Ascension away.
func _chip(ascension: Ascension, remove: Callable) -> Button:
	var chip := Button.new()
	chip.text = "%s (%s)" % [ascension.get_display_name(), ascension.tier_text(true)]
	chip.flat = true
	chip.focus_mode = Control.FOCUS_NONE
	chip.add_theme_color_override("font_color", CHIP_COLOR)
	chip.tooltip_text = "Click to remove."
	chip.pressed.connect(remove)
	return chip


# ---------- Popups ----------

func _build_popups() -> void:
	_item_popup = PopupPanel.new()
	_item_popup.theme = theme
	_item_popup.add_theme_stylebox_override("panel", frame_style(6))
	add_child(_item_popup)
	var grid := GridContainer.new()
	grid.columns = ITEM_COLUMNS
	_item_popup.add_child(grid)
	var items: Array = battle.item_pools["shards"] + battle.item_pools["keepsakes"]
	items.sort_custom(ItemToolbox._item_order)
	for item in items:
		var button := Button.new()
		button.icon = item.get_icon()
		button.expand_icon = true
		button.custom_minimum_size = Vector2(28, 28)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = ItemToolbox.describe(item)
		button.pressed.connect(_on_item_chosen.bind(item))
		grid.add_child(button)

	_asc_popup = PopupPanel.new()
	_asc_popup.theme = theme
	_asc_popup.add_theme_stylebox_override("panel", frame_style(6))
	add_child(_asc_popup)
	var column := VBoxContainer.new()
	_asc_popup.add_child(column)
	_asc_filter = LineEdit.new()
	_asc_filter.placeholder_text = "Filter by name or faction"
	_asc_filter.text_changed.connect(func(_t): _fill_ascensions())
	column.add_child(_asc_filter)
	_asc_list = ItemList.new()
	_asc_list.custom_minimum_size = Vector2(420, 320)
	_asc_list.item_clicked.connect(func(i, _pos, _button): _on_ascension_chosen(i))
	column.add_child(_asc_list)
	for faction in [""] + Array(MatchRules.factions()):
		for ascension in MatchRules.ascension_pool(faction):
			var faction_text: String = "Neutral" if faction == "" else faction
			if ascension.has_quests():   # Glorious Quest: each quest is given on its own
				for quest in ascension.quests:
					if quest != null:
						_asc_entries.append({"ascension": quest, "label": "%s %s · %s: %s" % [faction_text,
								ascension.tier_text(true), ascension.get_display_name(), quest.get_display_name()]})
				continue
			_asc_entries.append({"ascension": ascension, "label": "%s %s · %s" % [faction_text,
					ascension.tier_text(true), ascension.get_display_name()]})


func _open_items(team: int, index: int) -> void:
	_target = [team, index]
	_item_popup.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i.ZERO))


func _on_item_chosen(item: Keepsake) -> void:
	_item_popup.hide()
	var why := battle.add_item(_target[0], _target[1], item)
	set_message(why, Color(1.0, 0.55, 0.5))


func _open_ascensions(team: int, index: int) -> void:
	_target = [team, index]
	_fill_ascensions()
	_asc_popup.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i.ZERO))
	_asc_filter.grab_focus()


## Lists the Ascensions that fit the popup's target: chosen-unit ones for a unit, army-wide
## ones for the army (any with Ignore rules), those it can't take greyed out with the reason.
func _fill_ascensions() -> void:
	_asc_list.clear()
	_asc_shown.clear()
	var for_unit: bool = _target[1] >= 0
	var filter := _asc_filter.text.strip_edges().to_lower()
	for entry in _asc_entries:
		var ascension: Ascension = entry["ascension"]
		if battle.rules() and ascension.is_chosen() != for_unit:
			continue
		if filter != "" and not entry["label"].to_lower().contains(filter):
			continue
		var index := _asc_list.add_item(entry["label"])
		var why := battle.ascension_refusal(_target[0], _target[1], ascension)
		if why != "":
			_asc_list.set_item_disabled(index, true)
			_asc_list.set_item_tooltip(index, why)
		_asc_shown.append(entry)


func _on_ascension_chosen(index: int) -> void:
	if _asc_list.is_item_disabled(index):
		return
	_asc_popup.hide()
	var why := battle.add_ascension(_target[0], _target[1], _asc_shown[index]["ascension"])
	set_message(why, Color(1.0, 0.55, 0.5))
