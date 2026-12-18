class_name AscensionTierLook
extends RefCounted
## Every Ascension's one fixed tier and its colour, for outlines everywhere it's shown
## (Glossary cards, Encounter cards, the badges by the health bars, the combat intro): a
## 1px outline in the tier's colour with a small numeral chip in the top-right corner.
## A Hero Ascension's tier is its unit's (a duo's highest); any other's is its own Tier
## (a family version's is the tier that version is offered at).

const COLORS := {1: Color("5cc85a"), 2: Color("4a90e2"), 3: Color("a070e0"), 4: Color("e05050")}
const CHIP_INK := Color(0.08, 0.09, 0.1)
const CHIP_FONT := 11


static func tier_of(ascension: Ascension) -> int:
	if ascension.is_hero():
		var tier := 0
		for data in ascension.affected_units:
			if data != null:
				tier = maxi(tier, data.tier)
		if tier > 0:
			return tier
	return clampi(ascension.tier, 1, 4)


static func color_of(ascension: Ascension) -> Color:
	return COLORS[tier_of(ascension)]


## Draws a row of tier chips, one per tier in `tiers` (lowest first, left to right), in
## `control`'s top-right corner, like add_chip's (a family card). Returns the row's width.
static func add_chips(control: Control, tiers: Array) -> float:
	var font := control.get_theme_default_font()
	var widths: Array = tiers.map(func(t): return font.get_string_size(Ascension.NUMERALS[t],
			HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT).x + 10.0)
	var total := 0.0
	for w in widths:
		total += w + 2.0
	control.draw.connect(func():
		var x := control.size.x - total + 2.0
		for i in tiers.size():
			var chip := Rect2(Vector2(x, 0.0), Vector2(widths[i], CHIP_FONT + 4.0))
			var style := StyleBoxFlat.new()
			style.bg_color = COLORS[tiers[i]]
			style.corner_radius_bottom_left = 4
			style.corner_radius_bottom_right = 0 if i == tiers.size() - 1 else 4
			style.corner_radius_top_right = 4 if i == tiers.size() - 1 else 0
			control.draw_style_box(style, chip)
			control.draw_string(font, Vector2(chip.position.x + 5.0, chip.position.y + CHIP_FONT + 1.0),
					Ascension.NUMERALS[tiers[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT, CHIP_INK)
			x += widths[i] + 2.0)
	control.queue_redraw()
	return total


## Draws the tier chip (the numeral on a tier-coloured tab) in `control`'s top-right corner,
## over its outline, every time it redraws.
static func add_chip(control: Control, ascension: Ascension) -> void:
	add_tier_chip(control, tier_of(ascension))


## The same chip for any tier (1-4): shop unit tiles use it too.
static func add_tier_chip(control: Control, tier: int) -> void:
	tier = clampi(tier, 1, 4)
	control.draw.connect(func():
		var text: String = Ascension.NUMERALS[tier]
		var font := control.get_theme_default_font()
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT)
		var chip := Rect2(Vector2(control.size.x - text_size.x - 10.0, 0.0), Vector2(text_size.x + 10.0, CHIP_FONT + 4.0))
		var style := StyleBoxFlat.new()
		style.bg_color = COLORS[tier]
		style.corner_radius_top_right = 4
		style.corner_radius_bottom_left = 4
		control.draw_style_box(style, chip)
		control.draw_string(font, Vector2(chip.position.x + 5.0, chip.position.y + CHIP_FONT + 1.0), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT, CHIP_INK))
	control.queue_redraw()
