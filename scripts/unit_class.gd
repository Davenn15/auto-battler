class_name UnitClass
extends RefCounted
## A unit's class label, shown as three chips: its damage type, its range and its class
## (UnitData.damage_label, attack_range_cells and unit_class). Each chip explains itself on
## hover. The shop tile uses short forms ("INS", "RNG"); hover boxes and the Glossary spell
## them out.

const CLASSES := ["", "Tank", "Fighter", "Carry", "Assassin", "Caster", "Support", "Specialist"]
const DAMAGE := ["Might", "Insight", "Celerity", "Mixed"]
const DAMAGE_SHORT := ["MIG", "INS", "CEL", "MIX"]
const RANGES := ["Melee", "Close-Range", "Ranged"]
const RANGES_SHORT := ["MEL", "CLS", "RNG"]
const RANGE_ICON_DIR := "res://assets/icons/range/"
## The names the balance editor offers for UnitData.unit_class and damage_label, in their order.
const CLASS_CHOICES := ["None", "Tank", "Fighter", "Carry", "Assassin", "Caster", "Support", "Specialist"]
const DAMAGE_CHOICES := ["Auto", "Might", "Insight", "Celerity", "Mixed"]
## The order the balance editor lists DAMAGE_CHOICES in (indexes): Might, Celerity, Insight.
const DAMAGE_MENU_ORDER := [0, 1, 3, 2, 4]

## Hover text for each word (drafts, for the user to edit).
const MEANINGS := {
	"Might": "Deals mostly Might damage.",
	"Insight": "Deals mostly Insight damage.",
	"Celerity": "Deals mostly Celerity damage.",
	"Mixed": "Deals a mix of damage types.",
	"Melee": "Attacks from an adjacent hex.",
	"Close-Range": "Attacks from 2 hexes away.",
	"Ranged": "Attacks from 3 or more hexes away.",
	"Tank": "Built to soak damage and hold the front line.",
	"Fighter": "Durable and damaging: trades blows up front.",
	"Carry": "The army's main damage dealer.",
	"Assassin": "Reaches and kills key enemies quickly.",
	"Caster": "Does most of its work through its Gambit.",
	"Support": "Helps its allies with healing, shields or buffs.",
	"Specialist": "Plays a unique role or bends the rules.",
}
const MIXED_COLOR := Color("d0a8ff")
const GREY_CHIP := Color(0.23, 0.23, 0.28)
const GREY_TEXT := Color(0.86, 0.86, 0.9)


## Index into DAMAGE: the unit's damage_label, or its attack type when that's Auto.
static func damage_of(data: UnitData) -> int:
	if data.damage_label > 0 and data.damage_label <= DAMAGE.size():
		return data.damage_label - 1
	return clampi(data.attack_damage_type, 0, 2)   # attack types: Might, Insight, Celerity


## Index into RANGES from its range: 1 cell Melee, 2 Close-Range, 3 or more Ranged.
static func range_of(data: UnitData) -> int:
	return clampi(data.attack_range_cells - 1, 0, 2)


static func damage_color(index: int) -> Color:
	match index:
		0: return Keyphrases.color_of(Shard.Kind.MIGHT)
		1: return Keyphrases.color_of(Shard.Kind.INSIGHT)
		2: return Keyphrases.color_of(Shard.Kind.CELERITY)
	return MIXED_COLOR


## The range chip's icon: a sword for melee, otherwise a bow with a pip per cell of range.
static func range_icon(data: UnitData) -> String:
	var cells := clampi(data.attack_range_cells, 1, 6)
	return RANGE_ICON_DIR + ("melee.svg" if cells == 1 else "bow_%d.svg" % cells)


## The damage type's stat icon, or "" for Mixed (no icon yet).
static func damage_icon(index: int) -> String:
	match index:
		0: return Keyphrases.icon_path(Shard.Kind.MIGHT)
		1: return Keyphrases.icon_path(Shard.Kind.INSIGHT)
		2: return Keyphrases.icon_path(Shard.Kind.CELERITY)
	return ""


## The three chips' [word, short form, chip colour, text colour, icon path or ""]; just two
## when the unit has no class yet. The shop tile shows a chip's icon in place of its short form.
static func chips(data: UnitData) -> Array:
	var damage := damage_of(data)
	var tint := damage_color(damage)
	var out := [[DAMAGE[damage], DAMAGE_SHORT[damage], tint.darkened(0.62), tint.lightened(0.25), damage_icon(damage)],
			[RANGES[range_of(data)], RANGES_SHORT[range_of(data)], GREY_CHIP, GREY_TEXT, range_icon(data)]]
	if data.unit_class > 0 and data.unit_class < CLASSES.size():
		var word: String = CLASSES[data.unit_class]
		out.append([word, word.to_upper(), GREY_CHIP, GREY_TEXT, ""])
	return out


## The chips as BBCode for a RichTextLabel (hover boxes, the Glossary): each word on its
## chip colour, its meaning on hover.
static func bbcode(data: UnitData) -> String:
	var parts := PackedStringArray()
	for chip in chips(data):
		var icon := "" if chip[4] == "" else "[img=%dx%d]%s[/img] " % [_icon_width(chip[4], Keyphrases.ICON_SIZE), Keyphrases.ICON_SIZE, chip[4]]
		parts.append("[hint=\"%s\"][bgcolor=#%s][color=#%s] %s%s [/color][/bgcolor][/hint]" % [str(MEANINGS.get(chip[0], "")).replace("\"", "'"),
				(chip[2] as Color).to_html(false), (chip[3] as Color).to_html(false), icon, chip[0]])
	return " ".join(parts)


## The chips as small controls for a shop tile: the damage and range chips on one row and the
## class under them, in the short forms, each with its meaning as a tooltip.
static func tile_chips(data: UnitData, font_size := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var list := chips(data)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	for i in list.size():
		var row: HBoxContainer = top
		if i == 2:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(row)
		row.add_child(_chip(list[i], font_size, true))
	return box


## The chips in one row, spelled out (the Glossary page).
static func chip_row(data: UnitData, font_size := 11) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for chip in chips(data):
		row.add_child(_chip(chip, font_size, false))
	return row


static func _chip(chip: Array, font_size: int, short: bool) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = chip[2]
	style.set_corner_radius_all(2)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", style)
	panel.tooltip_text = "%s: %s" % [chip[0], MEANINGS.get(chip[0], "")]
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	if chip[4] != "":   # the stat icon: alone on a shop tile, before the word elsewhere
		var icon := TextureRect.new()
		icon.texture = load(chip[4])
		var tall := font_size + (5 if short else 3)   # a little bigger on shop tiles, so the pips read
		icon.custom_minimum_size = Vector2(_icon_width(chip[4], tall), tall)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		if short:
			return panel
	var label := Label.new()
	label.text = chip[1] if short else chip[0]
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", chip[3])
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return panel


## How wide `path`'s icon is at `height`, keeping its shape (the bows widen with range).
static func _icon_width(path: String, height: int) -> int:
	var texture: Texture2D = load(path)
	if texture == null or texture.get_height() == 0:
		return height
	return roundi(height * float(texture.get_width()) / texture.get_height())
