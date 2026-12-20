class_name GameSettings
extends RefCounted
## Player settings kept between sessions in user://settings.cfg: the "All Sound" volume
## (the Master bus, scaling everything below), the volume of sound
## effects (the "Sounds" bus), of combat music (the "CombatMusic" bus) and of menu music
## (the "MenuMusic" bus), the volumes of your own units' sounds and the enemy's (the
## "AllySounds" and "EnemySounds" buses, which both feed "Sounds"), whether units play their
## own unique attack and Gambit sounds, whether all sound stops while the window is
## minimized (see MinimizeMute), and the Glossary tab (and
## Ascension pool) last open. Loaded and applied the first
## time anything asks, which is at the latest when the first sound or music plays, so no
## scene has to remember to.

const PATH := "user://settings.cfg"
const SOUNDS_BUS := &"Sounds"
const COMBAT_MUSIC_BUS := &"CombatMusic"
const MENU_MUSIC_BUS := &"MenuMusic"
const ALLY_SOUNDS_BUS := &"AllySounds"
const ENEMY_SOUNDS_BUS := &"EnemySounds"

static var _loaded := false
static var _effects_volume := 1.0   # 0 = silent, 1 = full
static var _ally_volume := 1.0      # your units' sounds, on top of the effects volume
static var _enemy_volume := 1.0     # the enemy's units' sounds, likewise
static var _unique_attack_sounds := true   # off: every unit uses the shared attack sounds
static var _unique_gambit_sounds := true   # off: every Gambit uses the shared Gambit sound
static var _mute_when_minimized := false   # on: no sound at all while the window is minimized
static var _combat_music_volume := 1.0
static var _menu_music_volume := 1.0
static var _master_volume := 1.0   # "All Sound": scales everything (the Master bus)
## Seconds the start-of-combat countdown (and its info: picks, upgraded and new units) lasts.
static var _combat_countdown := COUNTDOWN_DEFAULT
const COUNTDOWN_DEFAULT := 6.0
const COUNTDOWN_MIN := 3.0
const COUNTDOWN_MAX := 10.0


## Your own units' sound volume, 0 to 1 (scaled again by the effects volume).
static func ally_volume() -> float:
	ensure_loaded()
	return _ally_volume


## The enemy units' sound volume, 0 to 1 (scaled again by the effects volume).
static func enemy_volume() -> float:
	ensure_loaded()
	return _enemy_volume


## Sets your units' sound volume (0 to 1), as set_effects_volume.
static func set_ally_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_ally_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## Sets the enemy units' sound volume (0 to 1), as set_effects_volume.
static func set_enemy_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_enemy_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## True if units play their own attack sounds (off: the shared melee and ranged ones).
static func unique_attack_sounds() -> bool:
	ensure_loaded()
	return _unique_attack_sounds


## True if Gambits play their own sounds (off: the shared Gambit sound).
static func unique_gambit_sounds() -> bool:
	ensure_loaded()
	return _unique_gambit_sounds


static func set_unique_attack_sounds(on: bool) -> void:
	ensure_loaded()
	_unique_attack_sounds = on
	save()


static func set_unique_gambit_sounds(on: bool) -> void:
	ensure_loaded()
	_unique_gambit_sounds = on
	save()
static var _glossary_tab := "units"
static var _glossary_pool := ""   # the Ascensions tab's pool: "" = Neutral, else a faction


## "All Sound": the volume everything else is scaled by, 0 to 1.
static func master_volume() -> float:
	ensure_loaded()
	return _master_volume


## Sound effects volume, 0 to 1.
static func effects_volume() -> float:
	ensure_loaded()
	return _effects_volume


## Combat music volume, 0 to 1.
static func combat_music_volume() -> float:
	ensure_loaded()
	return _combat_music_volume


## Menu music volume, 0 to 1.
static func menu_music_volume() -> float:
	ensure_loaded()
	return _menu_music_volume


## Sets the "All Sound" volume (0 to 1), as set_effects_volume. Lowering it keeps every
## other volume as it is.
static func set_master_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_master_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## Sets the sound effects volume (0 to 1) and applies it at once. `save_now` off while a
## slider is still being dragged; call save() when it's let go.
static func set_effects_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_effects_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## Sets the combat music volume (0 to 1), as set_effects_volume.
static func set_combat_music_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_combat_music_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## Sets the menu music volume (0 to 1), as set_effects_volume.
static func set_menu_music_volume(value: float, save_now: bool = true) -> void:
	ensure_loaded()
	_menu_music_volume = clampf(value, 0.0, 1.0)
	_apply()
	if save_now:
		save()


## The Glossary tab last open ("units", "keepsakes" or "ascensions"), and its Ascension pool.
static func glossary_tab() -> String:
	ensure_loaded()
	return _glossary_tab


static func glossary_pool() -> String:
	ensure_loaded()
	return _glossary_pool


## Remembers the Glossary's tab and Ascension pool, and saves them.
static func set_glossary_view(tab: String, pool: String) -> void:
	ensure_loaded()
	if tab == _glossary_tab and pool == _glossary_pool:
		return
	_glossary_tab = tab
	_glossary_pool = pool
	save()


## Reads the saved settings and applies them, once per run.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		_effects_volume = clampf(float(config.get_value("sound", "effects_volume", 1.0)), 0.0, 1.0)
		_ally_volume = clampf(float(config.get_value("sound", "ally_volume", 1.0)), 0.0, 1.0)
		_enemy_volume = clampf(float(config.get_value("sound", "enemy_volume", 1.0)), 0.0, 1.0)
		_unique_attack_sounds = bool(config.get_value("sound", "unique_attack_sounds", true))
		_unique_gambit_sounds = bool(config.get_value("sound", "unique_gambit_sounds", true))
		_mute_when_minimized = bool(config.get_value("sound", "mute_when_minimized", false))
		# The old single music volume (before combat and menu music had their own) seeds both.
		var music := float(config.get_value("sound", "music_volume", 1.0))
		_combat_music_volume = clampf(float(config.get_value("sound", "combat_music_volume", music)), 0.0, 1.0)
		_menu_music_volume = clampf(float(config.get_value("sound", "menu_music_volume", music)), 0.0, 1.0)
		_master_volume = clampf(float(config.get_value("sound", "master_volume", 1.0)), 0.0, 1.0)
		_combat_countdown = clampf(float(config.get_value("gameplay", "combat_countdown", COUNTDOWN_DEFAULT)), COUNTDOWN_MIN, COUNTDOWN_MAX)
		_glossary_tab = str(config.get_value("glossary", "tab", "units"))
		_glossary_pool = str(config.get_value("glossary", "pool", ""))
	_apply()


static func save() -> void:
	ensure_loaded()   # never write defaults over settings that weren't read yet
	var config := ConfigFile.new()
	config.load(PATH)   # keep anything else already in the file
	config.set_value("sound", "effects_volume", _effects_volume)
	config.set_value("sound", "ally_volume", _ally_volume)
	config.set_value("sound", "enemy_volume", _enemy_volume)
	config.set_value("sound", "unique_attack_sounds", _unique_attack_sounds)
	config.set_value("sound", "unique_gambit_sounds", _unique_gambit_sounds)
	config.set_value("sound", "mute_when_minimized", _mute_when_minimized)
	config.set_value("sound", "combat_music_volume", _combat_music_volume)
	config.set_value("sound", "menu_music_volume", _menu_music_volume)
	config.set_value("sound", "master_volume", _master_volume)
	config.set_value("gameplay", "combat_countdown", _combat_countdown)
	config.set_value("glossary", "tab", _glossary_tab)
	config.set_value("glossary", "pool", _glossary_pool)
	config.save(PATH)


static func _apply() -> void:
	_apply_bus(SOUNDS_BUS, _effects_volume)
	_apply_bus(ALLY_SOUNDS_BUS, _ally_volume)
	_apply_bus(ENEMY_SOUNDS_BUS, _enemy_volume)
	_apply_bus(COMBAT_MUSIC_BUS, _combat_music_volume)
	_apply_bus(MENU_MUSIC_BUS, _menu_music_volume)
	# Volume only, never mute: MinimizeMute owns the Master bus's mute.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_master_volume, 0.0001)))   # bus 0 = Master
	_watch_minimized()


static func _apply_bus(bus_name: StringName, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


## True if every sound stops while the game's window is minimized.
static func mute_when_minimized() -> bool:
	ensure_loaded()
	return _mute_when_minimized


static func set_mute_when_minimized(on: bool) -> void:
	ensure_loaded()
	_mute_when_minimized = on
	MinimizeMute.refresh()
	save()


## Starts watching for the window being minimized (see MinimizeMute), once.
static func _watch_minimized() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and DisplayServer.get_name() != "headless":
		MinimizeMute.start(tree)
		Sfx.watch_buttons(tree)   # every button's hover tap


## Mutes the Master bus while the window is minimized and the setting is on; a few checks a
## second (minimizing has no signal of its own on every system).
class MinimizeMute extends Node:
	const CHECK_EVERY := 0.25
	static var _node: MinimizeMute = null
	var _left := 0.0

	static func start(tree: SceneTree) -> void:
		if is_instance_valid(_node):
			return
		_node = MinimizeMute.new()
		_node.name = "MinimizeMute"
		_node.process_mode = Node.PROCESS_MODE_ALWAYS   # also while the game is paused
		tree.root.add_child.call_deferred(_node)

	## Applies the setting now (after it changes).
	static func refresh() -> void:
		if is_instance_valid(_node):
			_node._check()

	func _process(delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			_left = CHECK_EVERY
			_check()

	func _check() -> void:
		var minimized := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
		AudioServer.set_bus_mute(0, minimized and GameSettings._mute_when_minimized)   # bus 0 = Master


## Seconds the start-of-combat countdown lasts (CombatStartInfo shows both players' info
## over it).
static func combat_countdown() -> float:
	ensure_loaded()
	return _combat_countdown


static func set_combat_countdown(seconds: float, save_now: bool = true) -> void:
	ensure_loaded()
	_combat_countdown = clampf(roundf(seconds), COUNTDOWN_MIN, COUNTDOWN_MAX)
	if save_now:
		save()
