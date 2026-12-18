class_name BalanceStore
extends RefCounted
## The developer-only balance editor's edits (the Glossary's Balance mode and Balance tab).
## Only when running from the project (the editor build): exported builds never show it,
## and their data is read-only anyway.
##
## An edit is a target: {"obj": a Resource, "prop": its property, "key": a Dictionary key
## when the property is a Dictionary (an upgrade's Gambit bonuses), else null}. Edits change
## the shared Resource at once (descriptions show them); save() writes them into the .tres
## files by patching only the changed lines, so diffs show just the numbers that changed.

static var _originals := {}   # target id -> [target, original value]


## True when the balance editor is available: running from the project, not an export.
static func enabled() -> bool:
	return OS.has_feature("editor")


static func value_of(target: Dictionary) -> Variant:
	var value: Variant = target["obj"].get(target["prop"])
	if target["key"] != null:
		return (value as Dictionary).get(target["key"])
	return value


static func set_value(target: Dictionary, value: Variant) -> void:
	var id := _id(target)
	if not _originals.has(id):
		_originals[id] = [target, value_of(target)]
	if target["key"] != null:
		var dict: Dictionary = target["obj"].get(target["prop"])
		dict[target["key"]] = value
	else:
		target["obj"].set(target["prop"], value)
	if is_same(value_of(target), _originals[id][1]) or value_of(target) == _originals[id][1]:
		_originals.erase(id)   # back to how it was: not an edit any more


## How many values differ from the files.
static func pending() -> int:
	return _originals.size()


static func is_changed(target: Dictionary) -> bool:
	return _originals.has(_id(target))


## Puts every unsaved value back.
static func revert() -> void:
	for id in _originals.keys():
		var entry: Array = _originals[id]
		var target: Dictionary = entry[0]
		if target["key"] != null:
			(target["obj"].get(target["prop"]) as Dictionary)[target["key"]] = entry[1]
		else:
			target["obj"].set(target["prop"], entry[1])
	_originals.clear()


## Writes every edit into its .tres file. Returns a list of problems (empty when all saved).
static func save() -> PackedStringArray:
	var problems := PackedStringArray()
	var by_file := {}   # file path -> [target, ...]
	for id in _originals:
		var target: Dictionary = _originals[id][0]
		var path: String = (target["obj"] as Resource).resource_path
		if path == "":
			problems.append("%s: made in code, not from a file" % target["prop"])
			continue
		var file := path.get_slice("::", 0)
		if not by_file.has(file):
			by_file[file] = []
		by_file[file].append(target)
	for file in by_file:
		var text := FileAccess.get_file_as_string(file)
		if text == "":
			problems.append("%s: couldn't read it" % file)
			continue
		for target in by_file[file]:
			var patched := _patch(text, target)
			if patched == "":
				problems.append("%s: couldn't find %s" % [file.get_file(), target["prop"]])
			else:
				text = patched
		var out := FileAccess.open(file, FileAccess.WRITE)
		if out == null:
			problems.append("%s: couldn't write it" % file)
			continue
		out.store_string(text)
		out.close()
	if problems.is_empty():
		_originals.clear()
	return problems


## `text` with `target`'s value written in, or "" if its place can't be found.
static func _patch(text: String, target: Dictionary) -> String:
	var obj: Resource = target["obj"]
	var path := obj.resource_path
	var block_id := path.get_slice("::", 1) if path.contains("::") else ""
	var lines := text.split("\n")
	var start := -1
	for i in lines.size():
		var line := lines[i]
		if block_id == "" and line.begins_with("[resource]"):
			start = i
			break
		if block_id != "" and line.begins_with("[sub_resource") and line.contains('id="%s"' % block_id):
			start = i
			break
	if start < 0:
		return ""
	var end := lines.size()
	for i in range(start + 1, lines.size()):
		if lines[i].begins_with("["):
			end = i
			break
	var prop: String = target["prop"]
	var value: Variant = value_of(target)
	if target["key"] != null:
		# A Dictionary entry: change `"key": number` inside that property's literal.
		var key_text := '"%s":' % str(target["key"])
		var inside := false
		for i in range(start + 1, end):
			if lines[i].begins_with(prop + " = "):
				inside = true
			if inside and lines[i].contains(key_text):
				var at := lines[i].find(key_text) + key_text.length()
				var rest := lines[i].substr(at)
				var number := RegEx.create_from_string("^\\s*-?[0-9.eE+-]+").search(rest)
				if number == null:
					return ""
				lines[i] = lines[i].substr(0, at) + " " + var_to_str(value) + rest.substr(number.get_end())
				return "\n".join(lines)
			if inside and lines[i].begins_with("})"):
				break
		return ""
	var written := "%s = %s" % [prop, var_to_str(value)]
	for i in range(start + 1, end):
		if lines[i].begins_with(prop + " = "):
			lines[i] = written
			return "\n".join(lines)
	# Not in the file yet (it was the default): add it after the script line.
	var insert_at := start + 1
	for i in range(start + 1, end):
		if lines[i].begins_with("script = "):
			insert_at = i + 1
			break
	lines.insert(insert_at, written)
	return "\n".join(lines)


static func _id(target: Dictionary) -> String:
	return "%d:%s:%s" % [target["obj"].get_instance_id(), target["prop"], str(target["key"])]


static func make_target(obj: Object, prop: String, key: Variant = null) -> Dictionary:
	return {"obj": obj, "prop": prop, "key": key}


## The names for a value picked from a list (a unit's class and damage label), or [] for a
## plain number.
static func choices_of(target: Dictionary) -> Array:
	if target["obj"] is UnitData and target["key"] == null:
		match target["prop"]:
			"unit_class": return UnitClass.CLASS_CHOICES
			"damage_label": return UnitClass.DAMAGE_CHOICES
	return []


## How a value reads: its name when it's picked from a list, else "".
static func choice_name(target: Dictionary) -> String:
	var names := choices_of(target)
	var index := int(value_of(target))
	return names[index] if index >= 0 and index < names.size() else ""


## The numbers (and true/false switches) a Resource's own script lets you set: its exported
## int, float and bool properties.
static func numeric_props(obj: Object) -> Array[String]:
	var found: Array[String] = []
	if obj == null:
		return found
	for p in obj.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or usage & PROPERTY_USAGE_STORAGE == 0 or usage & PROPERTY_USAGE_EDITOR == 0:
			continue
		if p["type"] == TYPE_FLOAT or p["type"] == TYPE_INT or p["type"] == TYPE_BOOL:
			found.append(p["name"])
	return found


## A small editor at the mouse for `target`: a field with its value; Enter applies it,
## Escape or clicking away cancels. `done` is called after a change.
static func open_editor(parent: Control, edit_target: Dictionary, done: Callable) -> void:
	if not choices_of(edit_target).is_empty():
		_open_choices(parent, edit_target, done)
		return
	var popup := PopupPanel.new()
	var field := LineEdit.new()
	var current: Variant = value_of(edit_target)
	field.text = str(current)
	field.custom_minimum_size = Vector2(110, 0)
	field.select_all_on_focus = true
	popup.add_child(field)
	parent.add_child(popup)
	field.text_submitted.connect(func(text: String):
		var value: Variant = _parse(text, current)
		if value != null:
			set_value(edit_target, value)
			done.call()
		popup.queue_free())
	popup.popup_hide.connect(func(): if is_instance_valid(popup): popup.queue_free())
	var mouse := parent.get_viewport().get_mouse_position()
	popup.popup(Rect2i(Vector2i(mouse) + Vector2i(8, 8), Vector2i(120, 30)))
	field.grab_focus()
	field.select_all()


## `text` as the same kind of value as `like` (int, float or bool), or null if it isn't one.
static func _parse(text: String, like: Variant) -> Variant:
	text = text.strip_edges()
	if like is bool:
		var lower := text.to_lower()
		if lower in ["true", "1", "yes", "on"]:
			return true
		if lower in ["false", "0", "no", "off"]:
			return false
		return null
	if not text.is_valid_float():
		return null
	if like is int:
		return roundi(float(text))
	return float(text)


## A menu at the mouse listing `target`'s choices (the current one ticked); picking one sets it.
static func _open_choices(parent: Control, edit_target: Dictionary, done: Callable) -> void:
	var menu := PopupMenu.new()
	var names := choices_of(edit_target)
	var current := int(value_of(edit_target))
	var order: Array = range(names.size())
	if edit_target["prop"] == "damage_label":
		order = UnitClass.DAMAGE_MENU_ORDER   # Might, Celerity, Insight
	for i in order:
		menu.add_radio_check_item(names[i], i)
		menu.set_item_checked(menu.get_item_index(i), i == current)
	parent.add_child(menu)
	menu.id_pressed.connect(func(id: int):
		if id != current:
			set_value(edit_target, id)
			done.call())
	menu.popup_hide.connect(func(): if is_instance_valid(menu): menu.queue_free.call_deferred())
	menu.popup(Rect2i(Vector2i(parent.get_viewport().get_mouse_position()) + Vector2i(8, 8), Vector2i.ZERO))
