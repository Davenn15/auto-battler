class_name FactionFont
extends RefCounted
## Each faction's own font for unit names and Ascension names, so the factions read apart
## at a glance: Sword Court in Cinzel (engraved Roman capitals), Obelisk in Orbitron
## (geometric sci-fi), both bold. Neutral and other factions keep the normal font.
## Only names and titles use them; descriptions stay in the normal font.

## Their weight (both are variable fonts): bold.
const WEIGHT := 700

## Its font for Labels: the typeface at Weight (a FontVariation).
const FONTS := {
	"Sword Court": "res://assets/fonts/sword_court_title.tres",
	"Obelisk": "res://assets/fonts/obelisk_title.tres",
}
## Its typeface for BBCode, given the weight there: a RichTextLabel's [font] tag ignores a
## FontVariation's weight, so it's set in the tag.
const FACES := {
	"Sword Court": "res://assets/fonts/Cinzel.ttf",
	"Obelisk": "res://assets/fonts/Orbitron.ttf",
}


## `faction`'s font ("Sword Court"), or null for one without its own.
static func of(faction: String) -> Font:
	return load(FONTS[faction]) if FONTS.has(faction) else null


## `text` in `faction`'s font, as BBCode for a RichTextLabel. Put it inside any [b] (an
## outer [font] would lose to [b]'s bold font). Unchanged for a faction without one.
static func bbcode(text: String, faction: String) -> String:
	return "[font name=%s opentype_variation=wght=%d]%s[/font]" % [FACES[faction], WEIGHT, text] if FACES.has(faction) else text


## A unit's name in its faction's font (BBCode).
static func unit_bbcode(data: UnitData, text: String = "") -> String:
	if text == "":
		text = data.get_title() if data != null else ""
	return bbcode(text, MatchRules.faction_of(data)) if data != null and data.resource_path != "" else text


## An Ascension's name (or its family's) in its pool's font (BBCode); Neutral ones unchanged.
static func ascension_bbcode(ascension: Ascension, text: String = "") -> String:
	if text == "":
		text = ascension.get_display_name()
	return bbcode(text, ascension.faction_name()) if ascension != null else text


## Sets a Label's (or Button's) font to `faction`'s; leaves it alone for one without its own.
static func apply(control: Control, faction: String) -> void:
	var font := of(faction)
	if font != null:
		control.add_theme_font_override("font", font)
