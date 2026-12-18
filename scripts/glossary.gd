class_name Glossary
extends Control
## The glossary: a window over the main menu (which stays put, shaded behind it) covering
## most of the screen. The Factions tab: every faction stacked top to bottom (scrolling), each in a panel in its board-border
## colour, its pillar badges beside its name, and its units in rows by tier (sprite, name and
## the unit's pillar badges, faded for those only an upgrade brings). Built from the same rosters
## the shop uses, so new units show up on their own. More information is meant to be added
## later. Close it with Close, Escape, or a click on the shade around it.
## Hovering a unit lights a bar in its faction's colour under its portrait; clicking it opens
## a details panel on the right (base stats, passive, Gambit and every upgrade), and the
## faction lists shrink to make room.
## A third tab, Ascensions, has a button per pool (Neutral, then each faction) and that
## pool's Ascensions as cards by tier (a family version in each tier it's offered at), hero
## Ascensions last with their unit's portrait; clicking one shows it in the details panel.
## A second tab, Keepsakes, has a row per Shard: the Shard, then the Keepsake it makes with
## each Shard (icons only, names in tooltips). Clicking one shows its recipe, stats, effect
## and Empowers in the same details panel.

const SHADE := Color(0, 0, 0, 0.6)
const WINDOW_COLOR := Color(0.09, 0.09, 0.11, 0.98)
const WINDOW_BORDER := Color(0.38, 0.38, 0.44)
## Share of the screen left around the window on each side (0.05 = 5%).
const WINDOW_INSET := 0.05
const PANEL_COLOR := Color(0.12, 0.12, 0.15)
const OTHER_FACTION_COLOR := Color(0.7, 0.7, 0.76)   # a faction with no border colour yet
const TIER_COLOR := Color(0.6, 0.6, 0.68)
const NAME_COLOR := Color(0.85, 0.85, 0.9)
const SPRITE_SIZE := 56
const TILE_WIDTH := 84
## Tile sizes while the details panel is open, so everything fits beside it.
const COMPACT_SPRITE_SIZE := 30
const COMPACT_TILE_WIDTH := 52
const GLOW_HEIGHT := 4.0
## How visible a unit's badge is for a pillar only an upgrade brings (on its portrait).
const UPGRADE_BADGE_ALPHA := 0.4
## The details panel is at least this wide and takes whatever room the lists leave.
const DETAIL_WIDTH := 360.0
## Text size on a unit's page, small enough that a wordy unit fits without scrolling.
const UNIT_PAGE_FONT := 12
## The stat grid beside the unit's name.
const UNIT_STATS_FONT := 11
## Range, Charge and Regen in the stat grid (they have no stat colour or icon).
const STAT_PLAIN_COLOR := "b8b8c4"
const LABEL_COLOR := "9a9aa8"

var _factions_box: VBoxContainer
var _factions_scroll: ScrollContainer
var _detail: PanelContainer
var _detail_text: RichTextLabel
var _detail_picture: TextureRect
## A unit's page (outside Balance mode), laid out to fit without scrolling: name beside the
## picture, a stat grid, Passive and Gambit, then Path A and Path B side by side.
var _unit_header: VBoxContainer
var _detail_heading: RichTextLabel
## The faction and tier line, with a chip per faction pillar the unit touches (see Pillars).
var _unit_tagline: HBoxContainer
var _unit_faction: Label
var _unit_classes: HBoxContainer   # the class chips (UnitClass), under the faction and tier
var _unit_chips: HFlowContainer   # wraps onto more lines when the chips don't fit
var _unit_view: VBoxContainer
var _unit_stats: RichTextLabel
var _unit_abilities: RichTextLabel
var _unit_paths: HBoxContainer
var _selected: UnitData = null
## The Keepsakes tab: a row per Shard (the Shard, then every Keepsake it makes).
var _keepsakes_scroll: ScrollContainer
var _selected_keepsake: Keepsake = null
## Every Keepsake tile's hover bar, as [keepsake, bar], so a pick lights all its copies
## (each Keepsake shows in both of its Shards' rows).
var _keepsake_glows: Array = []
var _tab_buttons := {}   # "units" / "keepsakes" / "ascensions" -> Button
## The Ascensions tab: a sub-tab per pool (Neutral and each faction), then that pool's
## Ascensions as cards, by tier (a family version in each tier it's offered at), hero
## Ascensions last.
var _ascensions_panel: HBoxContainer
var _ascension_cards: VBoxContainer
var _ascension_pool := ""   # "" = Neutral, else a faction name
var _tab := "units"
## The balance editor (developer only, see BalanceStore): the details panel's Balance mode
## (numbers become links) and the Balance tab.
var _balance_on := false
var _balance_links: Array = []
var _balance_family: Array = []   # the Ascension family shown in Balance mode, by tier (Remove links index it)
var _balance_button: Button
var _balance_save: Button
var _balance_revert: Button
var _balance_sheet: BalanceSheet
var _dimensions_page: DimensionsPage
var _selected_ascension: Ascension = null
var _ascension_card_styles: Array = []   # [ascension, StyleBoxFlat], to mark the pick
var _family_card_styles: Array = []   # [[its versions], StyleBoxFlat]: family cards, likewise

## Called when the window closes.
var on_back: Callable


func _init(back: Callable = Callable()) -> void:
	on_back = back


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The shade over the whole menu; it also catches clicks, so the menu can't be used
	# while the glossary is open, and a click on it closes the glossary.
	var shade := ColorRect.new()
	shade.color = SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_back())
	add_child(shade)

	var window := PanelContainer.new()
	window.anchor_left = WINDOW_INSET
	window.anchor_top = WINDOW_INSET
	window.anchor_right = 1.0 - WINDOW_INSET
	window.anchor_bottom = 1.0 - WINDOW_INSET
	window.offset_left = 0
	window.offset_top = 0
	window.offset_right = 0
	window.offset_bottom = 0
	window.mouse_filter = Control.MOUSE_FILTER_STOP   # clicks inside don't reach the shade
	var style := StyleBoxFlat.new()
	style.bg_color = WINDOW_COLOR
	style.border_color = WINDOW_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	window.add_theme_stylebox_override("panel", style)
	add_child(window)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	window.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Glossary"
	title.add_theme_font_size_override("font_size", 30)
	header.add_child(title)
	# The tabs, just right of the title.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	header.add_child(gap)
	var tab_group := ButtonGroup.new()
	var tabs := [["units", "Factions"], ["keepsakes", "Keepsakes"], ["ascensions", "Ascensions"], ["dimensions", "Dimensions"]]
	if BalanceStore.enabled():
		tabs.append(["balance", "Balance"])   # running from the project only, never for players
	for tab in tabs:
		var button := Button.new()
		button.text = tab[1]
		button.toggle_mode = true
		button.button_group = tab_group
		button.custom_minimum_size = Vector2(120, 36)
		button.add_theme_font_size_override("font_size", 17)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var key: String = tab[0]
		button.pressed.connect(func(): _show_tab(key))
		header.add_child(button)
		_tab_buttons[key] = button
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(fill)
	_search_box = LineEdit.new()
	_search_box.placeholder_text = "Search"
	_search_box.clear_button_enabled = true
	_search_box.custom_minimum_size = Vector2(SEARCH_WIDTH, 36)
	_search_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_box.add_theme_font_size_override("font_size", 16)
	_search_box.text_changed.connect(func(_text): _run_search())
	header.add_child(_search_box)
	var search_gap := Control.new()
	search_gap.custom_minimum_size = Vector2(12, 0)
	header.add_child(search_gap)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(110, 40)
	close.add_theme_font_size_override("font_size", 17)
	close.pressed.connect(_back)
	header.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_factions_scroll = scroll
	_factions_box = VBoxContainer.new()
	_factions_box.add_theme_constant_override("separation", 16)
	_factions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_factions_box)
	_keepsakes_scroll = ScrollContainer.new()
	_keepsakes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_keepsakes_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keepsakes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_keepsakes_scroll.visible = false
	body.add_child(_keepsakes_scroll)
	_keepsakes_scroll.add_child(_keepsake_panel())
	# Opens on the tab (and Ascension pool) last open, even from an earlier session.
	_tab = GameSettings.glossary_tab()
	if not _tab in ["units", "keepsakes", "ascensions", "dimensions"] and not (_tab == "balance" and BalanceStore.enabled()):
		_tab = "units"
	_ascension_pool = GameSettings.glossary_pool()
	if _ascension_pool != "" and not MatchRules.glossary_factions().has(_ascension_pool):
		_ascension_pool = ""   # a faction that no longer exists
	_ascensions_panel = _build_ascensions_panel()
	_ascensions_panel.visible = false
	body.add_child(_ascensions_panel)
	if BalanceStore.enabled():
		_balance_sheet = BalanceSheet.new()
		_balance_sheet.visible = false
		_balance_sheet.on_change = func(): _refresh_selection()
		body.add_child(_balance_sheet)
	_dimensions_page = DimensionsPage.new()
	_dimensions_page.visible = false
	_dimensions_page.on_change = func(): _refresh_selection()
	body.add_child(_dimensions_page)
	_search_scroll = ScrollContainer.new()
	_search_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_search_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_search_scroll.visible = false
	body.add_child(_search_scroll)
	_search_results = VBoxContainer.new()
	_search_results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_results.add_theme_constant_override("separation", 6)
	_search_scroll.add_child(_search_results)
	_build_detail(body)
	_rebuild_factions()
	_tab_buttons[_tab].set_pressed_no_signal(true)
	_show_tab(_tab)


## Switches between the Factions, Keepsakes and Ascensions tabs (closing the details panel).
func _show_tab(tab: String) -> void:
	if _searching():
		_search_box.text = ""   # a tab button leaves the search
		_search_scroll.visible = false
		if _search_moved_pool:
			_search_moved_pool = false
			_fill_ascension_cards()
	_tab = tab
	GameSettings.set_glossary_view(_tab, _ascension_pool)
	_hide_detail()
	_factions_scroll.visible = tab == "units"
	_keepsakes_scroll.visible = tab == "keepsakes"
	_ascensions_panel.visible = tab == "ascensions"
	_dimensions_page.visible = tab == "dimensions"
	if tab == "dimensions":
		_dimensions_page.refresh()
	if _balance_sheet != null:
		_balance_sheet.visible = tab == "balance"
		if tab == "balance":
			_balance_sheet.refresh()


## (Re)builds the faction panels: full-size tiles, or compact ones while the details panel
## is open.
func _rebuild_factions() -> void:
	# With the details open, the lists take only the room they need and the panel the rest.
	_factions_scroll.size_flags_horizontal = Control.SIZE_FILL if _detail.visible else Control.SIZE_EXPAND_FILL
	for child in _factions_box.get_children():
		_factions_box.remove_child(child)   # now, so the old panels don't count toward the size
		child.queue_free()
	# Compact (details open): tighter panels so every faction fits without scrolling.
	_factions_box.add_theme_constant_override("separation", 8 if _detail.visible else 16)
	for faction in MatchRules.glossary_factions():
		_factions_box.add_child(_faction_panel(faction))


## One faction's panel: its name in its colour, then a row of units for each tier.
func _faction_panel(faction: String) -> Control:
	var compact := _detail.visible
	var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(faction, OTHER_FACTION_COLOR)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6 if compact else 14)
	if compact:
		style.content_margin_left = 12
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2 if compact else 10)
	panel.add_child(box)
	# The name, then the faction's pillar badges beside it (each names itself on hover).
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8 if compact else 12)
	box.add_child(head_row)
	var heading := Label.new()
	heading.text = faction
	heading.add_theme_font_size_override("font_size", 16 if compact else 22)
	heading.add_theme_color_override("font_color", color)
	head_row.add_child(heading)
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", 3)
	badges.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(badges)
	for pillar in Pillars.LIST:
		if pillar["faction"] == faction:
			var badge := _pillar_badge(pillar, false, 18 if compact else 24)
			badge.mouse_filter = Control.MOUSE_FILTER_STOP
			badge.tooltip_text = pillar["name"]
			badges.add_child(badge)
	head_row.add_child(_sort_toggle(compact, _factions_by_pillar, func(by_pillar: bool):
		_factions_by_pillar = by_pillar
		_rebuild_factions()))
	if _factions_by_pillar:
		_add_pillar_rows(box, faction)
		return panel
	var by_tier := {1: [], 2: [], 3: [], 4: []}
	for data in MatchRules.glossary_roster_for(faction):
		if not by_tier.has(data.tier):
			by_tier[data.tier] = []
		by_tier[data.tier].append(data)
	var tiers := by_tier.keys()
	tiers.sort()
	for tier in tiers:
		var units: Array = by_tier[tier]
		units.sort_custom(func(a, b): return a.get_title().to_lower() < b.get_title().to_lower())
		var row := _tier_row(tier, units)
		for i in maxi(SLOTS_PER_TIER - units.size(), 0):   # dashed outlines where units will go
			row.add_child(_empty_tile(color, faction, tier, i))
		box.add_child(row)
	return panel


## Units each faction will have per tier: a tier with fewer shows dashed outlines for the rest.
const SLOTS_PER_TIER := 6


## The Factions tab shows a row per pillar instead of per tier (the toggle in each faction's
## heading; it's shared by every faction and kept while the game runs).
static var _factions_by_pillar := false
## The Ascensions tab groups cards by pillar instead of by tier (the toggle over the cards).
static var _ascensions_by_pillar := false
const SORT_LIT := Color(1.0, 0.82, 0.29)   # the chosen sort's outline and text


## A "Tier | Pillar" toggle: two small buttons, the chosen one outlined. `on_pick` gets true
## for Pillar.
func _sort_toggle(compact: bool, by_pillar: bool, on_pick: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for pillar_side in [false, true]:
		var chosen: bool = pillar_side == by_pillar
		var button := Button.new()
		button.text = "Pillar" if pillar_side else "Tier"
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11 if compact else 13)
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(1, 1, 1, 0.06 if state == "hover" else 0.0)
			style.border_color = SORT_LIT if chosen else Color(0.4, 0.4, 0.46)
			style.set_border_width_all(1)
			style.set_corner_radius_all(4)
			style.content_margin_left = 8
			style.content_margin_right = 8
			style.content_margin_top = 1
			style.content_margin_bottom = 1
			button.add_theme_stylebox_override(state, style)
		for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(color_name, SORT_LIT if chosen else TIER_COLOR)
		if not chosen:
			button.pressed.connect(func(): on_pick.call(pillar_side))
		row.add_child(button)
	return row


## The Factions tab sorted by pillar: a row per `faction` pillar with every unit that touches
## it (by tier, then name; faded if only an upgrade brings it), then the units touching none.
func _add_pillar_rows(box: VBoxContainer, faction: String) -> void:
	var units: Array = MatchRules.glossary_roster_for(faction).duplicate()
	units.sort_custom(func(a, b): return a.tier < b.tier if a.tier != b.tier else a.get_title().to_lower() < b.get_title().to_lower())
	var touched := {}
	for pillar in Pillars.LIST:
		if pillar["faction"] != faction:
			continue
		var members: Array = []
		for data in units:
			var own := Pillars.of_unit(data).has(pillar)
			if own or Pillars.of_upgrades(data).has(pillar):
				members.append([data, not own])
				touched[data] = true
		box.add_child(_pillar_row(pillar, members))
	var rest: Array = units.filter(func(d): return not touched.has(d)).map(func(d): return [d, false])
	if not rest.is_empty():
		box.add_child(_pillar_row({}, rest))


## A pillar's badge and name (`pillar` {} = "No pillar"), then its units ([UnitData, faded?]).
func _pillar_row(pillar: Dictionary, members: Array) -> Control:
	var compact := _detail.visible
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4 if compact else 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	head.custom_minimum_size = Vector2(26 if compact else 128, 0)
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.tooltip_text = pillar.get("name", "No pillar")
	row.add_child(head)
	if not pillar.is_empty():
		head.add_child(_pillar_badge(pillar, false, 18 if compact else 22))
	if not compact or pillar.is_empty():
		var label := Label.new()
		label.text = pillar.get("name", "None" if compact else "No pillar")
		label.add_theme_color_override("font_color", pillar.get("color", TIER_COLOR))
		label.add_theme_font_size_override("font_size", 11 if compact else 14)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(0 if compact else 100, 0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(label)
	if members.is_empty():
		var none := Label.new()
		none.text = "No units yet"
		none.add_theme_color_override("font_color", Color(TIER_COLOR, 0.6))
		none.add_theme_font_size_override("font_size", 11 if compact else 13)
		row.add_child(none)
	var flow := HFlowContainer.new()   # many units wrap onto more lines
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 4 if compact else 6)
	row.add_child(flow)
	for member in members:
		var tile := _unit_tile(member[0])
		if member[1]:
			tile.modulate.a = UPGRADE_ONLY_ALPHA
		flow.add_child(tile)
	return row


## How visible a unit is in a pillar's row when only an upgrade brings it that pillar.
const UPGRADE_ONLY_ALPHA := 0.5


## A dashed outline the size of a portrait, in the faction's colour, with the same room under
## it as a unit tile (glow bar, name, badges) so the rows line up. It shows the user's note for
## the slot (see SlotNotes) inside it, the whole note on hover; clicking it edits the note.
func _empty_tile(color: Color, faction: String, tier: int, index: int) -> Control:
	var compact := _detail.visible
	var note := SlotNotes.get_note(faction, tier, index)
	var tile := VBoxContainer.new()
	tile.custom_minimum_size = Vector2(COMPACT_TILE_WIDTH if compact else TILE_WIDTH, 0)
	tile.add_theme_constant_override("separation", 1 if compact else 2)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.tooltip_text = note
	tile.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_edit_slot_note(faction, tier, index, color))
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(holder)
	var size_px := COMPACT_SPRITE_SIZE if compact else SPRITE_SIZE
	var slot := DashedSlot.new()
	slot.color = Color(color, 0.75 if note != "" else 0.45)
	slot.custom_minimum_size = Vector2(size_px, size_px)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(slot)
	if note != "":
		var text := Label.new()
		text.text = note
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var inset := 2 if compact else 3
		text.offset_left = inset
		text.offset_top = inset
		text.offset_right = -inset
		text.offset_bottom = -inset
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", 7 if compact else 10)
		text.add_theme_constant_override("line_spacing", -2)
		text.add_theme_color_override("font_color", color.lightened(0.45))
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(text)
	var glow := Control.new()
	glow.custom_minimum_size = Vector2(0, 3.0 if compact else GLOW_HEIGHT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(glow)
	var name_room := Label.new()
	name_room.text = " "
	name_room.add_theme_font_size_override("font_size", 10 if compact else 13)
	name_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(name_room)
	var badges := Control.new()
	badges.custom_minimum_size = Vector2(0, 10 if compact else 13)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(badges)
	return tile


## The note editor open over the glossary, or null.
var _note_editor: Control


## Opens a box over the glossary to write the note for `faction`'s tier `tier`, empty slot
## `index`: Save keeps it (in the project, see SlotNotes), Clear deletes it, Cancel or Escape
## closes the box.
func _edit_slot_note(faction: String, tier: int, index: int, color: Color) -> void:
	_close_note_editor()
	var shade := ColorRect.new()   # catches clicks outside the box (they cancel)
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_close_note_editor())
	add_child(shade)
	_note_editor = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	box.add_theme_stylebox_override("panel", style)
	center.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	box.add_child(column)
	var heading := Label.new()
	heading.text = "%s · T%d · empty slot %d" % [faction, tier, index + 1]
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", color.lightened(0.15))
	column.add_child(heading)
	var field := TextEdit.new()
	field.text = SlotNotes.get_note(faction, tier, index)
	field.placeholder_text = "Plans for this unit"
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.custom_minimum_size = Vector2(380, 120)
	column.add_child(field)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var save_note := func(text: String):
		SlotNotes.set_note(faction, tier, index, text)
		_close_note_editor()
		_rebuild_factions()
	for spec in [["Clear", func(): save_note.call("")], ["Cancel", _close_note_editor],
			["Save", func(): save_note.call(field.text)]]:
		var button := Button.new()
		button.text = spec[0]
		button.custom_minimum_size = Vector2(76, 0)
		button.pressed.connect(spec[1])
		buttons.add_child(button)
	field.grab_focus.call_deferred()
	field.set_caret_line.call_deferred(field.get_line_count() - 1)
	field.set_caret_column.call_deferred(field.get_line(field.get_line_count() - 1).length())


func _close_note_editor() -> void:
	if is_instance_valid(_note_editor):
		_note_editor.queue_free()
	_note_editor = null


## An empty portrait slot: a dashed rounded outline.
class DashedSlot extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], color, 1.0, 4.0)


## "T1" and that tier's units, each as its sprite over its name.
func _tier_row(tier: int, units: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4 if _detail.visible else 6)
	var label := Label.new()
	label.text = "T%d" % tier
	label.custom_minimum_size = Vector2(26 if _detail.visible else 32, 0)
	label.add_theme_color_override("font_color", TIER_COLOR)
	label.add_theme_font_size_override("font_size", 15 if _detail.visible else 16)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for data in units:
		row.add_child(_unit_tile(data))
	return row


## A unit's portrait and name. Hovering it lights a bar in its faction's colour under the
## portrait (it stays lit while the unit is shown in the details panel); clicking it shows
## the unit's details.
func _unit_tile(data: UnitData) -> Control:
	var compact := _detail.visible   # compact tiles while the details panel is open
	var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(MatchRules.faction_of(data), OTHER_FACTION_COLOR)
	var tile := VBoxContainer.new()
	tile.custom_minimum_size = Vector2(COMPACT_TILE_WIDTH if compact else TILE_WIDTH, 0)
	tile.add_theme_constant_override("separation", 1 if compact else 2)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.tooltip_text = ""
	var picture := TextureRect.new()
	picture.texture = data.sprite
	var size_px := COMPACT_SPRITE_SIZE if compact else SPRITE_SIZE
	picture.custom_minimum_size = Vector2(size_px, size_px)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # crisp pixel art
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(picture)
	picture.add_child(_sprite_halo(data.sprite, color, size_px))
	_add_placeholder(picture, data)
	var glow := ColorRect.new()
	glow.color = color
	glow.custom_minimum_size = Vector2(0, 3.0 if compact else GLOW_HEIGHT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.modulate.a = 1.0 if data == _selected else 0.0
	tile.add_child(glow)
	var name_label := Label.new()
	name_label.text = data.get_title()
	FactionFont.apply(name_label, MatchRules.faction_of(data))   # its faction's font
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", NAME_COLOR)
	name_label.add_theme_font_size_override("font_size", 10 if compact else 13)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # long names end in "…" in compact tiles
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(name_label)
	# Its pillar badges under the name: those it has from the start, then (faded) those only
	# an upgrade brings.
	var badges := HBoxContainer.new()
	badges.alignment = BoxContainer.ALIGNMENT_CENTER
	badges.add_theme_constant_override("separation", 1)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_px := 10 if compact else 13
	badges.custom_minimum_size = Vector2(0, badge_px)   # the same height with or without badges
	for pillar in Pillars.of_unit(data):
		badges.add_child(_pillar_badge(pillar, false, badge_px))
	for pillar in Pillars.of_upgrades(data):
		var faded := _pillar_badge(pillar, false, badge_px)
		faded.modulate.a = UPGRADE_BADGE_ALPHA
		badges.add_child(faded)
	tile.add_child(badges)
	tile.mouse_entered.connect(func(): glow.modulate.a = 1.0)
	tile.mouse_exited.connect(func(): glow.modulate.a = 1.0 if data == _selected else 0.0)
	tile.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_show_detail(data))
	return tile


## A faint glow of the unit's faction colour hugging its sprite's outline.
const HALO_GROW := 1.4        # the halo's rect is this much bigger than the sprite's
const HALO_ALPHA := 0.55
const HALO_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float grow = 1.3;
uniform float radius = 8.0;   // in the sprite's own pixels

void fragment() {
	vec2 uv = (UV - 0.5) * grow + 0.5;
	float total = 0.0;
	float count = 0.0;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * 0.392699;
		for (int r = 1; r <= 3; r++) {
			vec2 at = uv + vec2(cos(angle), sin(angle)) * radius * float(r) / 3.0 * TEXTURE_PIXEL_SIZE;
			float inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
			total += texture(TEXTURE, clamp(at, 0.0, 1.0)).a * inside * (1.0 - float(r - 1) * 0.25);
			count += 1.0;
		}
	}
	COLOR = vec4(tint.rgb, tint.a * clamp(total / count * 2.0, 0.0, 1.0));
}
"""
static var _halo_shader: Shader


func _sprite_halo(texture: Texture2D, color: Color, size_px: float) -> Control:
	if _halo_shader == null:
		_halo_shader = Shader.new()
		_halo_shader.code = HALO_SHADER
	var halo := TextureRect.new()
	halo.texture = texture
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.show_behind_parent = true   # behind the sprite
	var material := ShaderMaterial.new()
	material.shader = _halo_shader
	material.set_shader_parameter("tint", Color(color, HALO_ALPHA))
	material.set_shader_parameter("grow", HALO_GROW)
	halo.material = material
	var margin := size_px * (HALO_GROW - 1.0) / 2.0
	halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	halo.offset_left = -margin
	halo.offset_top = -margin
	halo.offset_right = margin
	halo.offset_bottom = margin
	return halo


# ---------- The Keepsakes tab ----------

const KEEPSAKE_ICON_SIZE := 40
const SHARD_LABEL_WIDTH := 120
## The hover bar under a Keepsake's icon (lit while it's shown in the details panel).
const KEEPSAKE_GLOW := Color(0.85, 0.85, 0.9)


## A panel with a row per Shard: the Shard's icon and name, then the Keepsake it makes with
## each Shard (every Shard in the same order, so the rows line up as columns).
func _keepsake_panel() -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = WINDOW_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var shard_of := {}
	for shard in MatchRules.shards():
		shard_of[(shard as Keepsake).first_shard] = shard
	var kinds: Array = Shard.Kind.values()
	for kind in kinds:
		if not shard_of.has(kind):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		rows.add_child(row)
		row.add_child(_keepsake_tile(shard_of[kind]))
		var name_label := Label.new()
		name_label.text = Shard.NAMES[kind]
		name_label.custom_minimum_size = Vector2(SHARD_LABEL_WIDTH, 0)
		name_label.add_theme_color_override("font_color", Keyphrases.color_of(kind))
		name_label.add_theme_font_size_override("font_size", 16)
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_label)
		for other in kinds:
			var made := MatchRules.combine_result(shard_of[kind], shard_of.get(other))
			if made != null:
				row.add_child(_keepsake_tile(made))
	return panel


## A Keepsake's (or Shard's) icon. Hovering it lights a bar under it; clicking it shows the
## Keepsake in the details panel. Its name is in the tooltip.
func _keepsake_tile(keepsake: Keepsake) -> Control:
	var tile := VBoxContainer.new()
	tile.add_theme_constant_override("separation", 3)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.tooltip_text = keepsake.get_display_name()
	var picture := TextureRect.new()
	picture.texture = keepsake.get_icon()
	picture.custom_minimum_size = Vector2(KEEPSAKE_ICON_SIZE, KEEPSAKE_ICON_SIZE)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(picture)
	var glow := ColorRect.new()
	glow.color = KEEPSAKE_GLOW
	glow.custom_minimum_size = Vector2(0, GLOW_HEIGHT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.modulate.a = 0.0
	tile.add_child(glow)
	_keepsake_glows.append([keepsake, glow])
	tile.mouse_entered.connect(func(): glow.modulate.a = 1.0)
	tile.mouse_exited.connect(func(): glow.modulate.a = 1.0 if keepsake == _selected_keepsake else 0.0)
	tile.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_show_keepsake(keepsake))
	return tile


func _show_keepsake(keepsake: Keepsake) -> void:
	_selected_keepsake = keepsake
	_selected_ascension = null   # one pick at a time (the details panel shows the last)
	_selected = null
	_detail_picture.visible = true
	_detail_picture.texture = keepsake.get_icon()
	_use_unit_view(false)
	_detail_text.text = describe_keepsake(keepsake)
	Keyphrases.style_label(_detail_text, 14)
	_detail.visible = true
	if _factions_scroll.visible:
		_rebuild_factions()   # compact tiles beside the panel
	_light_keepsakes()
	_apply_balance_view()


## Lights the bar under every copy of the picked Keepsake, and only those.
func _light_keepsakes() -> void:
	for pair in _keepsake_glows:
		(pair[1] as ColorRect).modulate.a = 1.0 if pair[0] == _selected_keepsake else 0.0


## What the details panel shows about a Keepsake or Shard, as BBCode: its name, its recipe
## (a Keepsake's two Shards), then its stats, effect and each Empower (the same text as
## the in-match popups).
static func describe_keepsake(keepsake: Keepsake) -> String:
	var lines := PackedStringArray()
	lines.append("[font_size=24]%s[/font_size]" % keepsake.get_display_name())
	if keepsake.is_shard:
		lines.append("[color=#%s]Shard[/color]" % LABEL_COLOR)
	else:
		lines.append("[color=#%s]Keepsake · %s + %s[/color]" % [LABEL_COLOR, Shard.NAMES[keepsake.first_shard], Shard.NAMES[keepsake.second_shard]])
	lines.append("")
	# describe_rich starts with the name, already shown above.
	var rich := ItemToolbox.describe_rich(keepsake)
	var cut := rich.find("\n")
	lines.append(rich.substr(cut + 1) if cut >= 0 else "")
	return "\n".join(lines)


# ---------- The Ascensions tab ----------

const ASCENSION_CARD_WIDTH := 150.0   # the least a card shrinks to (cards share each row's width)
const ASCENSION_COLUMNS := 4
const ASCENSION_COLUMNS_BESIDE_DETAIL := 2   # with the details panel open beside them


func _ascension_columns() -> int:
	return ASCENSION_COLUMNS_BESIDE_DETAIL if _detail != null and _detail.visible else ASCENSION_COLUMNS
const ASCENSION_CARD_COLOR := Color(0.16, 0.16, 0.2)
const ASCENSION_CARD_BORDER := Color(0.3, 0.3, 0.36)
const ASCENSION_PICKED := Color(1.0, 0.82, 0.29)   # the picked card's border
const HERO_PORTRAIT := 28
const NEUTRAL_COLOR := Color(0.75, 0.75, 0.8)


## The tab: a sidebar on the left (each pool, its groups, and a chip per tier to jump to;
## see _build_ascension_sidebar), then the chosen pool's cards, scrolling.
func _build_ascensions_panel() -> HBoxContainer:
	var panel := HBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 12)
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(side_scroll)
	_ascension_sidebar = VBoxContainer.new()
	_ascension_sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ascension_sidebar.add_theme_constant_override("separation", 2)
	side_scroll.add_child(_ascension_sidebar)
	panel.add_child(VSeparator.new())
	# The cards' column: the pool's name and the Tier | Pillar toggle (staying put), then the
	# cards, scrolling.
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	_ascension_header = HBoxContainer.new()
	_ascension_header.add_theme_constant_override("separation", 12)
	column.add_child(_ascension_header)
	_ascension_scroll = ScrollContainer.new()
	_ascension_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ascension_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ascension_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ascension_scroll.get_v_scroll_bar().value_changed.connect(func(_v): _light_sidebar())
	column.add_child(_ascension_scroll)
	_ascension_cards = VBoxContainer.new()
	_ascension_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ascension_cards.add_theme_constant_override("separation", 6)
	_ascension_scroll.add_child(_ascension_cards)
	_build_ascension_sidebar()
	_fill_ascension_cards()
	return panel


const SIDEBAR_WIDTH := 150.0
const SIDEBAR_LIT := Color(1.0, 0.82, 0.29)   # the group you're looking at

var _ascension_sidebar: VBoxContainer
var _ascension_scroll: ScrollContainer
var _ascension_header: HBoxContainer   # the pool's name and the Tier | Pillar toggle
## Where each section starts in the cards: "group|tier" -> its heading (tier 0 = the group's
## own heading), for the sidebar's jumps and its highlight.
var _ascension_anchors := {}
## The sidebar's group names: "pool|group" -> [button, its normal colour].
var _sidebar_groups := {}


## How a pool's cards are laid out: [[group name, shows a heading?, [[tier, [Ascensions]], ...]], ...].
## Neutral: Stats, Keepsake Buffs, Other; a faction: its own (no heading), then Hero.
## The cards and the sidebar both follow it.
func _ascension_layout(pool: String) -> Array:
	var heroes: Array = []
	var general: Array = []
	for ascension in MatchRules.ascension_pool(pool):
		if not ascension.affected_units.is_empty():
			heroes.append(ascension)
		else:
			general.append(ascension)
	var by_name := func(a, b): return a.get_display_name().to_lower() < b.get_display_name().to_lower()
	var layout: Array = []
	if pool == "":
		for category in NEUTRAL_CATEGORIES:
			var members := general.filter(func(x): return neutral_category(x) == category)
			if not members.is_empty():
				layout.append([category, true, _by_tier(members, by_name)])
	elif not general.is_empty():
		layout.append(["Ascensions", false, _by_tier(general, by_name)])
	if not heroes.is_empty():
		# A section per unit tier, each by the hero's name, then the Ascension's. A duo shows
		# under each of its units (as [Ascension, that unit]), keeping its own tier's look.
		var entries: Array = []
		for ascension in heroes:
			for data in ascension.affected_units:
				if data != null:
					entries.append([ascension, data])
		var by_hero := func(a, b):
			var ha: String = a[1].get_title().to_lower()
			var hb: String = b[1].get_title().to_lower()
			return ha < hb if ha != hb else by_name.call(a[0], b[0])
		var tiers: Array = []
		for tier in [1, 2, 3, 4]:
			var members := entries.filter(func(x): return x[1].tier == tier)
			if not members.is_empty():
				members.sort_custom(by_hero)
				tiers.append([tier, members])
		layout.append(["Hero", true, tiers])
	if _ascensions_by_pillar:
		for group in layout:
			group[2] = _regroup_by_pillar(group[2], pool)
	return layout


## A group's [[tier, entries], ...] as [[pillar, entries], ...] instead: a section per pillar
## its Ascensions touch (Pillars.of_ascension, in Pillars.LIST order; one touching several is
## in each; a faction pool shows every one of its pillars, even one with none yet),
## then {} for those touching none. Each section keeps the tier order (an Ascension
## offered in several tiers shows once, at its first).
static func _regroup_by_pillar(by_tier: Array, pool: String) -> Array:
	var ordered: Array = []
	var seen := {}
	for section in by_tier:
		for entry in section[1]:
			var key = [entry[0], entry[1]] if entry is Array else entry   # a hero entry per unit
			if not seen.has(key):
				seen[key] = true
				ordered.append(entry)
	ordered = _group_families(ordered)
	var result: Array = []
	var touched := {}
	for pillar in Pillars.LIST:
		var members: Array = ordered.filter(func(entry):
			return Pillars.of_ascension(_entry_ascension(entry), pool).has(pillar))
		if not members.is_empty() or (pool != "" and pillar["faction"] == pool):
			result.append([pillar, members])
			for entry in members:
				touched[entry] = true
	var rest: Array = ordered.filter(func(entry): return not touched.has(entry))
	if not rest.is_empty():
		result.append([{}, rest])
	return result


## `entries` with each family's versions (an AscensionFamily's tiers, or a chain linked by
## Empowers) folded into one {"versions": [...by tier], "name": ...} entry, where its first
## version was. Hero entries and Glorious Quest's quests stay as they are.
static func _group_families(entries: Array) -> Array:
	var groups := {}   # family root -> its versions
	for entry in entries:
		if entry is Ascension and entry.quest_of == null:
			var root = entry.family_root()
			if not groups.has(root):
				groups[root] = []
			groups[root].append(entry)
	var result: Array = []
	var placed := {}
	for entry in entries:
		if not (entry is Ascension and entry.quest_of == null):
			result.append(entry)
			continue
		var root = entry.family_root()
		var versions: Array = groups[root]
		if versions.size() < 2:
			result.append(entry)
		elif not placed.has(root):
			placed[root] = true
			versions.sort_custom(func(a, b): return AscensionTierLook.tier_of(a) < AscensionTierLook.tier_of(b))
			var name: String = root.family_name if root is AscensionFamily else versions[0].get_display_name()
			result.append({"versions": versions, "name": name})
	return result


## The Ascension a card entry is about: the Ascension itself, a hero entry's [Ascension,
## unit], or a family's first version.
static func _entry_ascension(entry) -> Ascension:
	if entry is Array:
		return entry[0]
	if entry is Dictionary:
		return entry["versions"][0]
	return entry


## `list` as [[tier, [Ascensions]], ...]: each tier it has Ascensions in (one offered in
## several tiers is in each), sorted by `order`.
static func _by_tier(list: Array, order: Callable) -> Array:
	var result: Array = []
	for tier in [1, 2, 3, 4]:
		var members := list.filter(func(a): return a.encounter_tiers().has(tier))
		if not members.is_empty():
			members.sort_custom(order)
			result.append([tier, members])
	return result


## The sidebar: each pool's name (click: its cards, from the top), then each group's name
## (click: jump to it) with a chip per tier in that tier's colour (click: jump to that tier).
func _build_ascension_sidebar() -> void:
	_sidebar_groups.clear()
	var keys: Array = [""]
	keys.append_array(Array(MatchRules.glossary_factions()))
	for pool in keys:
		var pool_button := _sidebar_button("Neutral" if pool == "" else pool, 17, _pool_color(pool))
		pool_button.pressed.connect(func(): _jump_to(pool, "", 0))
		if not _ascension_sidebar.get_children().is_empty():
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 8)
			_ascension_sidebar.add_child(gap)
		_ascension_sidebar.add_child(pool_button)
		for group in _ascension_layout(pool):
			var group_name: String = group[0]
			var name_button := _sidebar_button(group_name, 14, NAME_COLOR)
			name_button.pressed.connect(func(): _jump_to(pool, group_name, 0))
			_ascension_sidebar.add_child(name_button)
			_sidebar_groups["%s|%s" % [pool, group_name]] = [name_button, NAME_COLOR]
			var chips := HFlowContainer.new()   # pillar chips can need more than one line
			chips.add_theme_constant_override("h_separation", 3)
			chips.add_theme_constant_override("v_separation", 3)
			_ascension_sidebar.add_child(chips)
			var indent := Control.new()
			indent.custom_minimum_size = Vector2(8, 0)
			chips.add_child(indent)
			for entry in group[2]:
				if entry[0] is Dictionary:   # sorted by pillar: the pillar's badge (or "–" for none)
					chips.add_child(_sidebar_pillar_chip(pool, group_name, entry[0]))
					continue
				var tier: int = entry[0]
				var chip := Button.new()
				chip.text = Ascension.NUMERALS[tier]
				chip.focus_mode = Control.FOCUS_NONE
				chip.custom_minimum_size = Vector2(30, 20)
				chip.add_theme_font_size_override("font_size", 11)
				for state in ["normal", "hover", "pressed"]:
					var style := StyleBoxFlat.new()
					style.bg_color = AscensionTierLook.COLORS[tier].lightened(0.2 if state == "hover" else 0.0)
					style.set_corner_radius_all(3)
					chip.add_theme_stylebox_override(state, style)
				for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
					chip.add_theme_color_override(color_name, AscensionTierLook.CHIP_INK)
				chip.pressed.connect(func(): _jump_to(pool, group_name, tier))
				chips.add_child(chip)


## A sidebar chip for a pillar section (`pillar` {} = No pillar): its badge, or a dash.
## Clicking it jumps to that section.
func _sidebar_pillar_chip(pool: String, group_name: String, pillar: Dictionary) -> Control:
	var chip := Button.new()
	chip.focus_mode = Control.FOCUS_NONE
	chip.flat = true
	chip.custom_minimum_size = Vector2(24, 24)
	chip.tooltip_text = pillar.get("name", "No pillar")
	if pillar.is_empty():
		chip.text = "–"
		chip.add_theme_color_override("font_color", TIER_COLOR)
	else:
		chip.icon = load(Pillars.icon_path(pillar))
		chip.expand_icon = true
		chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.pressed.connect(func(): _jump_to(pool, group_name, pillar))
	return chip


## An anchor's key for a section: a tier (0 = the group's start) or a pillar ({} = none).
static func _section_key(group: String, key: Variant) -> String:
	if key is Dictionary:
		return "%s|p:%s" % [group, key.get("name", "none")]
	return "%s|%d" % [group, key]


func _sidebar_button(text: String, font_size: int, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color.lightened(0.3))
	return button


## Shows `pool`'s cards (if it isn't showing) and scrolls to `group`'s section `key`: a tier
## (0 = the group's start) or, sorted by pillar, a pillar ({} = No pillar). Group "" = the top.
func _jump_to(pool: String, group: String, key: Variant) -> void:
	if pool != _ascension_pool:
		_show_ascension_pool(pool)
		await get_tree().process_frame   # the new cards need laying out before they have places
		await get_tree().process_frame
	var anchor: Control = _ascension_anchors.get(_section_key(group, key)) if group != "" else null
	if anchor == null and group != "":
		anchor = _ascension_anchors.get(_section_key(group, 0))
	_ascension_scroll.scroll_vertical = int(anchor.position.y) if is_instance_valid(anchor) else 0
	_light_sidebar()


## Lights the sidebar's name of the group you're looking at (the last one starting above
## the top of the view).
func _light_sidebar() -> void:
	var top := float(_ascension_scroll.scroll_vertical) + 8.0
	var current := ""
	var best := -INF
	for key in _ascension_anchors:
		var anchor: Control = _ascension_anchors[key]
		if is_instance_valid(anchor) and anchor.position.y <= top and anchor.position.y > best:
			best = anchor.position.y
			current = String(key).get_slice("|", 0)
	if current == "" and not _ascension_anchors.is_empty():
		current = String(_ascension_anchors.keys()[0]).get_slice("|", 0)
	for key in _sidebar_groups:
		var entry: Array = _sidebar_groups[key]
		var lit: bool = key == "%s|%s" % [_ascension_pool, current]
		(entry[0] as Button).add_theme_color_override("font_color", SIDEBAR_LIT if lit else entry[1])


func _pool_color(pool: String) -> Color:
	return NEUTRAL_COLOR if pool == "" else BattleGrid.FACTION_BORDER_COLORS.get(pool, OTHER_FACTION_COLOR)


func _show_ascension_pool(pool: String) -> void:
	_ascension_pool = pool
	GameSettings.set_glossary_view(_tab, _ascension_pool)
	_hide_detail()
	_fill_ascension_cards()
	_ascension_scroll.scroll_vertical = 0


## The chosen pool's cards: a heading and a wrapping row of cards for each tier, then the
## hero Ascensions (a section per tier of the unit they're for, by the hero's name).
func _fill_ascension_cards() -> void:
	for child in _ascension_cards.get_children():
		_ascension_cards.remove_child(child)
		child.queue_free()
	_ascension_card_styles.clear()
	_family_card_styles.clear()
	_ascension_anchors.clear()
	if _ascension_header != null:
		for child in _ascension_header.get_children():
			_ascension_header.remove_child(child)
			child.queue_free()
		var heading := Label.new()
		heading.text = "Neutral" if _ascension_pool == "" else _ascension_pool
		heading.add_theme_color_override("font_color", _pool_color(_ascension_pool))
		heading.add_theme_font_size_override("font_size", 21)
		_ascension_header.add_child(heading)
		_ascension_header.add_child(_sort_toggle(false, _ascensions_by_pillar, func(by_pillar: bool):
			_ascensions_by_pillar = by_pillar
			for child in _ascension_sidebar.get_children():
				_ascension_sidebar.remove_child(child)
				child.queue_free()
			_build_ascension_sidebar()
			_fill_ascension_cards()
			_ascension_scroll.scroll_vertical = 0))
	for group in _ascension_layout(_ascension_pool):
		var group_name: String = group[0]
		if group[1]:
			_ascension_anchors[_section_key(group_name, 0)] = _ascension_heading(group_name)
		for entry in group[2]:
			var label: Label
			if entry[0] is Dictionary:   # sorted by pillar
				var pillar: Dictionary = entry[0]
				label = _ascension_section(pillar.get("name", "No pillar"), entry[1], pillar.get("color", TIER_COLOR))
			else:
				label = _ascension_section("Tier %s" % Ascension.NUMERALS[entry[0]], entry[1])
			_ascension_anchors[_section_key(group_name, entry[0])] = label
			if not _ascension_anchors.has(_section_key(group_name, 0)):
				_ascension_anchors[_section_key(group_name, 0)] = label
	if _ascension_cards.get_child_count() == 0:   # an upcoming faction: a note
		var note := Label.new()
		note.text = "No Ascensions yet."
		note.add_theme_color_override("font_color", TIER_COLOR)
		note.add_theme_font_size_override("font_size", 14)
		_ascension_cards.add_child(note)
	_light_ascensions()
	if _ascension_scroll != null:
		_light_sidebar.call_deferred()


const NEUTRAL_CATEGORIES := ["Stats", "Keepsake Buffs", "Other"]


## A Neutral Ascension's group in the Glossary: Keepsake Buffs (Shard boosts, Shards or
## Keepsakes given), Stats (stats and nothing else), or Other. Spare Slot's extra Keepsake
## slot puts it in Other, Shards and all.
static func neutral_category(ascension: Ascension) -> String:
	if ascension.keepsake_slots > 0:
		return "Other"
	if ascension.effect is ShardBoostEffect or ascension.granted_shards > 0 or ascension.random_shards > 0 \
			or ascension.granted_keepsakes > 0 or ascension.empowered_keepsakes > 0:
		return "Keepsake Buffs"
	if ascension.effect == null and not ascension.grants_other_final_upgrade:
		return "Stats"
	return "Other"


## A group's heading (Neutral's Stats, Keepsake Buffs, Other; Hero): bigger than the tier
## headings. Returns it (the sidebar jumps to it).
func _ascension_heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", NAME_COLOR)
	label.add_theme_font_size_override("font_size", 21)
	_ascension_cards.add_child(label)
	return label


## The tier of the unit a hero Ascension is for (a duo's highest).
static func _hero_tier(ascension: Ascension) -> int:
	var tier := 0
	for data in ascension.affected_units:
		if data != null:
			tier = maxi(tier, data.tier)
	return tier


## A tier's heading and its wrapping row of cards. Returns the heading (the sidebar jumps to it).
func _ascension_section(heading: String, list: Array, color: Color = TIER_COLOR) -> Label:
	var label := Label.new()
	label.text = heading
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 17)
	_ascension_cards.add_child(label)
	if list.is_empty():   # a pillar with no Ascensions in this group yet (pillar view)
		var note := Label.new()
		note.text = "None yet."
		note.add_theme_color_override("font_color", TIER_COLOR)
		note.add_theme_font_size_override("font_size", 13)
		_ascension_cards.add_child(note)
		return label
	var row := GridContainer.new()   # cards a row (see _ascension_columns), sharing the width
	row.columns = _ascension_columns()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	_ascension_cards.add_child(row)
	for ascension in list:
		# An entry is an Ascension, or [Ascension, the hero it's shown under] for Hero ones.
		if ascension is Array:
			row.add_child(_ascension_card(ascension[0], ascension[1]))
		elif ascension is Dictionary:   # a whole family (pillar view)
			row.add_child(_family_card(ascension["versions"], ascension["name"]))
		else:
			row.add_child(_ascension_card(ascension))
	return label


## One card: (a hero Ascension's unit portrait: `shown_for`'s, for a duo shown under each unit,)
## its name, who it's for, and its text. Clicking it opens it in the details panel.
func _ascension_card(ascension: Ascension, shown_for: UnitData = null) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(ASCENSION_CARD_WIDTH, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := StyleBoxFlat.new()
	style.bg_color = ASCENSION_CARD_COLOR
	style.border_color = AscensionTierLook.color_of(ascension)   # its tier's colour (gold when picked)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	style.content_margin_right = 22   # room for the tier chip
	card.add_theme_stylebox_override("panel", style)
	AscensionTierLook.add_chip(card, ascension)
	_ascension_card_styles.append([ascension, style])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var hero: UnitData = shown_for if shown_for != null else (ascension.affected_units[0] if not ascension.affected_units.is_empty() else null)
	if hero != null and hero.sprite != null:
		var picture := TextureRect.new()
		picture.texture = hero.sprite
		picture.custom_minimum_size = Vector2(HERO_PORTRAIT, HERO_PORTRAIT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks reach the card
	text.add_theme_font_size_override("normal_font_size", 12)
	text.add_theme_font_size_override("bold_font_size", 14)
	Keyphrases.style_label(text, 12)
	# The title line ends with the pillar badges it touches (icons only).
	# A chosen-unit one says "Pick a unit" on its own line, in its faction's colour.
	var pick := ("\n[color=#%s]Pick a unit[/color]" % ascension.pick_color().to_html(false)) if ascension.is_chosen() else ""
	pick += hero_line(ascension)   # a hero one names its unit(s) on its own line
	text.text = "[b]%s[/b]%s%s%s\n%s" % [FactionFont.ascension_bbcode(ascension), _ascension_for(ascension),
			Pillars.icons_bbcode(Pillars.of_ascension(ascension, _ascension_pool), 14), pick,
			Keyphrases.format(ascension.description, ascension.description_context())]
	row.add_child(text)
	card.mouse_entered.connect(func(): style.border_color = ASCENSION_PICKED.darkened(0.3) if ascension != _selected_ascension else ASCENSION_PICKED)
	card.mouse_exited.connect(func(): style.border_color = ASCENSION_PICKED if ascension == _selected_ascension else AscensionTierLook.color_of(ascension))
	card.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_show_ascension(ascension))
	return card


## One card for a whole family (pillar view): its name, a tier chip per version in the
## top-right corner, and its text once, with every version's numbers side by side in their
## tier colours ("+15 / 25"). Clicking it opens its first version (the details panel lists
## every version).
func _family_card(versions: Array, family_name: String) -> Control:
	var first: Ascension = versions[0]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(ASCENSION_CARD_WIDTH, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := StyleBoxFlat.new()
	style.bg_color = ASCENSION_CARD_COLOR
	style.border_color = ASCENSION_CARD_BORDER   # several tiers: the chips carry their colours
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	var tiers: Array = versions.map(func(v): return AscensionTierLook.tier_of(v))
	var chips_width := AscensionTierLook.add_chips(card, tiers)
	_family_card_styles.append([versions, style])
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	# The title line keeps clear of the chips; the text under it uses the full width.
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var title := _card_text()
	var pick := ("\n[color=#%s]Pick a unit[/color]" % first.pick_color().to_html(false)) if first.is_chosen() else ""
	title.text = "[b]%s[/b]%s%s%s" % [FactionFont.ascension_bbcode(first, family_name), _ascension_for(first),
			Pillars.icons_bbcode(Pillars.of_ascension(first, _ascension_pool), 14), pick]
	head.add_child(title)
	var room := Control.new()
	room.custom_minimum_size = Vector2(maxf(chips_width - 6.0, 0.0), 0)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(room)
	var text := _card_text()
	var colors: Array = tiers.map(func(t): return AscensionTierLook.COLORS[t])
	var labels: Array = tiers.map(func(t): return Ascension.NUMERALS[t])
	text.text = Keyphrases.format_versions(versions, colors, labels)
	box.add_child(text)
	card.mouse_entered.connect(func(): style.border_color = ASCENSION_PICKED if _selected_ascension in versions else ASCENSION_PICKED.darkened(0.3))
	card.mouse_exited.connect(func(): style.border_color = ASCENSION_PICKED if _selected_ascension in versions else ASCENSION_CARD_BORDER)
	card.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_show_ascension(first))
	return card


## A card's text label, set up like _ascension_card's.
func _card_text() -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks reach the card
	text.add_theme_font_size_override("normal_font_size", 12)
	text.add_theme_font_size_override("bold_font_size", 14)
	Keyphrases.style_label(text, 12)
	return text


## "  For Beams", as on the Encounter cards; "" otherwise (a chosen-unit or hero one says
## "Pick a unit" or its heroes on a line of their own).
func _ascension_for(ascension: Ascension) -> String:
	if ascension.favors_beams:
		return "  [color=#c8b46e]For Beams[/color]"
	return ""


## A hero Ascension's unit names ("Byte, Bubbler") on a line of their own, starting with a
## line break; "" for any other.
static func hero_line(ascension: Ascension) -> String:
	if ascension.affected_units.is_empty() or ascension.favors_beams or ascension.is_chosen():
		return ""
	return "\n[color=#c8b46e]%s[/color]" % ascension.affected_names()


func _show_ascension(ascension: Ascension) -> void:
	_selected_ascension = ascension
	_selected_keepsake = null   # one pick at a time
	_light_keepsakes()
	_selected = null
	var hero: UnitData = ascension.affected_units[0] if not ascension.affected_units.is_empty() else null
	_detail_picture.texture = hero.sprite if hero != null else null
	_detail_picture.visible = hero != null
	_use_unit_view(false)
	_show_ascension_header(ascension)
	_detail_text.text = describe_ascension(ascension, _ascension_pool, false)
	Keyphrases.style_label(_detail_text, 14)
	_detail.visible = true
	if _factions_scroll.visible:
		_rebuild_factions()   # compact tiles beside the panel
	_light_ascensions()
	_apply_balance_view()


## Marks the picked card with a gold border, and only that one (and sets the rows' card
## count for whether the details panel is open).
func _light_ascensions() -> void:
	if _ascension_cards != null:
		for child in _ascension_cards.get_children():
			if child is GridContainer:
				child.columns = _ascension_columns()
	for pair in _ascension_card_styles:
		(pair[1] as StyleBoxFlat).border_color = ASCENSION_PICKED if pair[0] == _selected_ascension else AscensionTierLook.color_of(pair[0])
	for pair in _family_card_styles:
		(pair[1] as StyleBoxFlat).border_color = ASCENSION_PICKED if _selected_ascension in pair[0] else ASCENSION_CARD_BORDER


## What the details panel shows about an Ascension, as BBCode: its name, its pool and the
## tiers it's offered at, who it's for, its text, and (a family version) every version.
## "Obelisk Ascension · Tier II" (· Pick a unit / · For Beams). A hero one's units go under
## its name instead (hero_line).
static func ascension_subtitle(ascension: Ascension, pool: String) -> String:
	var for_text := ""
	if ascension.is_chosen():
		for_text = " · Pick a unit"
	elif ascension.favors_beams:
		for_text = " · For Beams"
	return "%s Ascension · Tier %s%s" % ["Neutral" if pool == "" else pool, ascension.tier_text(), for_text]


## Without `heading`, leaves out the name and subtitle (the details panel shows those in its
## header, with the pillar chips).
static func describe_ascension(ascension: Ascension, pool: String, heading := true) -> String:
	var lines := PackedStringArray()
	if heading:
		lines.append("[font_size=24]%s[/font_size]%s" % [FactionFont.ascension_bbcode(ascension), hero_line(ascension)])
		lines.append("[color=#%s]%s[/color]" % [LABEL_COLOR, ascension_subtitle(ascension, pool)])
		lines.append("")
	lines.append(Keyphrases.format(ascension.description, ascension.description_context()))
	if ascension.family != null and ascension.family.versions.size() > 1:
		lines.append("")
		lines.append("[b]Every version[/b]")
		for version in ascension.family.versions:
			if version == null:
				continue
			var mark := "[color=#%s]Tier %s[/color]" % [ASCENSION_PICKED.to_html(false) if version == ascension else LABEL_COLOR, version.tier_text()]
			lines.append("%s  [color=#cccccc]%s[/color]" % [mark, Keyphrases.format(version.description, version.description_context())])
	if ascension.has_quests():   # Glorious Quest: every quest it can offer
		lines.append("")
		lines.append("[b]The quests[/b] [color=#%s](%d offered at random)[/color]" % [LABEL_COLOR, ascension.quest_choices])
		for quest in ascension.quests:
			if quest != null:
				lines.append("•  [color=#cccccc]%s[/color]" % Keyphrases.format(quest.description, quest.description_context()))
	return "\n".join(lines)


# ---------- Balance mode (developer only) ----------

## In Balance mode, swaps the details text for the editable version of whatever is shown.
func _apply_balance_view() -> void:
	if _balance_save == null:
		return
	var pending := BalanceStore.pending()
	_balance_save.text = "Save (%d)" % pending if pending > 0 else "Save"
	_balance_save.visible = _balance_on
	_balance_revert.visible = _balance_on
	_balance_save.disabled = pending == 0
	_balance_revert.disabled = pending == 0
	if not _balance_on:
		return
	_balance_links.clear()
	var text := ""
	if _selected != null:
		text = _balance_unit(_selected)
	elif _selected_keepsake != null:
		text = _balance_keepsake(_selected_keepsake)
	elif _selected_ascension != null:
		text = _balance_ascension(_selected_ascension)
	_detail_text.text = text
	Keyphrases.style_label(_detail_text, 14)


## Shows the current pick again (after an edit, save, revert, or switching Balance mode).
func _refresh_selection() -> void:
	if _selected != null:
		_show_detail(_selected)
	elif _selected_keepsake != null:
		_show_keepsake(_selected_keepsake)
	elif _selected_ascension != null:
		_show_ascension(_selected_ascension)
	if _balance_sheet != null and _balance_sheet.visible:
		_balance_sheet.refresh()
	if _dimensions_page != null and _dimensions_page.visible:
		_dimensions_page.refresh()


func _on_balance_link(meta: Variant) -> void:
	var text := str(meta)
	if text.begins_with("fam_add:") or text.begins_with("fam_remove:"):
		_on_family_link(text)
		return
	if not text.begins_with("bal:"):
		return
	var index := int(text.substr(4))
	if index < 0 or index >= _balance_links.size():
		return
	BalanceStore.open_editor(_detail_text, _balance_links[index], func(): _refresh_selection())


func _save_balance() -> void:
	var problems := BalanceStore.save()
	if not problems.is_empty():
		push_warning("Balance not saved: " + "; ".join(problems))
	_refresh_selection()


## A section: a heading, the description with its numbers as links, then the numbers it
## doesn't mention (and any Dictionary entries of `dicts`).
func _balance_section(heading: String, text: String, spec: Dictionary, objects: Array) -> String:
	var lines := PackedStringArray()
	lines.append("[b]%s[/b]" % heading)
	if text != "":
		lines.append(BalanceText.render(text, spec, _balance_links))
	var extra := BalanceText.fields(objects, _balance_links)
	for pair in spec.get("dicts", []):
		var dict: Variant = pair[0].get(pair[1])
		if dict is Dictionary:
			for key in dict:
				var target := BalanceStore.make_target(pair[0], pair[1], key)
				var seen := _balance_links.any(func(t): return BalanceStore._id(t) == BalanceStore._id(target))
				if not seen:
					extra += ("\n" if extra != "" else "") + "[color=#9a9aa8]%s ·[/color] %s %s" % [str(pair[1]).capitalize(), str(key).capitalize(),
							BalanceText.link(target, Keyphrases._number(float(dict[key])), _balance_links)]
	if extra != "":
		lines.append("[font_size=12]%s[/font_size]" % extra)
	return "\n".join(lines)


func _balance_heading(title: String, note: String) -> String:
	return "[font_size=24]%s[/font_size]\n[color=#ffd04a]Balance mode[/color] [color=#%s]· %s. Click a gold number to change it.[/color]\n" % [title, LABEL_COLOR, note]


## The class chips' settings: class and damage label to pick from a list (Auto = the attack's
## type); range follows the unit's range.
func _balance_class(data: UnitData) -> String:
	var unit_class := BalanceStore.make_target(data, "unit_class")
	var class_text := BalanceText.link(unit_class, BalanceStore.choice_name(unit_class), _balance_links)
	var damage := BalanceStore.make_target(data, "damage_label")
	var damage_text := BalanceText.link(damage, BalanceStore.choice_name(damage), _balance_links)
	if data.damage_label == 0:
		damage_text += " [color=#9a9aa8](%s)[/color]" % UnitClass.DAMAGE[UnitClass.damage_of(data)]
	return "[b]Class[/b]\nClass %s   Damage %s   [color=#9a9aa8]Range: %s, from its range of %d[/color]" % [
			class_text, damage_text, UnitClass.RANGES[UnitClass.range_of(data)], data.attack_range_cells]


func _balance_unit(data: UnitData) -> String:
	var parts := PackedStringArray()
	parts.append(_balance_heading(data.get_title(), "stored values (base stats before tier scaling)"))
	parts.append(_balance_class(data))
	parts.append(_balance_section("Base stats", "", {}, [data]))
	for passive in data.passives:
		if passive != null:
			parts.append(_balance_section("Passive · %s" % BalanceText.label_of(passive), passive.description, {"sources": [passive]}, [passive]))
	if data.gambit != null:
		parts.append(_balance_section("Gambit · %s" % BalanceText.label_of(data.gambit), data.gambit.description, {"sources": [data.gambit]}, [data.gambit]))
	if data.second_gambit != null:
		parts.append(_balance_section("Second Gambit · %s" % BalanceText.label_of(data.second_gambit), data.second_gambit.description,
				{"sources": [data.second_gambit]}, [data.second_gambit]))
	var letters := ["A", "B"]
	for i in data.upgrades.size():
		var path_upgrade: Upgrade = data.upgrades[i]
		var letter: String = letters[i] if i < letters.size() else str(i + 1)
		parts.append(_balance_upgrade(data, [i], "Path %s: %s" % [letter, path_upgrade.upgrade_name]))
		for j in path_upgrade.next_choices.size():
			parts.append(_balance_upgrade(data, [i, j], "%s%d" % [letter, j + 1]))
	return "\n\n".join(parts)


## An upgrade: its text and numbers, reading Gambit numbers from its own bonuses and
## overrides first, then from the Gambit it changes (the original, not a changed copy).
func _balance_upgrade(data: UnitData, path: Array, heading: String) -> String:
	var chosen := Upgrade.along(data, path)
	if chosen.is_empty():
		return ""
	var upgrade: Upgrade = chosen[-1]
	var gambit: Gambit = data.gambit
	for step in chosen:
		if step.gambit != null:
			gambit = step.gambit
	var sources: Array = [upgrade]
	sources.append_array(upgrade.passives)
	sources.append(gambit)
	var named := {"gambit": gambit}
	if not upgrade.passives.is_empty():
		named["passive"] = upgrade.passives[0]
	var spec := {"sources": sources, "named": named, "dicts": [[upgrade, "gambit_bonuses"], [upgrade, "gambit_overrides"]]}
	var objects: Array = [upgrade]
	objects.append_array(upgrade.passives)
	if upgrade.gambit != null:
		objects.append(upgrade.gambit)
	return _balance_section(heading, upgrade.description, spec, objects)


func _balance_keepsake(keepsake: Keepsake) -> String:
	var parts := PackedStringArray()
	parts.append(_balance_heading(keepsake.get_display_name(), "stored values"))
	var sources: Array = []
	if keepsake.effect != null:
		sources.append(keepsake.effect)
	sources.append_array(keepsake.keyword_effects)
	sources.append(keepsake)
	var objects: Array = [keepsake]
	if keepsake.effect != null:
		objects.append(keepsake.effect)
	parts.append(_balance_section("Stats and effect", keepsake.description, {"sources": sources, "named": {"effect": keepsake.effect}}, objects))
	for empowerment in keepsake.empowerments:
		if empowerment == null:
			continue
		var emp_sources: Array = [empowerment]
		emp_sources.append_array(empowerment.extra_effects)
		emp_sources.append_array([keepsake.effect, keepsake])
		var named := {"effect": keepsake.effect}
		if not empowerment.extra_effects.is_empty():
			named["extra"] = empowerment.extra_effects[0]
		var spec := {"sources": emp_sources, "named": named, "dicts": [[empowerment, "effect_overrides"], [empowerment, "effect_bonuses"]]}
		var emp_objects: Array = [empowerment]
		emp_objects.append_array(empowerment.extra_effects)
		parts.append(_balance_section("Empower with %s" % Shard.NAMES[empowerment.shard], empowerment.description, spec, emp_objects))
	return "\n\n".join(parts)


## Every version of the Ascension's family, a section each (the picked one marked), with a
## Remove link on each and Add links for the tiers it has no version at (AscensionFamilyEdit).
func _balance_ascension(ascension: Ascension) -> String:
	var parts := PackedStringArray()
	var versions := AscensionFamilyEdit.versions_of(ascension)
	var root := ascension.family_root()
	var title: String = root.family_name if root is AscensionFamily and root.family_name != "" else ascension.get_display_name()
	parts.append(_balance_heading(title, "stored values, every version"))
	_balance_family = versions
	var editable := AscensionFamilyEdit.why_not(ascension) == ""
	for i in versions.size():
		var version: Ascension = versions[i]
		var sources: Array = []
		if version.effect != null:
			sources.append(version.effect)
		sources.append(version)
		var objects: Array = [version]
		if version.effect != null:
			objects.append(version.effect)
		var heading := "Tier %s" % version.tier_text()
		if version.get_display_name() != title:
			heading += " · %s" % version.get_display_name()
		if version == ascension and versions.size() > 1:
			heading += "  [color=#%s](picked)[/color]" % LABEL_COLOR
		if editable and versions.size() > 1:
			heading += "   [font_size=12][url=fam_remove:%d][color=#ff7a7a]Remove[/color][/url][/font_size]" % i
		parts.append(_balance_section(heading, version.description, {"sources": sources, "named": {"effect": version.effect}}, objects))
	if editable:
		var adds := PackedStringArray()
		for tier in AscensionFamilyEdit.missing_tiers(ascension):
			adds.append("[url=fam_add:%d][color=#7ad97a]+ Tier %s[/color][/url]" % [tier, Ascension.NUMERALS[tier]])
		if not adds.is_empty():
			parts.append("[b]Add a version[/b] [color=#%s](a copy of the nearest one)[/color]\n%s" % [LABEL_COLOR, "   ".join(adds)])
	else:
		parts.append("[color=#%s]Versions can't be added or removed here: %s.[/color]" % [LABEL_COLOR, AscensionFamilyEdit.why_not(ascension)])
	return "\n\n".join(parts)


## Adds or removes a family version (a fam_add / fam_remove link), after asking for a removal.
func _on_family_link(text: String) -> void:
	if _selected_ascension == null:
		return
	if text.begins_with("fam_add:"):
		var made := AscensionFamilyEdit.add_version(_selected_ascension, int(text.substr(8)))
		if made != null:
			_after_family_change(made)
		return
	var index := int(text.substr(11))
	if index < 0 or index >= _balance_family.size():
		return
	var version: Ascension = _balance_family[index]
	var chained := version.family == null
	var confirm := ConfirmationDialog.new()
	confirm.title = "Remove a version"
	confirm.dialog_text = "Remove the tier %d version of %s?%s" % [version.tier, version.get_display_name(),
			"\nIts file goes to the trash." if chained else "\nIt's taken out of %s (a copy of the file as it was goes to the trash)." % version.family.resource_path.get_file()]
	confirm.ok_button_text = "Remove"
	add_child(confirm)
	confirm.confirmed.connect(func():
		var shown := AscensionFamilyEdit.remove_version(version)
		if shown != null:
			_after_family_change(shown))
	confirm.visibility_changed.connect(func(): if not confirm.visible: confirm.queue_free())
	confirm.popup_centered()


## After a version was added or removed: the cards and search again, showing `shown`.
func _after_family_change(shown: Ascension) -> void:
	_search_index.clear()
	_fill_ascension_cards()
	_show_ascension(shown)


# ---------- The details panel ----------

func _build_detail(parent: Control) -> void:
	_detail = PanelContainer.new()
	_detail.custom_minimum_size = Vector2(DETAIL_WIDTH, 0)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = WINDOW_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_detail.add_theme_stylebox_override("panel", style)
	parent.add_child(_detail)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_detail.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	_detail_picture = TextureRect.new()
	_detail_picture.custom_minimum_size = Vector2(80, 80)
	_detail_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(_detail_picture)
	# A unit's name, faction and tier with its stat grid under them, beside the picture.
	_unit_header = VBoxContainer.new()
	_unit_header.add_theme_constant_override("separation", 0)
	_unit_header.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # room for the chips to wrap in
	_unit_header.size_flags_stretch_ratio = 20.0
	top.add_child(_unit_header)
	_detail_heading = _page_label(false)
	_detail_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	_unit_header.add_child(_detail_heading)
	_unit_tagline = HBoxContainer.new()
	_unit_tagline.add_theme_constant_override("separation", 10)
	_unit_header.add_child(_unit_tagline)
	_unit_faction = Label.new()
	_unit_faction.add_theme_color_override("font_color", Color(LABEL_COLOR))
	_unit_faction.add_theme_font_size_override("font_size", UNIT_PAGE_FONT)
	_unit_faction.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # level with the first row of chips
	_unit_tagline.add_child(_unit_faction)
	_unit_chips = HFlowContainer.new()
	_unit_chips.add_theme_constant_override("h_separation", 6)
	_unit_chips.add_theme_constant_override("v_separation", 2)
	_unit_chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_tagline.add_child(_unit_chips)
	_unit_classes = HBoxContainer.new()
	_unit_header.add_child(_unit_classes)
	_unit_stats = _page_label(false)
	_unit_stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	_unit_stats.add_theme_font_size_override("normal_font_size", UNIT_STATS_FONT)
	_unit_header.add_child(_unit_stats)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	if BalanceStore.enabled():
		_balance_revert = Button.new()
		_balance_revert.text = "Revert"
		_balance_revert.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_balance_revert.pressed.connect(func(): BalanceStore.revert(); _refresh_selection())
		top.add_child(_balance_revert)
		_balance_save = Button.new()
		_balance_save.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_balance_save.pressed.connect(_save_balance)
		top.add_child(_balance_save)
		_balance_button = Button.new()
		_balance_button.text = "Balance"
		_balance_button.toggle_mode = true
		_balance_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_balance_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.82, 0.29))
		_balance_button.toggled.connect(func(on: bool): _balance_on = on; _refresh_selection())
		top.add_child(_balance_button)
	var close := Button.new()
	close.text = "Close"
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(_hide_detail)
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_unit_view = VBoxContainer.new()
	_unit_view.add_theme_constant_override("separation", 2)
	_unit_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_unit_view)
	_unit_abilities = _page_label(true)
	_unit_view.add_child(_unit_abilities)
	_unit_paths = HBoxContainer.new()
	_unit_paths.add_theme_constant_override("separation", 24)
	_unit_view.add_child(_unit_paths)
	_detail_text = KeywordLabel.new()   # keywords show their box on hover
	_detail_text.meta_clicked.connect(_on_balance_link)
	_detail_text.bbcode_enabled = true
	_detail_text.fit_content = true
	_detail_text.scroll_active = false
	_detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_text.add_theme_font_size_override("normal_font_size", 14)
	_detail_text.add_theme_font_size_override("bold_font_size", 14)
	body.add_child(_detail_text)


## A label for the unit page (a KeywordLabel when it shows descriptions, so keywords get
## their hover box).
func _page_label(keywords: bool) -> RichTextLabel:
	var label: RichTextLabel = KeywordLabel.new() if keywords else RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", UNIT_PAGE_FONT)
	label.add_theme_font_size_override("bold_font_size", UNIT_PAGE_FONT)
	return label


## The header for an Ascension: its name, its subtitle and a chip per pillar it touches (no
## stat grid).
func _show_ascension_header(ascension: Ascension) -> void:
	_unit_header.visible = true
	_unit_stats.visible = false
	_unit_classes.visible = false
	_detail_heading.text = "[font_size=22]%s[/font_size]%s" % [FactionFont.ascension_bbcode(ascension), hero_line(ascension)]
	_unit_faction.text = ascension_subtitle(ascension, _ascension_pool)
	for child in _unit_chips.get_children():
		_unit_chips.remove_child(child)
		child.queue_free()
	for pillar in Pillars.of_ascension(ascension, _ascension_pool):
		_unit_chips.add_child(_pillar_chip(pillar, false))


## A pillar's hex badge, `size` pixels square (red-outlined if `from_upgrade`).
func _pillar_badge(pillar: Dictionary, from_upgrade: bool, size: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(Pillars.icon_path(pillar, from_upgrade))
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## A small rounded chip: the pillar's hex badge and its name.
func _pillar_chip(pillar: Dictionary, from_upgrade: bool) -> Control:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2a2a33")
	style.set_corner_radius_all(9)
	style.content_margin_left = 3
	style.content_margin_right = 8
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	chip.add_theme_stylebox_override("panel", style)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	chip.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(Pillars.icon_path(pillar, from_upgrade))
	icon.custom_minimum_size = Vector2(14, 14)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.text = pillar["name"]
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", NAME_COLOR)
	row.add_child(label)
	return chip


## The unit page's own layout, or the plain text (Keepsakes, Ascensions, Balance mode).
func _use_unit_view(on: bool) -> void:
	_unit_view.visible = on
	_unit_header.visible = on
	_detail_text.visible = not on


func _fill_unit_view(data: UnitData) -> void:
	_unit_stats.visible = true
	_unit_classes.visible = true
	var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(MatchRules.faction_of(data), OTHER_FACTION_COLOR)
	_detail_heading.text = "[font_size=22][color=#%s]%s[/color][/font_size]" % [color.to_html(false), FactionFont.unit_bbcode(data)]
	_unit_faction.text = "%s · Tier %d" % [MatchRules.faction_of(data), data.tier]
	for child in _unit_chips.get_children():
		_unit_chips.remove_child(child)
		child.queue_free()
	for pillar in Pillars.of_unit(data):
		_unit_chips.add_child(_pillar_chip(pillar, false))
	for pillar in Pillars.of_upgrades(data):   # red-outlined: only from an upgrade
		_unit_chips.add_child(_pillar_chip(pillar, true))
	for child in _unit_classes.get_children():
		_unit_classes.remove_child(child)
		child.queue_free()
	_unit_classes.add_child(UnitClass.chip_row(data))
	_unit_stats.text = describe_stats(data, true)
	_unit_abilities.text = describe_abilities(data)
	Keyphrases.style_label(_unit_abilities, UNIT_PAGE_FONT)
	for child in _unit_paths.get_children():
		_unit_paths.remove_child(child)
		child.queue_free()
	for i in data.upgrades.size():
		var path := _page_label(true)
		path.text = describe_path(data, i)
		Keyphrases.style_label(path, UNIT_PAGE_FONT)
		path.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_unit_paths.add_child(path)


func _show_detail(data: UnitData) -> void:
	_selected = data
	_selected_keepsake = null   # one pick at a time
	_selected_ascension = null
	_light_keepsakes()
	_light_ascensions()
	_detail_picture.visible = true
	_detail_picture.texture = data.sprite
	for child in _detail_picture.get_children():   # the last unit's placeholder emblem
		if child.has_meta("placeholder"):
			child.queue_free()
	_add_placeholder(_detail_picture, data)
	_use_unit_view(not _balance_on)
	_fill_unit_view(data)
	_detail_text.text = describe(data)
	Keyphrases.style_label(_detail_text, 14)
	_detail.visible = true
	_apply_balance_view()
	_rebuild_factions()   # compact tiles (first time) and the glow on the new pick


func _hide_detail() -> void:
	_selected = null
	_selected_keepsake = null
	_selected_ascension = null
	_detail.visible = false
	_light_keepsakes()
	_light_ascensions()
	_rebuild_factions()   # full-size tiles again


## Everything the details panel shows about `data`, as BBCode: name, faction and tier, base
## stats (before upgrades, buffs and Keepsakes), passives, Gambit, and both upgrade paths
## with every upgrade's description and numbers.
static func describe(data: UnitData) -> String:
	var parts := PackedStringArray([describe_heading(data), "", describe_stats(data, false), "", describe_abilities(data)])
	for i in data.upgrades.size():
		parts.append("")
		parts.append(describe_path(data, i))
	return "\n".join(parts)


## The unit's name in its faction's colour, then its faction and tier.
static func describe_heading(data: UnitData) -> String:
	var faction := MatchRules.faction_of(data)
	var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(faction, OTHER_FACTION_COLOR)
	return "[font_size=22][color=#%s]%s[/color][/font_size]\n[color=#%s]%s · Tier %d[/color]" % [color.to_html(false), FactionFont.unit_bbcode(data), LABEL_COLOR, faction, data.tier]


## Base stats (before upgrades, buffs and Keepsakes): as lines, or as a 4-column grid.
static func describe_stats(data: UnitData, grid: bool) -> String:
	var stat := func(which: Stats.Stat) -> String:
		return "%s %d" % [Stats.STAT_NAMES.get(which, str(which)), roundi(data.get_base_stat(which) * Stats.tier_multiplier(which, data.tier))]
	var health := "Health %d" % roundi(data.max_health * Stats.tier_health_multiplier(data.tier))
	var reach := "Attack range %d" % data.attack_range_cells
	var charge := "Charge %d / %d" % [roundi(data.starting_charge), roundi(data.max_charge)]
	var regen := "Regeneration %s" % str(data.health_regen)
	if not grid:
		return "\n".join(["[b]Base stats[/b]", health,
				"%s   %s   %s" % [stat.call(Stats.Stat.MIGHT), stat.call(Stats.Stat.CELERITY), stat.call(Stats.Stat.INSIGHT)],
				"%s   %s   %s" % [stat.call(Stats.Stat.MIGHT_WARD), stat.call(Stats.Stat.CELERITY_WARD), stat.call(Stats.Stat.INSIGHT_WARD)],
				"%s   %s   %s" % [reach, charge, regen]])
	# The grid: each Shard stat as its icon and its number in its colour (its name on hover);
	# the rest as short plain text.
	var shard := func(kind: Shard.Kind, value: int) -> String:
		return "[hint=%s]%s[/hint]" % [Shard.NAMES[kind], Keyphrases.tag(kind, str(value))]
	var base := func(which: Stats.Stat) -> int:
		return roundi(data.get_base_stat(which) * Stats.tier_multiplier(which, data.tier))
	var plain := func(text: String) -> String:
		return "[color=#%s]%s[/color]" % [STAT_PLAIN_COLOR, text]
	var cells := [shard.call(Shard.Kind.HEALTH, roundi(data.max_health * Stats.tier_health_multiplier(data.tier))),
			shard.call(Shard.Kind.MIGHT, base.call(Stats.Stat.MIGHT)),
			shard.call(Shard.Kind.CELERITY, base.call(Stats.Stat.CELERITY)),
			shard.call(Shard.Kind.INSIGHT, base.call(Stats.Stat.INSIGHT)),
			plain.call("Range %d" % data.attack_range_cells),
			shard.call(Shard.Kind.MIGHT_WARD, base.call(Stats.Stat.MIGHT_WARD)),
			shard.call(Shard.Kind.CELERITY_WARD, base.call(Stats.Stat.CELERITY_WARD)),
			shard.call(Shard.Kind.INSIGHT_WARD, base.call(Stats.Stat.INSIGHT_WARD)),
			plain.call("Charge %d / %d" % [roundi(data.starting_charge), roundi(data.max_charge)]),
			plain.call("Regen %s" % str(data.health_regen)), "", ""]
	var text := "[table=4]"
	for cell in cells:
		text += "[cell padding=0,0,16,0]%s[/cell]" % cell
	return text + "[/table]"


## Spacing in a unit's details: a small gap, a thin rule between sections (passive, Gambit,
## the abilities and the paths), and a fainter one between the upgrades of a path.
const SPACE := "[font_size=4] [/font_size]"
const SECTION_RULE := "
[hr color=#3a3b46 height=1 width=100% align=left]
"
const UPGRADE_RULE := "
[hr color=#2e2f38 height=1 width=100% align=left]
"


## Passives, then the Gambit, each followed by a rule (the paths come below).
static func describe_abilities(data: UnitData) -> String:
	var lines := PackedStringArray()
	for passive in data.passives:
		if passive == null:
			continue
		lines.append(MatchHud._ability_text("Passive", UnitInfoPanel._ability_name(passive, passive.passive_name, "Passive"), passive.description,
				DescriptionContext.of(passive).with_base_stats(data, 0, 0, false)))
	for g in [data.gambit, data.second_gambit]:
		if g == null:
			continue
		var label := "Gambit" if data.second_gambit == null else ("First Gambit" if g == data.gambit else "Second Gambit")
		lines.append(MatchHud._ability_text(label, UnitInfoPanel._ability_name(g, g.gambit_name, "Gambit"), g.description,
				DescriptionContext.of(g).with_base_stats(data, 0, 0, true)))
	return SECTION_RULE.join(lines) + (SECTION_RULE if not lines.is_empty() else "")


## Upgrade path `i` (A, B...): its name, its upgrade, then each choice after it.
static func describe_path(data: UnitData, i: int) -> String:
	var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(MatchRules.faction_of(data), OTHER_FACTION_COLOR)
	var paths := ["A", "B"]
	var path_upgrade: Upgrade = data.upgrades[i]
	var letter: String = paths[i] if i < paths.size() else str(i + 1)
	var lines := PackedStringArray()
	lines.append("[b][color=#%s]Path %s: %s[/color][/b]\n%s" % [color.to_html(false), letter, path_upgrade.upgrade_name,
			_upgrade_text(data, [i], path_upgrade)])
	for j in path_upgrade.next_choices.size():
		lines.append("[b]%s%d[/b]  %s" % [letter, j + 1, _upgrade_text(data, [i, j], path_upgrade.next_choices[j])])
	return UPGRADE_RULE.join(lines)


static func _upgrade_text(data: UnitData, path: Array, upgrade: Upgrade) -> String:
	if upgrade == null or upgrade.description == "":
		return ""
	return "[color=#cccccc]%s[/color]" % Keyphrases.format(upgrade.description, DescriptionContext.for_upgrade(data, path))


func _back() -> void:
	if on_back.is_valid():
		on_back.call()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if is_instance_valid(_note_editor):   # Escape closes the note editor first
			_close_note_editor()
		elif _searching():   # then clears the search
			_end_search()
		else:
			_back()


# --- Search -------------------------------------------------------------------------------
# The box in the header searches every page at once: unit names and everything their
# details say (passives, Gambit, upgrades), Keepsakes and Shards, and Ascensions (a family
# once). Results replace the page; clicking one opens it in the details panel beside them.

const SEARCH_WIDTH := 240.0
const SEARCH_MIN_CHARS := 2
const SEARCH_LIMIT := 40   # the most results shown per section
const SEARCH_ICON := 32
const SNIPPET_REACH := 50   # characters shown either side of a match in the text

var _search_box: LineEdit
var _search_scroll: ScrollContainer
var _search_results: VBoxContainer
var _search_index: Array = []   # [{kind, object, name, sub, text, color, icon, pool}]
## Opening an Ascension from the results switches the Ascensions page's pool; its cards are
## rebuilt when the search ends.
var _search_moved_pool := false
static var _bbcode := RegEx.create_from_string("\\[[^\\]]*\\]")
static var _images := RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")   # icons: path and all


func _searching() -> bool:
	return _search_scroll != null and _search_scroll.visible


func _end_search() -> void:
	_search_box.text = ""
	_search_box.release_focus()
	_show_tab(_tab)


func _run_search() -> void:
	var query := _search_box.text.strip_edges().to_lower()
	if query.length() < SEARCH_MIN_CHARS:
		if _searching():
			_end_search()
		return
	if not _searching():
		_hide_detail()
		_factions_scroll.visible = false
		_keepsakes_scroll.visible = false
		_ascensions_panel.visible = false
		_dimensions_page.visible = false
		if _balance_sheet != null:
			_balance_sheet.visible = false
		_search_scroll.visible = true
	if _search_index.is_empty():
		_build_search_index()
	for child in _search_results.get_children():
		_search_results.remove_child(child)
		child.queue_free()
	var found := 0
	for section in [["unit", "Units"], ["keepsake", "Keepsakes"], ["ascension", "Ascensions"]]:
		var by_name: Array = []
		var by_text: Array = []
		for entry in _search_index:
			if entry["kind"] != section[0]:
				continue
			if (entry["name"] as String).to_lower().contains(query):
				by_name.append(entry)
			elif (entry["text"] as String).to_lower().contains(query):
				by_text.append(entry)
		var hits := by_name + by_text   # name matches first
		if hits.is_empty():
			continue
		found += hits.size()
		var heading := _ascension_heading("%s (%d)" % [section[1], hits.size()])
		heading.reparent(_search_results, false)
		for entry in hits.slice(0, SEARCH_LIMIT):
			_search_results.add_child(_search_row(entry, query))
	if found == 0:
		var none := Label.new()
		none.text = "Nothing matches \"%s\"." % _search_box.text.strip_edges()
		none.add_theme_color_override("font_color", TIER_COLOR)
		none.add_theme_font_size_override("font_size", 16)
		_search_results.add_child(none)
	_search_scroll.scroll_vertical = 0


## Everything searchable, with its text as plain words (built on the first search).
func _build_search_index() -> void:
	for faction in MatchRules.glossary_factions():
		var color: Color = BattleGrid.FACTION_BORDER_COLORS.get(faction, OTHER_FACTION_COLOR)
		for data in MatchRules.glossary_roster_for(faction):
			_search_index.append({"kind": "unit", "object": data, "name": data.get_title(),
					"sub": "%s · Tier %d unit" % [faction, data.tier], "text": _plain(describe(data)),
					"color": color, "icon": data.sprite, "pool": ""})
	var keepsakes: Array = []
	for shard in MatchRules.shards():
		keepsakes.append(shard)
	for first in MatchRules.shards():
		for second in MatchRules.shards():
			var made := MatchRules.combine_result(first, second)
			if made != null and not keepsakes.has(made):
				keepsakes.append(made)
	for keepsake in keepsakes:
		_search_index.append({"kind": "keepsake", "object": keepsake, "name": keepsake.get_display_name(),
				"sub": "Shard" if keepsake.is_shard else "Keepsake", "text": _plain(describe_keepsake(keepsake)),
				"color": NAME_COLOR, "icon": keepsake.get_icon(), "pool": ""})
	var pools: Array = [""]
	pools.append_array(MatchRules.glossary_factions())
	for pool in pools:
		var families := {}   # family root -> its index entry, so a family shows once
		for ascension in MatchRules.ascension_pool(pool):
			var text := _plain(describe_ascension(ascension, pool))
			var root = ascension.family_root() if ascension.quest_of == null else ascension
			if families.has(root):
				var entry: Dictionary = families[root]
				entry["text"] += "\n" + text
				if ascension.tier < (entry["object"] as Ascension).tier:
					entry["object"] = ascension   # opens at its lowest tier
				continue
			var hero: UnitData = ascension.affected_units[0] if not ascension.affected_units.is_empty() else null
			var title := ascension.get_display_name()
			if root is AscensionFamily and root.family_name != "":
				title = root.family_name
			var entry := {"kind": "ascension", "object": ascension, "name": title,
					"sub": ascension_subtitle(ascension, pool) + (" · " + ascension.affected_names() if hero != null else ""),
					"text": text, "color": _pool_color(pool), "icon": hero.sprite if hero != null else null, "pool": pool}
			families[root] = entry
			_search_index.append(entry)
	for entry in _search_index:
		entry["sub"] = _plain(entry["sub"])


static func _plain(bbcode: String) -> String:
	return _bbcode.sub(_images.sub(bbcode, "", true), "", true)


## One result: its picture, name and what it is, plus the bit of text that matched (when
## the name didn't). Clicking it opens it in the details panel.
func _search_row(entry: Dictionary, query: String) -> Control:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := StyleBoxFlat.new()
	style.bg_color = ASCENSION_CARD_COLOR
	style.border_color = ASCENSION_CARD_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	style.content_margin_left = 10
	row.add_theme_stylebox_override("panel", style)
	row.mouse_entered.connect(func(): style.border_color = ASCENSION_PICKED)
	row.mouse_exited.connect(func(): style.border_color = ASCENSION_CARD_BORDER)
	row.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_open_search_result(entry))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var picture := TextureRect.new()
	picture.texture = entry["icon"]
	picture.custom_minimum_size = Vector2(SEARCH_ICON, SEARCH_ICON)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if entry["kind"] == "ascension" and entry["icon"] == null:
		picture.texture = null
		var chip := ColorRect.new()   # a plain Ascension: a swatch in its tier's colour
		chip.color = AscensionTierLook.color_of(entry["object"])
		chip.custom_minimum_size = Vector2(6, SEARCH_ICON)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(chip)
	else:
		line.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("normal_font_size", 14)
	label.add_theme_font_size_override("bold_font_size", 16)
	var title_text: String = entry["name"]
	var text := "[b][color=#%s]%s[/color][/b]  [color=#%s]%s[/color]" % [
			(entry["color"] as Color).to_html(false), _highlight(title_text, query), LABEL_COLOR, _escape(entry["sub"])]
	if not title_text.to_lower().contains(query):
		text += "\n[color=#%s]%s[/color]" % [STAT_PLAIN_COLOR, _snippet(entry["text"], query)]
	label.text = text
	words.add_child(label)
	return row


## The words around the first match in `text`, the match picked out in gold.
static func _snippet(text: String, query: String) -> String:
	var flat := text.replace("\n", " ")
	var at := flat.to_lower().find(query)
	var start := maxi(at - SNIPPET_REACH, 0)
	var end := mini(at + query.length() + SNIPPET_REACH, flat.length())
	var piece := flat.substr(start, end - start).strip_edges()
	return ("…" if start > 0 else "") + _highlight(piece, query) + ("…" if end < flat.length() else "")


## `text` with every match of `query` (any case) in gold.
static func _highlight(text: String, query: String) -> String:
	var out := ""
	var lower := text.to_lower()
	var from := 0
	while true:
		var at := lower.find(query, from)
		if at < 0:
			break
		out += _escape(text.substr(from, at - from))
		out += "[color=#%s]%s[/color]" % [SIDEBAR_LIT.to_html(false), _escape(text.substr(at, query.length()))]
		from = at + query.length()
	return out + _escape(text.substr(from))


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _open_search_result(entry: Dictionary) -> void:
	match entry["kind"]:
		"unit":
			_show_detail(entry["object"])
		"keepsake":
			_show_keepsake(entry["object"])
		"ascension":
			if _ascension_pool != entry["pool"]:
				_ascension_pool = entry["pool"]
				GameSettings.set_glossary_view(_tab, _ascension_pool)
				_search_moved_pool = true
			_show_ascension(entry["object"])


## A spriteless unit (one still being made): its faction's emblem in its picture's place.
func _add_placeholder(picture: TextureRect, data: UnitData) -> void:
	if data.sprite != null:
		return
	var emblem := MatchHud.FactionEmblem.new()
	emblem.faction = MatchRules.faction_of(data)
	emblem.set_meta("placeholder", true)
	emblem.anchor_left = 0.2
	emblem.anchor_top = 0.2
	emblem.anchor_right = 0.8
	emblem.anchor_bottom = 0.8
	emblem.modulate.a = 0.85
	picture.add_child(emblem)
