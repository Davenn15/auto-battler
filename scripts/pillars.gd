class_name Pillars
## Each faction's five main mechanics ("pillars"), with their icons (hex badges), and which
## of a unit's abilities touch them. A unit's Passive, Gambit or upgrade touches a pillar if
## its description mentions it (see PATTERN); only the unit's own faction's pillars count.

const ICON_DIR := "res://assets/icons/pillars/"
## {name, faction, icon file, colour (the icon's glyph), PATTERN (case-insensitive regex)}
const LIST := [
	{"name": "Glory", "faction": "Sword Court", "icon": "glory", "color": Color("f2d36b"), "pattern": "glory"},
	{"name": "Shields", "faction": "Sword Court", "icon": "shields", "color": Color("9fc6e8"), "pattern": "shield"},
	{"name": "Parry", "faction": "Sword Court", "icon": "reflecting", "color": Color("ff9a5a"), "pattern": "\\bparr(?:y|ies|ied|ying)\\b"},
	{"name": "Permanent Stats", "faction": "Sword Court", "icon": "permanent_stats", "color": Color("8fd17a"), "pattern": "rest of combat|permanent"},
	{"name": "Bleed", "faction": "Sword Court", "icon": "bleed", "color": Color("e05050"), "pattern": "bleed"},
	{"name": "Wracks", "faction": "Sword Court", "icon": "wracks", "color": Color("a070e0"), "pattern": "wrack"},
	{"name": "Determination", "faction": "Sword Court", "icon": "determination", "color": Color("ff9a3d"), "pattern": "determination|the lower (?:his|her|its|[\\w-]+'s) health|as (?:his|her|its) health falls"},
	{"name": "Mono-Virus", "faction": "Obelisk", "icon": "mono_virus", "color": Color("bf59ff"), "pattern": "mono-virus"},
	{"name": "Keepsakes", "faction": "Obelisk", "icon": "keepsakes", "color": Color("e8a0e0"), "pattern": "keepsake"},
	{"name": "Constructs", "faction": "Obelisk", "icon": "constructs", "color": Color("c0c8d8"), "pattern": "construct|summon"},
	{"name": "Voltage", "faction": "Obelisk", "icon": "voltage", "color": Color("9e4dff"), "pattern": "voltage"},
	{"name": "Beams", "faction": "Obelisk", "icon": "beams", "color": Color("7fe9ff"), "pattern": "\\bbeams?\\b"},
	{"name": "Coils", "faction": "Obelisk", "icon": "coils", "color": Color("c9c9d1"), "pattern": "\\bcoil(?:s|ed|ing)?\\b"},
	{"name": "Regeneration", "faction": "Obelisk", "icon": "regeneration", "color": Color("5fe08a"), "pattern": "regenerat|health regen"},
	{"name": "Sap", "faction": "Admonistration", "icon": "sap", "color": Color("b48ae0"), "pattern": "\\bsap(?:s|ped|ping)?\\b"},
	{"name": "Reserve", "faction": "Admonistration", "icon": "reserve", "color": Color("c0c0c8"), "pattern": "\\breserve\\b"},
	{"name": "Overhealth", "faction": "Admonistration", "icon": "overhealth", "color": Color("a05ae0"), "pattern": "\\boverhealth\\b"},
	{"name": "Reave", "faction": "Admonistration", "icon": "reave", "color": Color("e05068"), "pattern": "\\breav(?:e|es|ed|ing)\\b"},
	{"name": "Orders", "faction": "Admonistration", "icon": "orders", "color": Color("e8d6a8"), "pattern": "\\border(?:s|ed|ing)?\\b"},   # forcing other units to act
	{"name": "Break", "faction": "Admonistration", "icon": "break", "color": Color("e8a060"), "pattern": "\\bbr(?:eak|eaks|eaking|oken)\\b"},
]

## Corrections to the keyword guesses: file (a unit's, an upgrade's or an Ascension's .tres)
## -> pillar names it touches even though its text doesn't say so. Every OB summon and
## Reconstruct makes Constructs.
const EXTRA := {
	"res://data/ascensions/obelisk/replication_feed.tres": ["Keepsakes"],   # it gives Shards
	"res://data/ascensions/obelisk/spawn_protocol.tres": ["Constructs"],   # it makes Replicants
	"res://data/ascensions/obelisk/mortar_uplink.tres": ["Constructs"],   # a Mortar drone
	"res://data/ascensions/obelisk/twin_boot.tres": ["Constructs"],   # a copy of the unit
	"res://data/units/obelisk/tier 3/repl_k8r/repl_k8r.tres": ["Constructs"],   # Replication Seed
	"res://data/units/obelisk/tier 3/repl_k8r/upgrades/a_path/repl_a1.tres": ["Constructs"],
	"res://data/units/obelisk/tier 3/repl_k8r/upgrades/b_path/repl_b.tres": ["Constructs"],   # Duplicate
	"res://data/units/obelisk/tier 1/recycloid/upgrades/b_path/recycloid_b.tres": ["Constructs"],   # Repurposed
	"res://data/units/obelisk/tier 4/fault/upgrades/a_path/seg_a.tres": ["Constructs"],   # Forked
}

static var _regexes := {}


## `found` plus `file`'s EXTRA pillars, each once, in LIST order.
static func _with_extra(found: Array, file: String) -> Array:
	var names := {}
	for pillar in found:
		names[pillar["name"]] = true
	for name in EXTRA.get(file.get_slice("::", 0), []):
		names[name] = true
	return LIST.filter(func(p): return names.has(p["name"]))


## Its hex badge: outlined in its faction's colour, or in red (`from_upgrade`) for one a unit
## only gets from an upgrade.
static func icon_path(pillar: Dictionary, from_upgrade := false) -> String:
	return ICON_DIR + pillar["icon"] + ("_upgrade" if from_upgrade else "") + ".svg"


## The pillars of `faction` ("" for every faction's) that `text` mentions, in LIST order.
static func in_text(text: String, faction: String) -> Array:
	var found := []
	for pillar in LIST:
		if faction != "" and pillar["faction"] != faction:
			continue
		if not _regexes.has(pillar["name"]):
			var regex := RegEx.new()
			regex.compile("(?i)" + pillar["pattern"])
			_regexes[pillar["name"]] = regex
		if (_regexes[pillar["name"]] as RegEx).search(text) != null:
			found.append(pillar)
	return found


## The pillars `data` touches without any upgrade: its Passives and its base Gambit.
static func of_unit(data: UnitData) -> Array:
	var text := ""
	for passive in data.passives:
		if passive != null:
			text += passive.description + "\n"
	if data.gambit != null:
		text += data.gambit.description
	if data.second_gambit != null:
		text += "\n" + data.second_gambit.description
	return _with_extra(in_text(text, MatchRules.faction_of(data)), data.resource_path)


## The pillars `upgrade` brings that the unit doesn't already touch.
static func of_upgrade(data: UnitData, upgrade: Upgrade) -> Array:
	if upgrade == null:
		return []
	var own := of_unit(data).map(func(p): return p["name"])
	var text := upgrade.description
	if data.second_gambit != null:   # Dorrigan: her new Gambits' own texts count too
		for g in [upgrade.gambit, upgrade.second_gambit]:
			if g != null:
				text += "\n" + g.description
	var found := _with_extra(in_text(text, MatchRules.faction_of(data)), upgrade.resource_path)
	return found.filter(func(p): return not own.has(p["name"]))


## The pillars `ascension` touches: its faction's (`pool`), or any faction's for a Neutral
## one (pool ""), going by its description.
static func of_ascension(ascension: Ascension, pool: String) -> Array:
	var file := ascension.resource_path
	if file == "" or "::" in file:   # a family's version: its family's file
		var root := ascension.family_root()
		if root != null:
			file = root.resource_path
	var text := ascension.description
	for quest in ascension.quests:   # Glorious Quest: its quests' texts count too
		if quest != null:
			text += "\n" + quest.description
	return _with_extra(in_text(text, pool), file)


## The pillars `data` only gets from its upgrades (any path), each once, in LIST order.
static func of_upgrades(data: UnitData) -> Array:
	var names := {}
	for path in data.upgrades:
		if path == null:
			continue
		for upgrade in [path] + Array(path.next_choices):
			for pillar in of_upgrade(data, upgrade):
				names[pillar["name"]] = true
	return LIST.filter(func(p): return names.has(p["name"]))


## BBCode icons for `pillars`, `size` pixels square, each with its name on hover.
static func icons_bbcode(pillars: Array, size: int) -> String:
	var out := ""
	for pillar in pillars:
		out += " [hint=%s][img=%dx%d]%s[/img][/hint]" % [pillar["name"], size, size, icon_path(pillar)]
	return out
