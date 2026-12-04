class_name SlotNotes
extends RefCounted
## The user's planning notes on empty unit slots in the glossary's Factions tab, kept in the
## project (FILE) so they stay between runs and go into git. Each faction's tier has a list:
## the first note shows in the tier's first empty slot, the next in the second, and so on.
## An exported build can't write into the project, so there saving does nothing.

const FILE := "res://data/slot_notes.cfg"

static var _config: ConfigFile


static func _load() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(FILE)   # no file yet: no notes
	return _config


## The note on `faction`'s tier `tier`, empty slot `index` (from 0), or "".
static func get_note(faction: String, tier: int, index: int) -> String:
	var notes: Array = _load().get_value(faction, "t%d" % tier, [])
	return String(notes[index]) if index < notes.size() else ""


## Sets that note ("" clears it) and saves the file.
static func set_note(faction: String, tier: int, index: int, text: String) -> void:
	var config := _load()
	var key := "t%d" % tier
	var notes: Array = config.get_value(faction, key, []).duplicate()
	while notes.size() <= index:
		notes.append("")
	notes[index] = text.strip_edges()
	while not notes.is_empty() and notes[-1] == "":   # no trailing blanks
		notes.pop_back()
	if notes.is_empty():
		if config.has_section_key(faction, key):
			config.erase_section_key(faction, key)
	else:
		config.set_value(faction, key, notes)
	var error := config.save(FILE)
	if error != OK:
		push_warning("Couldn't save the slot notes to %s (error %d)." % [FILE, error])
