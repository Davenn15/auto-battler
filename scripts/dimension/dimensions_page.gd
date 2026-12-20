class_name DimensionsPage
extends VBoxContainer
## The Glossary's Dimensions tab: a card per Dimension in its colours (its board look, name,
## flavour, effect and chance of coming up), Calil Hoarn's with the Ice Monster's stats at a
## chosen round. Developer only (see BalanceStore): a Balance toggle turns every number
## into a link that edits it (sharing Save and Revert with the rest of the Glossary), and a
## line per card gives the newest sim's results in that Dimension.

## Each Dimension's editable numbers: [label, DimensionSettings property, shown as percent?].
const NUMBERS := {
	Dimension.Kind.KADD: [["Health", "kadd_health", true], ["Might", "kadd_might", true], ["Range", "kadd_range", false]],
	Dimension.Kind.ZIP_NEN: [["Insight", "zip_nen_insight", false], ["Per second", "zip_nen_insight_per_second", false]],
	Dimension.Kind.TELPARIO: [["Starting Aura", "telpario_start_aura", false], ["Max Aura", "telpario_max_aura", false]],
	Dimension.Kind.MURDERWORLD: [["Attributes per stack", "slaked_attributes", true], ["Wards per stack", "slaked_wards", false]],
	Dimension.Kind.CALIL_HOARN: [["Drops at (s)", "ice_monster_drop_at", false], ["Growth per round", "ice_monster_growth_per_round", true]],
	Dimension.Kind.FORN: [["Chosen bonus", "forn_bonus", true]],
}
## The Ice Monster's editable stats: [label, UnitData property, grows each round?].
const MONSTER_STATS := [["Health", "max_health", true], ["Might", "might", true], ["Celerity", "celerity", true],
		["Insight", "insight", true], ["M.Ward", "might_ward", false], ["C.Ward", "celerity_ward", false],
		["I.Ward", "insight_ward", false], ["Range", "attack_range_cells", false]]
const SIM_FOLDER := "res://tools/sim_results"
const LABEL := Color(0.62, 0.64, 0.72)

## Called after an edit, save or revert, so the rest of the Glossary can redraw.
var on_change: Callable
var _cards: VBoxContainer
var _links: Array = []
var _balance_on := false
var _balance_save: Button
var _balance_revert: Button
var _monster_round := 5   # the display round the Ice Monster's stats are shown at
var _sim: Dictionary = {}   # Dimension name -> {sim, matches, combats, factions: {name: [results]}}
var _sim_loaded := false


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	if BalanceStore.enabled():
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 8)
		add_child(bar)
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(fill)
		_balance_revert = Button.new()
		_balance_revert.text = "Revert"
		_balance_revert.pressed.connect(func(): BalanceStore.revert(); _changed())
		bar.add_child(_balance_revert)
		_balance_save = Button.new()
		_balance_save.pressed.connect(_save)
		bar.add_child(_balance_save)
		var toggle := Button.new()
		toggle.text = "Balance"
		toggle.toggle_mode = true
		toggle.add_theme_color_override("font_pressed_color", Color(1.0, 0.82, 0.29))
		toggle.toggled.connect(func(on: bool): _balance_on = on; refresh())
		bar.add_child(toggle)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_cards = VBoxContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 12)
	scroll.add_child(_cards)
	refresh()


## Redraws every card (after an edit, or when the tab opens).
func refresh() -> void:
	if _cards == null:
		return
	if BalanceStore.enabled() and not _sim_loaded:
		_load_sim()
	if _balance_save != null:
		var pending := BalanceStore.pending()
		_balance_save.text = "Save (%d)" % pending if pending > 0 else "Save"
		_balance_save.disabled = pending == 0
		_balance_revert.disabled = pending == 0
		_balance_save.visible = _balance_on
		_balance_revert.visible = _balance_on
	_links.clear()
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for kind in Dimension.KINDS:
		_cards.add_child(_card(kind))


func _changed() -> void:
	refresh()
	if on_change.is_valid():
		on_change.call()


func _save() -> void:
	var problems := BalanceStore.save()
	if not problems.is_empty():
		push_warning("Balance save problems:\n" + "\n".join(problems))
	_changed()


## One Dimension's card: its board look on the left, its words on the right.
func _card(kind: int) -> Control:
	var back := Dimension.background_color(kind)
	var lines := Dimension.line_color(kind)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = back
	style.border_color = lines
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var look := BoardLook.new()
	look.back = back
	look.lines = lines
	look.custom_minimum_size = Vector2(150, 110)
	look.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(look)
	var text := KeywordLabel.new()   # keywords show their box on hover
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_font_size_override("bold_font_size", 22)
	Keyphrases.style_label(text, 15)
	text.meta_clicked.connect(_on_link.bind(text))
	text.text = _card_text(kind)
	row.add_child(text)
	if kind == Dimension.Kind.CALIL_HOARN:
		var monster := VBoxContainer.new()
		monster.add_theme_constant_override("separation", 4)
		monster.custom_minimum_size = Vector2(250, 0)
		row.add_child(monster)
		var picker := HBoxContainer.new()
		monster.add_child(picker)
		var caption := Label.new()
		caption.text = "Ice Monster at round"
		caption.add_theme_color_override("font_color", lines)
		picker.add_child(caption)
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 20
		spin.value = _monster_round
		spin.value_changed.connect(func(v: float): _monster_round = int(v); refresh.call_deferred())
		picker.add_child(spin)
		var stats := RichTextLabel.new()
		stats.bbcode_enabled = true
		stats.fit_content = true
		stats.scroll_active = false
		stats.add_theme_font_size_override("normal_font_size", 14)
		stats.meta_clicked.connect(_on_link.bind(stats))
		stats.text = _monster_text(lines)
		monster.add_child(stats)
	return panel


func _card_text(kind: int) -> String:
	var lines := Dimension.line_color(kind)
	var out := PackedStringArray()
	var chance := "%d%% chance" % roundi(Dimension.chance(kind) * 100.0)
	if _balance_on:
		var prop: String = DimensionSettings.WEIGHT_PROPS[kind]
		chance = "odds %s  ·  %s" % [BalanceText.link(BalanceStore.make_target(Dimension.settings(), prop), _show(Dimension.settings().get(prop), false), _links), chance]
	out.append("[b][color=#%s]%s[/color][/b]   [color=#%s]%s[/color]" % [lines.to_html(false), Dimension.name_of(kind),
			LABEL.to_html(false), chance])
	out.append("[i][color=#%s]%s[/color][/i]" % [lines.lightened(0.35).to_html(false), Dimension.FLAVOURS[kind]])
	out.append(Keyphrases._format_words(Dimension.effect_text(kind)))
	if _balance_on:
		var parts := PackedStringArray()
		for number in NUMBERS[kind]:
			var target := BalanceStore.make_target(Dimension.settings(), number[1])
			parts.append("%s %s" % [number[0], BalanceText.link(target, _show(BalanceStore.value_of(target), number[2]), _links)])
		out.append("[color=#%s]Numbers:[/color]  %s" % [LABEL.to_html(false), "   ".join(parts)])
	if BalanceStore.enabled():
		out.append(_sim_line(kind))
	return "\n".join(out)


## The Ice Monster's stats at the chosen round (base values as links in Balance mode).
func _monster_text(color: Color) -> String:
	var data := Dimension.ice_monster()
	var scale := 1.0 + Dimension.settings().ice_monster_growth_per_round * (_monster_round - 1)
	var out := PackedStringArray()
	for stat in MONSTER_STATS:
		var base: float = float(data.get(stat[1]))
		var value := base * scale if stat[2] else base
		var line := "[color=#%s]%s[/color]  %s" % [LABEL.to_html(false), stat[0], Dimension._num(roundf(value))]
		if _balance_on:
			var target := BalanceStore.make_target(data, stat[1])
			line += "   [color=#%s]base[/color] %s" % [LABEL.to_html(false), BalanceText.link(target, _show(base, false), _links)]
		out.append(line)
	return "[color=#%s]%s[/color]" % [color.lightened(0.5).to_html(false), "\n".join(out)]


func _on_link(meta: Variant, label: Control) -> void:
	var text := str(meta)
	if not text.begins_with("bal:"):
		return
	var index := int(text.substr(4))
	if index >= 0 and index < _links.size():
		BalanceStore.open_editor(label, _links[index], _changed)


static func _show(value: Variant, percent: bool) -> String:
	if percent:
		return "%s%%" % Dimension._num(float(value) * 100.0)
	return Dimension._num(float(value)) if not value is int else str(value)


# ---------- Sim results ----------

## A line with the newest sim's results in Dimension `kind` (the newest sim that played it).
func _sim_line(kind: int) -> String:
	var gray := LABEL.to_html(false)
	var entry: Dictionary = _sim.get(Dimension.name_of(kind), {})
	if entry.is_empty():
		return "[color=#%s]Last sim: none has played here yet.[/color]" % gray
	var parts := PackedStringArray()
	var names: Array = entry["factions"].keys()
	names.sort()
	for faction in names:
		var results: Array = entry["factions"][faction]
		var total := 0.0
		for r in results:
			total += float(r)
		parts.append("%s %d%%" % [faction, roundi(100.0 * total / results.size())])
	return "[color=#%s]Last sim (%s): %d matches, %.1f combats on average   %s[/color]" % [gray, entry["sim"],
			entry["matches"], float(entry["combats"]) / entry["matches"], "   ".join(parts)]


## For each Dimension, the newest sim folder with matches in it: its matches, their combats
## and each faction's results.
func _load_sim() -> void:
	_sim_loaded = true
	var folders := Array(DirAccess.get_directories_at(SIM_FOLDER)).filter(func(n: String): return n.begins_with("real_"))
	folders.sort()
	folders.reverse()   # names are dated, so newest first
	for folder in folders:
		if _sim.size() >= Dimension.KINDS.size():
			return
		var file := FileAccess.open(SIM_FOLDER.path_join(folder).path_join("matches.jsonl"), FileAccess.READ)
		if file == null:
			continue
		var found := {}
		while not file.eof_reached():
			var line := file.get_line()
			if line.is_empty() or not line.contains("\"dimension\""):
				continue
			var record: Variant = JSON.parse_string(line)
			if not record is Dictionary or not record.has("dimension"):
				continue
			var name: String = record["dimension"]
			if _sim.has(name):
				continue   # a newer sim already covers it
			if not found.has(name):
				found[name] = {"sim": folder.trim_prefix("real_"), "matches": 0, "combats": 0.0, "factions": {}}
			var entry: Dictionary = found[name]
			entry["matches"] += 1
			entry["combats"] += float(record.get("combats", 0))
			for player in record.get("players", []):
				var faction: String = player.get("faction", "?")
				if not entry["factions"].has(faction):
					entry["factions"][faction] = []
				entry["factions"][faction].append(float(player.get("result", 0.0)))
		_sim.merge(found)


## A few hexes in a Dimension's board colours, standing in for its look.
class BoardLook extends Control:
	var back: Color
	var lines: Color

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), back.darkened(0.45))
		var r := 16.0
		var w := sqrt(3.0) * r
		for row in 4:
			for col in 5:
				var center := Vector2(14 + col * w + (w / 2.0 if row % 2 == 1 else 0.0), 16 + row * r * 1.5)
				var points := PackedVector2Array()
				for i in 7:
					var angle := deg_to_rad(60.0 * i - 30.0)
					points.append(center + Vector2(cos(angle), sin(angle)) * r)
				draw_colored_polygon(points.slice(0, 6), back)
				draw_polyline(points, Color(lines, 0.45), 1.5)
