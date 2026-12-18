class_name BalanceText
extends RefCounted
## Text for the Glossary's Balance mode (see BalanceStore): a description with each of its
## numbers shown as the value stored in the data, as a link that opens an editor for it.
## A scaling shows as its share and stat ("80% Might"), an upgrade's Gambit bonus as "+1".
## Numbers a description doesn't mention are listed separately (fields()).
##
## Where a number lives comes from a spec: {"sources": objects to look in, in order,
## "named": {"gambit": obj, ...} for "gambit.damage", "dicts": [[obj, property], ...] for
## Dictionaries looked in first (an upgrade's gambit_bonuses / gambit_overrides, an
## Empowerment's effect_overrides / effect_bonuses)}.

const LINK_COLOR := "#ffd04a"
const CHANGED_COLOR := "#ff9a3c"   # edited, not saved yet


## `text` as BBCode with its numbers as links; each link's target is added to `links`
## (the link's meta is "bal:<index>").
static func render(text: String, spec: Dictionary, links: Array) -> String:
	var out := ""
	var at := 0
	for m in Keyphrases._placeholder_regex().search_all(text):
		out += Keyphrases._format_words(text.substr(at, m.get_start() - at))
		out += _number(m.get_string(1), spec, links)
		at = m.get_end()
	return out + Keyphrases._format_words(text.substr(at))


static func _number(token: String, spec: Dictionary, links: Array) -> String:
	var parts := token.split("|")[0].split("+")
	var pieces := PackedStringArray()
	for i in parts.size():
		var bits := parts[i].split(":")
		var name := bits[0].trim_suffix("%")
		var percent := bits[0].ends_with("%") or i > 0
		var target: Variant = resolve(name, spec)
		if target == null:
			pieces.append("?")
			continue
		var value: Variant = BalanceStore.value_of(target)
		var shown := _show(value, percent)
		if target["key"] != null and target["prop"].ends_with("bonuses"):
			shown = ("+" if float(value) >= 0.0 else "") + shown   # a bonus on top
		if i > 0:
			var word: String = bits[1] if bits.size() > 1 else Keyphrases._stat_word(name)
			shown += " " + word.capitalize()
		pieces.append(link(target, shown, links))
	return " + ".join(pieces)


## A link for `target` showing `shown`, in gold (orange once edited).
static func link(target: Dictionary, shown: String, links: Array) -> String:
	links.append(target)
	var color := CHANGED_COLOR if BalanceStore.is_changed(target) else LINK_COLOR
	return "[url=bal:%d][color=%s]%s[/color][/url]" % [links.size() - 1, color, shown]


## A field's value as the field list shows it: its name when picked from a list.
static func _shown(target: Dictionary) -> String:
	var named := BalanceStore.choice_name(target)
	return named if named != "" else _show(BalanceStore.value_of(target), false)


static func _show(value: Variant, percent: bool) -> String:
	if value is bool:
		return "true" if value else "false"
	if percent:
		return Keyphrases._number(float(value) * 100.0) + "%"
	return Keyphrases._number(float(value))


## Where the number `name` ("damage", "gambit.damage") lives, as a BalanceStore target, or null.
static func resolve(name: String, spec: Dictionary) -> Variant:
	var parts := name.split(".")
	var candidates: Array = spec.get("sources", [])
	var named: Dictionary = spec.get("named", {})
	if parts.size() > 1 and named.has(parts[0]):
		candidates = [named[parts[0]]]
		name = parts[1]
	else:
		for pair in spec.get("dicts", []):
			var dict: Variant = pair[0].get(pair[1]) if pair[0] != null else null
			if dict is Dictionary and dict.has(name):
				return BalanceStore.make_target(pair[0], pair[1], name)
	for source in candidates:
		if source is Object and name in source:
			var value: Variant = source.get(name)
			if value is float or value is int or value is bool:
				return BalanceStore.make_target(source, name)
	return null


## Every number on `objects` that `links` doesn't already show, one line each, as links:
## "Popping · Cast Time 0.6". Empty if there are none.
static func fields(objects: Array, links: Array) -> String:
	var shown := {}
	for target in links:
		shown[BalanceStore._id(target)] = true
	var lines := PackedStringArray()
	for obj in objects:
		if obj == null:
			continue
		var label := label_of(obj)
		for prop in BalanceStore.numeric_props(obj):
			var target := BalanceStore.make_target(obj, prop)
			if shown.has(BalanceStore._id(target)):
				continue
			shown[BalanceStore._id(target)] = true
			lines.append("[color=#9a9aa8]%s ·[/color] %s %s" % [label, prop.capitalize(), link(target, _shown(target), links)])
	return "\n".join(lines)


## A short name for a Resource in the field list: its ability or item name, else its class.
static func label_of(obj: Object) -> String:
	for prop in ["gambit_name", "passive_name", "upgrade_name", "keepsake_name", "ascension_name", "display_name"]:
		if prop in obj and str(obj.get(prop)) != "":
			return str(obj.get(prop)).capitalize() if prop == "display_name" else str(obj.get(prop))
	var script: Script = obj.get_script()
	if script != null and script.get_global_name() != "":
		return String(script.get_global_name()).capitalize()
	return obj.get_class()
