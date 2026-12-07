class_name AscensionFamilyEdit
extends RefCounted
## The balance editor's family tools (developer only, see BalanceStore): every version of an
## Ascension's family, and adding or removing a version. Works on both kinds of family:
## - an AscensionFamily file (all versions in one file): a version's block (and its effect's)
##   is added to or taken out of the file, and of its Versions (removing one first puts a
##   copy of the file as it was in the system's trash);
## - an Empowers chain (a file per version, e.g. tier 2/firewall_2.tres empowers
##   tier 1/firewall_1.tres): a version is a new file in its tier's folder, linked into the
##   chain; removing one links the version above it to the one below and moves its file to
##   the system's trash (so it can be got back).
## A new version is a copy of the nearest version (the one below it if there is one, else
## the one above) with its own tier (and no Also Offered At); its numbers are then edited
## like any others. Changes are written into the files' text, like BalanceStore's saves, so
## the rest of a file stays exactly as it was. They're saved at once, after saving any other
## unsaved balance edits (the files are read back afterwards, which would undo those).

const TIERS := [1, 2, 3, 4]
const EMPOWERS_ID := "empowers_prev"


## Every version of `ascension`'s family in its pool (itself alone if it has none), by tier.
static func versions_of(ascension: Ascension) -> Array[Ascension]:
	var found: Array[Ascension] = []
	if ascension == null:
		return found
	if ascension.quest_of != null:   # a quest: no family of its own
		found.append(ascension)
		return found
	for other in MatchRules.ascension_pool(ascension.faction_name()):
		if other.same_family(ascension) and not found.has(other):
			found.append(other)
	if not found.has(ascension):
		found.append(ascension)
	found.sort_custom(func(a, b): return a.tier < b.tier)
	return found


## Why versions can't be added to or removed from `ascension`'s family, or "" if they can.
static func why_not(ascension: Ascension) -> String:
	if ascension == null:
		return "nothing picked"
	if ascension.quest_of != null:
		return "a quest is part of its Ascension's file"
	if ascension.family != null and not ascension.resource_path.contains("::"):
		return "its family file's versions aren't saved in it"
	if ascension.family == null and (ascension.resource_path == "" or ascension.resource_path.contains("::")):
		return "it isn't a file of its own"
	return ""


## The tiers `ascension`'s family has no version at yet.
static func missing_tiers(ascension: Ascension) -> Array[int]:
	var taken: Array = versions_of(ascension).map(func(v): return v.tier)
	var missing: Array[int] = []
	for tier in TIERS:
		if not taken.has(tier):
			missing.append(tier)
	return missing


## Adds a `tier` version to `ascension`'s family. Returns it, or null (with a warning).
static func add_version(ascension: Ascension, tier: int) -> Ascension:
	var problem := why_not(ascension)
	var versions := versions_of(ascension)
	if problem == "" and versions.any(func(v): return v.tier == tier):
		problem = "it already has a tier %d version" % tier
	if problem != "":
		push_warning("Can't add a version: " + problem)
		return null
	_save_other_edits()
	var lower: Ascension = null   # the highest version below the new one
	var upper: Ascension = null   # the lowest version above it
	for version in versions:
		if version.tier < tier:
			lower = version
		elif upper == null:
			upper = version
	var base: Ascension = lower if lower != null else upper
	if ascension.family != null:
		var family := ascension.family
		var at := family.versions.size()   # its place in Versions: before the first higher tier
		for i in family.versions.size():
			if family.versions[i] != null and family.versions[i].tier > tier:
				at = i
				break
		var file := family.resource_path
		var lines := _read(file)
		if lines.is_empty() or not _family_add(lines, base.resource_path.get_slice("::", 1), tier, at):
			push_warning("Can't add a version: couldn't find its blocks in " + file)
			return null
		if not _write(file, lines):
			return null
		ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
		MatchRules.reload_ascensions()
		return family.versions[at] if at < family.versions.size() else null
	var path := _chain_file(versions[0], tier)
	if FileAccess.file_exists(path):
		push_warning("Can't add a version: %s already exists" % path)
		return null
	var copy := _read(base.resource_path)
	if copy.is_empty():
		return null
	copy[0] = RegEx.create_from_string(' uid="[^"]*"').sub(copy[0], "")   # a new file: no uid of its own yet
	var resource := _resource_range(copy)
	_set_prop(copy, resource, "tier", str(tier))
	_remove_prop(copy, _resource_range(copy), "also_offered_at")
	_set_empowers(copy, lower.resource_path if lower != null else "")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if not _write(path, copy):
		return null
	# A version removed earlier may still be cached at this path: it's reset to its defaults
	# and given the file's values, so nothing of the old one lingers.
	if ResourceLoader.has_cached(path):
		_reset(load(path))
	var made := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Ascension
	if made == null:
		return null
	made.empowers = lower
	if upper != null:
		_relink(upper, made)
	MatchRules.reload_ascensions()
	return made


## Takes `version` out of its family. Returns the version to show instead (a neighbour), or
## null if nothing was removed (with a warning).
static func remove_version(version: Ascension) -> Ascension:
	var problem := why_not(version)
	var versions := versions_of(version)
	if problem == "" and versions.size() <= 1:
		problem = "it's the only version"
	if problem != "":
		push_warning("Can't remove a version: " + problem)
		return null
	_save_other_edits()
	var index := versions.find(version)
	var neighbour: Ascension = versions[index - 1] if index > 0 else versions[index + 1]
	if version.family != null:
		var file := version.family.resource_path
		var lines := _read(file)
		if lines.is_empty() or not _family_remove(lines, version.resource_path.get_slice("::", 1)):
			push_warning("Can't remove a version: couldn't find it in " + file)
			return null
		_trash_copy(file)   # the file as it was, in case the version is wanted back
		if not _write(file, lines):
			return null
		ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	else:
		var upper: Ascension = versions[index + 1] if index + 1 < versions.size() else null
		if upper != null and not _relink(upper, version.empowers):
			return null
		var error := OS.move_to_trash(ProjectSettings.globalize_path(version.resource_path))
		if error != OK:
			push_warning("Took %s out of its chain, but couldn't move its file to the trash (error %d)" % [version.resource_path, error])
	MatchRules.reload_ascensions()
	return neighbour


# ---------- AscensionFamily files ----------

## Adds a copy of sub-resource `base_id` (and of the sub-resources it uses, like its effect)
## to `lines` as a `tier` version, at `at` in Versions. False if something wasn't found.
static func _family_add(lines: PackedStringArray, base_id: String, tier: int, at: int) -> bool:
	if _sub_range(lines, base_id).x < 0:
		return false
	var order: Array[String] = []   # base_id and what it uses, each after what it uses
	_collect_uses(lines, base_id, order)
	var taken := {}
	for line in lines:
		var id := _header_id(line)
		if id != "":
			taken[id] = true
	var renamed := {}   # old id -> its copy's id
	for old in order:
		renamed[old] = _new_id(old, tier, taken)
	var copies := PackedStringArray()
	for old in order:
		var block := _block(lines, _sub_range(lines, old))
		block[0] = block[0].replace('id="%s"' % old, 'id="%s"' % renamed[old])
		for i in range(1, block.size()):
			for used in renamed:
				block[i] = block[i].replace('SubResource("%s")' % used, 'SubResource("%s")' % renamed[used])
		if old == base_id:
			_set_prop(block, Vector2i(0, block.size()), "tier", str(tier))
			_remove_prop(block, Vector2i(0, block.size()), "also_offered_at")
		copies.append_array(block)
		copies.append("")
	var resource := _resource_range(lines)
	if resource.x < 0:
		return false
	for i in copies.size():
		lines.insert(resource.x + i, copies[i])
	return _edit_versions(lines, func(items: Array): items.insert(mini(at, items.size()), 'SubResource("%s")' % renamed[base_id]))


## Takes sub-resource `id` out of Versions and deletes its block, and those of the
## sub-resources only it used. False if it wasn't found.
static func _family_remove(lines: PackedStringArray, id: String) -> bool:
	var entry := 'SubResource("%s")' % id
	var found := [false]
	if not _edit_versions(lines, func(items: Array):
			found[0] = items.has(entry)
			items.erase(entry)) or not found[0]:
		return false
	var order: Array[String] = []
	_collect_uses(lines, id, order)
	order.reverse()   # id first, then what it used
	for old in order:
		var used_elsewhere := false
		var span := _sub_range(lines, old)
		for i in lines.size():
			if (i < span.x or i >= span.y) and lines[i].contains('SubResource("%s")' % old) and not lines[i].begins_with("["):
				used_elsewhere = true
				break
		if used_elsewhere:
			continue
		var end := span.y
		while end < lines.size() and lines[end].strip_edges() == "":
			end += 1   # and the blank line after it
		for i in end - span.x:
			lines.remove_at(span.x)
	return true


## Calls `change` with the Versions entries (the text of each) and writes them back.
static func _edit_versions(lines: PackedStringArray, change: Callable) -> bool:
	var resource := _resource_range(lines)
	for i in range(resource.x, resource.y):
		if not lines[i].begins_with("versions = "):
			continue
		var open := lines[i].find("([")
		var close := lines[i].rfind("])")
		if open < 0 or close < open:
			return false
		var inside := lines[i].substr(open + 2, close - open - 2).strip_edges()
		var items: Array = Array(inside.split(", ", false)) if inside != "" else []
		change.call(items)
		lines[i] = lines[i].substr(0, open + 2) + ", ".join(PackedStringArray(items)) + lines[i].substr(close)
		return true
	return false


## `id`'s sub-resources (those its block names, theirs, ...) then `id`, into `order`.
static func _collect_uses(lines: PackedStringArray, id: String, order: Array[String]) -> void:
	if order.has(id):
		return
	var span := _sub_range(lines, id)
	if span.x < 0:
		return
	var uses := RegEx.create_from_string('SubResource\\("([^"]+)"\\)')
	for i in range(span.x + 1, span.y):
		for found in uses.search_all(lines[i]):
			_collect_uses(lines, found.get_string(1), order)
	order.append(id)


## A copy's id: "Ascension_tier2" -> "Ascension_tier4"; others get "_tier4" on the end.
static func _new_id(old: String, tier: int, taken: Dictionary) -> String:
	var numbered := RegEx.create_from_string("tier\\d+$").search(old)
	var id := old.substr(0, numbered.get_start()) + "tier%d" % tier if numbered != null else "%s_tier%d" % [old, tier]
	var candidate := id
	var n := 2
	while taken.has(candidate):
		candidate = "%s_%d" % [id, n]
		n += 1
	taken[candidate] = true
	return candidate


# ---------- Empowers chains ----------

## Where a new `tier` version of the chain starting at `root` goes: its pool's "tier N"
## folder, named after the root's file ("firewall_1" -> "firewall_3").
static func _chain_file(root: Ascension, tier: int) -> String:
	var file := root.resource_path
	var folder := file.get_base_dir()
	if folder.get_file().begins_with("tier "):
		folder = folder.get_base_dir()   # the pool's own folder
	var stem := file.get_file().get_basename()
	var numbered := RegEx.create_from_string("_\\d+$").search(stem)
	if numbered != null:
		stem = stem.substr(0, numbered.get_start())
	return folder.path_join("tier %d" % tier).path_join("%s_%d.tres" % [stem, tier])


## Puts a copy of `file` as it is now in the system's trash, named "<name> (before removing a
## version, <time>).tres", so a version taken out of it can be got back.
static func _trash_copy(file: String) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var copy := OS.get_user_data_dir().path_join("%s (before removing a version, %s).tres" % [file.get_file().get_basename(), stamp])
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(file), copy) != OK or OS.move_to_trash(copy) != OK:
		push_warning("Couldn't put a copy of %s in the trash" % file)


## Sets every saved property of `resource`'s script back to its default.
static func _reset(resource: Resource) -> void:
	var script := resource.get_script() as Script
	if script == null:
		return
	for p in script.get_script_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE:
			resource.set(p["name"], script.get_property_default_value(p["name"]))


## Points `version`'s Empowers at `target` (null for none), in its file and in memory.
static func _relink(version: Ascension, target: Ascension) -> bool:
	var lines := _read(version.resource_path)
	if lines.is_empty():
		return false
	_set_empowers(lines, target.resource_path if target != null else "")
	if not _write(version.resource_path, lines):
		return false
	version.empowers = target
	return true


## Sets the main resource's Empowers to the file `path` ("" for none), with its
## ext_resource line.
static func _set_empowers(lines: PackedStringArray, path: String) -> void:
	var resource := _resource_range(lines)
	var at := -1
	for i in range(resource.x, resource.y):
		if lines[i].begins_with("empowers = "):
			at = i
			break
	if at >= 0:
		var ext := RegEx.create_from_string('ExtResource\\("([^"]+)"\\)').search(lines[at])
		var ext_id := ext.get_string(1) if ext != null else ""
		var ext_line := -1
		for i in lines.size():
			if lines[i].begins_with("[ext_resource") and lines[i].contains('id="%s"' % ext_id):
				ext_line = i
				break
		if path != "":
			if ext_line >= 0:   # a new path, and no uid (it would win over the path)
				lines[ext_line] = '[ext_resource type="Resource" path="%s" id="%s"]' % [path, ext_id]
			return
		lines.remove_at(at)
		if ext_line >= 0 and not "\n".join(lines).contains('ExtResource("%s")' % ext_id):
			lines.remove_at(ext_line)
		return
	if path == "":
		return
	var last_ext := 0
	for i in lines.size():
		if lines[i].begins_with("[ext_resource"):
			last_ext = i
	lines.insert(last_ext + 1, '[ext_resource type="Resource" path="%s" id="%s"]' % [path, EMPOWERS_ID])
	_set_prop(lines, _resource_range(lines), "empowers", 'ExtResource("%s")' % EMPOWERS_ID)


# ---------- Text ----------

## A file's lines (without "\r"), or empty if it can't be read.
static func _read(path: String) -> PackedStringArray:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_warning("Couldn't read " + path)
		return PackedStringArray()
	return text.replace("\r\n", "\n").split("\n")


static func _write(path: String, lines: PackedStringArray) -> bool:
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		push_warning("Couldn't write " + path)
		return false
	out.store_string("\n".join(lines))
	out.close()
	return true


## The [resource] block's lines: x = its header, y = the line after it.
static func _resource_range(lines: PackedStringArray) -> Vector2i:
	for i in lines.size():
		if lines[i].begins_with("[resource]"):
			return Vector2i(i, _block_end(lines, i))
	return Vector2i(-1, -1)


## Sub-resource `id`'s block: x = its header, y = the line after it (its trailing blank
## lines left out). x = -1 if it isn't there.
static func _sub_range(lines: PackedStringArray, id: String) -> Vector2i:
	for i in lines.size():
		if lines[i].begins_with("[sub_resource") and lines[i].contains('id="%s"' % id):
			var end := _block_end(lines, i)
			while end > i + 1 and lines[end - 1].strip_edges() == "":
				end -= 1
			return Vector2i(i, end)
	return Vector2i(-1, -1)


static func _block_end(lines: PackedStringArray, start: int) -> int:
	for i in range(start + 1, lines.size()):
		if lines[i].begins_with("["):
			return i
	return lines.size()


static func _block(lines: PackedStringArray, span: Vector2i) -> PackedStringArray:
	return lines.slice(span.x, span.y)


static func _header_id(line: String) -> String:
	if not line.begins_with("[sub_resource"):
		return ""
	var found := RegEx.create_from_string('id="([^"]+)"').search(line)
	return found.get_string(1) if found != null else ""


## Sets `prop = value` in the block `span` covers, after its script line if it isn't there.
static func _set_prop(lines: PackedStringArray, span: Vector2i, prop: String, value: String) -> void:
	var insert_at := span.x + 1
	for i in range(span.x + 1, span.y):
		if lines[i].begins_with(prop + " = "):
			lines[i] = "%s = %s" % [prop, value]
			return
		if lines[i].begins_with("script = "):
			insert_at = i + 1
	lines.insert(insert_at, "%s = %s" % [prop, value])


static func _remove_prop(lines: PackedStringArray, span: Vector2i, prop: String) -> void:
	for i in range(span.x + 1, span.y):
		if lines[i].begins_with(prop + " = "):
			lines.remove_at(i)
			return


static func _save_other_edits() -> void:
	if BalanceStore.pending() > 0:
		var problems := BalanceStore.save()
		if not problems.is_empty():
			push_warning("Balance not saved: " + "; ".join(problems))
