class_name KeywordBook
extends RefCounted
## What each keyword means, for players who don't know yet. Keyphrases marks every keyword
## in a description with a [hint] holding its definition: the text gets a dotted underline,
## and hovering it shows the definition. A KeywordLabel shows that as a box (the keyword's
## icon and name in its colour, then the definition); any other RichTextLabel shows the plain
## definition. Popups that can't be moused over (shop and item tips, upgrade tooltips) put a
## box for each of their keywords beside them instead (column_for).
##
## Keys are Keyphrases' phrase keys, plus "hyper" and "uber" for the Wrack levels.

const BOX_WIDTH := 240.0
const BOX_COLOR := Color(0.09, 0.09, 0.11, 0.97)
const BOX_BORDER := Color(0.38, 0.38, 0.44)

## key -> [name, definition]. Definitions must not contain double quotes or square brackets
## (they sit inside a [hint="..."] tag).
const ENTRIES := {
	"grit": ["Grit", "X% of each hit you take is spread over 4 seconds. Grit over 100 gives 10 max health per point."],
	"scar": ["Scar", "Every 4 seconds, heal for X% of the damage you took during that time."],
	"vampirism": ["Vampirism", "Heal for X% of the damage you deal."],
	"swiftness": ["Swiftness", "Attack while casting your Gambit, and playing it doesn't reset your attack cooldown. Extra instances: +20 Celerity each."],
	"spellwrack": ["Spellwrack", "Your Gambit damage can Wrack. Extra instances: +20% Gambit Wrack Damage each."],
	"immovability": ["Immovability", "Crowd control and debuffs on you are 1% shorter per point. At 100: immune, and +0.5 to every Ward per point over."],
	"voltage": ["Voltage", "Each stack gives +2 Celerity and Insight. Lost right after you play your Gambit."],
	"bleed": ["Bleed", "Adds to a pool that deals a quarter of what's left as Pure Damage every second."],
	"silence": ["Silence", "Can't cast its Gambit or gain Charge."],
	"coil": ["Coil", "Hindered, and can't move or cast its Gambit. It still gains Charge."],
	"knockup": ["Knock-up", "Thrown into the air: can't move, attack or cast until it lands."],
	"stun": ["Stun", "Can't move, attack or cast."],
	"hinder": ["Hinder", "Lowers Might, Celerity and Insight by a share for a while."],
	"wrack": ["Wrack", "The hit is multiplied by 1 + Wrack Damage. Wrack Chance over 100% can Hyper-Wrack."],
	"hyper": ["Hyper-Wrack", "Wracks twice: multiplied by 1 + Wrack Damage two times."],
	"uber": ["Uber-Wrack", "Wracks three times: multiplied by 1 + Wrack Damage three times."],
	"pure": ["Pure Damage", "Ignores Wards and can't be dodged or reduced. Only Shields absorb it."],
	"beam": ["Beam", "Hits its target 4 times per attack. While it stays on one target, its damage (or shielding) grows by its Ramp Speed (5% a second) up to its Max Ramp (+100%). A new target resets the ramp and takes 2/3 of an attack to lock onto."],
	"revive": ["Reconstruct", "Comes back after dying with some health, then loses more health every second until it dies again."],
	"starburn": ["Starburn", "Deals Insight damage that ramps up over its duration, then pops for a burst of Pure Damage."],
	"hiteffect": ["Hit Effect", "An extra effect that triggers each time the attack hits."],
	"construct": ["Construct", "A unit that didn't start combat on the board (a summon or copy), or that was Reconstructed."],
	"kill": ["Kill", "This unit's damage (attack, Gambit or anything of its own) landed the final blow on an enemy."],
	"takedown": ["Takedown", "An enemy died within 3 seconds of this unit damaging it. A Kill is a Takedown too."],
	"monovirus": ["Mono-Virus", "Each stack deals 1% of max health (at least 20) as Pure Damage every second for the rest of combat. Stacks have no limit."],
	"slaked": ["Slaked", "Murderworld: each stack raises Might, Celerity and Insight and lowers each Ward, for the rest of the match."],
	"determination": ["Determination", "Grows as the unit loses health, from nothing at full health to its full value at 25% health or below."],
	"reave": ["Reave", "Receives X% less healing and shielding. Reaves add together, but past 50% each extra point counts for less."],
	"bolster": ["Bolster", "Raises Wards during combat, by a flat amount or a percent."],
	"break": ["Break", "Lowers Wards during combat, by a flat amount or a percent."],
	"gambit_power": ["Gambit Power", "Your Gambit's damage, healing, shielding, buff and debuff durations, and its summons' attributes and Wards are X% higher."],
	"parry": ["Parry", "Takes only 25% of the strike's damage and reflects the rest back at the sender."],
	"overhealth": ["Overhealth", "Increases current and max health for the rest of combat."],
	"sap": ["Sap", "Steal some of a stat: the target loses it and you gain it for the rest of combat."],
	"orders": ["Orders", "An ally is commanded to act, such as attacking a chosen enemy."],
	"charm": ["Charm", "Ordered to attack its own allies for a duration."],
	"lovebugs": ["Lovebugs", "Two allies bonded by Matrimite. Effects that target Lovebugs affect both."],
}

static var _by_definition := {}   # definition -> key, built the first time it's needed
static var _hint_regex: RegEx


## The keyword key for a keyphrase match, or "" if that keyphrase isn't a keyword.
## `phrase_key` is Keyphrases' key (a String, or a Shard.Kind for the Shard stats).
static func key_for(phrase_key, matched: String) -> String:
	if phrase_key is int:
		if phrase_key != Shard.Kind.WRACK:
			return ""
		var lower := matched.to_lower()
		if lower.begins_with("uber"):
			return "uber"
		if lower.begins_with("hyper"):
			return "hyper"
		# Wrack Chance and Wrack Damage are stats, not the keyword.
		return "" if lower.ends_with("chance") or lower.ends_with("damage") else "wrack"
	return phrase_key if ENTRIES.has(phrase_key) else ""


static func definition(key: String) -> String:
	return ENTRIES[key][1] if ENTRIES.has(key) else ""


## The key whose definition is `text`, or "" (another [hint], like a Ward's).
static func key_of_definition(text: String) -> String:
	if _by_definition.is_empty():
		for key in ENTRIES:
			_by_definition[ENTRIES[key][1]] = key
	return _by_definition.get(text, "")


## Every keyword marked in `bbcode`, in the order they first appear.
static func keys_in(bbcode: String) -> Array[String]:
	if _hint_regex == null:
		_hint_regex = RegEx.create_from_string("\\[hint=\"([^\"]*)\"\\]")
	var keys: Array[String] = []
	for m in _hint_regex.search_all(bbcode):
		var key := key_of_definition(m.get_string(1))
		if key != "" and not keys.has(key):
			keys.append(key)
	return keys


## A keyword's box: its icon and name in its colour, then its definition.
static func make_box(key: String) -> PanelContainer:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BOX_COLOR
	style.border_color = BOX_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(column)
	var look := Keyphrases.keyword_look(key)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	if look["icon"] != "":
		var icon := TextureRect.new()
		icon.texture = load(look["icon"])
		icon.custom_minimum_size = Vector2(14, 14)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(icon)
	var name_label := Label.new()
	name_label.text = ENTRIES[key][0]
	name_label.add_theme_color_override("font_color", look["color"])
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(name_label)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.custom_minimum_size = Vector2(BOX_WIDTH, 0)
	text.add_theme_font_size_override("normal_font_size", 12)
	text.add_theme_font_size_override("bold_font_size", 12)
	# Coloured keyphrases, but no hints of its own (a box doesn't explain other keywords).
	text.text = _strip_hints(Keyphrases.format(ENTRIES[key][1])).replace("[/hint]", "")
	_measure(text)
	column.add_child(text)
	return box


## A column of boxes for every keyword in `bbcode`, or null if it has none. For popups the
## mouse can't reach.
static func column_for(bbcode: String) -> VBoxContainer:
	var keys := keys_in(bbcode)
	if keys.is_empty():
		return null
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key in keys:
		column.add_child(make_box(key))
	return column


static func _strip_hints(bbcode: String) -> String:
	if _hint_regex == null:
		_hint_regex = RegEx.create_from_string("\\[hint=\"([^\"]*)\"\\]")
	return _hint_regex.sub(bbcode, "", true)


## A fit-content label only knows its height once it's in the tree, and tooltips are placed
## by their size when they open, so measure it now (as RichTooltipButton does).
static func _measure(label: RichTextLabel) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	label.size = Vector2(label.custom_minimum_size.x, 0)
	root.add_child(label)
	label.custom_minimum_size.y = label.get_content_height()
	root.remove_child(label)
