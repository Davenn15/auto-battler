extends Node
## Reads every balance sim result under a folder (each worker's *_units.csv and
## *_battles.csv) and writes one report of win rates and win rate deltas: sides, factions,
## Dimensions, ARV, Encounters, Ascensions, units, upgrade paths, tiers, classes, Keepsakes
## and Shards, units per Dimension, units by ARV. Testing tool only.
##
##   godot --headless --path . res://tools/balance_report.tscn -- --dir res://tools/sim_results/b10k_...
##
## Win rate: a win counts 1, a draw 0.5. "±" is the 95% range (1.96 standard errors), so a
## delta smaller than its ± is within noise. Rows with fewer than --min samples are left out.

var _dir := ""
var _min := 60
var _units: Array = []     # unit rows
var _battles: Array = []   # battle rows
var _out := PackedStringArray()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		match args[i]:
			"--dir": _dir = args[i + 1]
			"--min": _min = args[i + 1].to_int()
	_load(ProjectSettings.globalize_path(_dir))
	print("Loaded %d battles, %d unit rows" % [_battles.size(), _units.size()])
	_report()
	var path := ProjectSettings.globalize_path(_dir).path_join("report.txt")
	FileAccess.open(path, FileAccess.WRITE).store_string("\n".join(_out) + "\n")
	print("Report written to " + path)
	get_tree().quit()


# ---------- Loading ----------

func _load(root: String) -> void:
	var folders := [root]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for sub in dir.get_directories():
			folders.append(folder.path_join(sub))
		var prefix := folder.get_file() + ":"   # battle numbers restart in each worker's folder
		for file in dir.get_files():
			if file.ends_with("_units.csv"):
				for row in _read_csv(folder.path_join(file)):
					row["key"] = prefix + row["battle"]
					_units.append(row)
			elif file.ends_with("_battles.csv"):
				for row in _read_csv(folder.path_join(file)):
					row["key"] = prefix + row["battle"]
					_battles.append(row)


func _read_csv(path: String) -> Array:
	var text := FileAccess.get_file_as_string(path)
	var rows: Array = []
	var header: PackedStringArray = []
	for line in _records(text):
		if header.is_empty():
			header = line
			continue
		var row := {}
		for i in mini(header.size(), line.size()):
			row[header[i]] = line[i]
		rows.append(row)
	return rows


## CSV records, honouring quoted fields (commas and doubled quotes inside quotes).
func _records(text: String) -> Array:
	var out: Array = []
	var fields := PackedStringArray()
	var field := ""
	var quoted := false
	var i := 0
	while i < text.length():
		var c := text[i]
		if quoted:
			if c == "\"":
				if i + 1 < text.length() and text[i + 1] == "\"":
					field += "\""
					i += 1
				else:
					quoted = false
			else:
				field += c
		elif c == "\"":
			quoted = true
		elif c == ",":
			fields.append(field)
			field = ""
		elif c == "\n":
			fields.append(field)
			if not (fields.size() == 1 and fields[0] == ""):
				out.append(fields)
			fields = PackedStringArray()
			field = ""
		elif c != "\r":
			field += c
		i += 1
	if field != "" or not fields.is_empty():
		fields.append(field)
		out.append(fields)
	return out


# ---------- Stats helpers ----------

## A tally: [score, count] where score adds 1 per win and 0.5 per draw.
static func _add(tally: Dictionary, key: Variant, score: float) -> void:
	var t: Array = tally.get(key, [0.0, 0])
	t[0] += score
	t[1] += 1
	tally[key] = t


static func _rate(t: Array) -> float:
	return t[0] / maxf(t[1], 1.0)


static func _ci(t: Array) -> float:
	var p := _rate(t)
	return 1.96 * sqrt(maxf(p * (1.0 - p), 0.0001) / maxf(t[1], 1.0))


static func _pct(x: float) -> String:
	return "%.1f%%" % (x * 100.0)


static func _delta(x: float) -> String:
	return "%+.1f" % (x * 100.0)


static func _score(result: String) -> float:
	return 1.0 if result == "win" else (0.5 if result == "draw" else 0.0)


func _band(arv: int) -> String:
	if arv < 30: return "10-29"
	if arv < 50: return "30-49"
	if arv < 70: return "50-69"
	return "70-90"


func _heading(text: String) -> void:
	_out.append("")
	_out.append("== %s ==" % text)


## A table of tallies sorted by win rate: name, n, win rate ± range, delta vs `baseline`
## (a number, or a Dictionary of per-key baselines), plus optional extra columns.
func _table(tally: Dictionary, baseline: Variant, label := "", extra := Callable(), min_n := -1) -> void:
	if min_n < 0:
		min_n = _min
	var keys := tally.keys().filter(func(k): return tally[k][1] >= min_n)
	keys.sort_custom(func(a, b): return _rate(tally[a]) > _rate(tally[b]))
	_out.append("  %-46s %7s  %16s  %7s%s" % [label, "n", "win rate", "delta", ""])
	for k in keys:
		var t: Array = tally[k]
		var base: float = baseline.get(k, 0.5) if baseline is Dictionary else float(baseline)
		var more := "" if not extra.is_valid() else "  " + str(extra.call(k))
		_out.append("  %-46s %7d  %7s ±%5.1f  %7s%s" % [str(k).left(46), t[1], _pct(_rate(t)), _ci(t) * 100.0,
				_delta(_rate(t) - base), more])
	var hidden := tally.size() - keys.size()
	if hidden > 0:
		_out.append("  (%d more with fewer than %d samples)" % [hidden, min_n])


# ---------- The report ----------

func _report() -> void:
	_out.append("Balance sim report: %s" % _dir)
	_out.append("%d battles, %d unit appearances. Win = 1, draw = 0.5. ± is the 95%% range; delta = win rate minus the baseline named." % [_battles.size(), _units.size()])
	_overview()
	_factions()
	_dimensions()
	_arv_and_encounters()
	_ascensions()
	_units_section()
	_paths()
	_tiers_and_classes()
	_items()
	_unit_dimensions()
	_unit_arv()


func _overview() -> void:
	_heading("Overview")
	var side := {}
	var draws := 0
	var timeouts := 0
	var duration := {}
	for b in _battles:
		var w := int(b["winner"])
		_add(side, "Team 1 (bottom)", 1.0 if w == 1 else (0.5 if w == 0 else 0.0))
		if w == 0:
			draws += 1
		if b["timed_out"] == "true":
			timeouts += 1
		var d: Array = duration.get(_band(int(b["arv"])), [0.0, 0])
		d[0] += float(b["duration"])
		d[1] += 1
		duration[_band(int(b["arv"]))] = d
	_table(side, 0.5, "Side bias", Callable(), 1)
	_out.append("  Draws: %d (%s), timeouts: %d" % [draws, _pct(draws / maxf(_battles.size(), 1.0)), timeouts])
	var bands := duration.keys()
	bands.sort()
	for band in bands:
		_out.append("  ARV %s: %d battles, average fight %.1f s" % [band, duration[band][1], duration[band][0] / duration[band][1]])


## Win rate of a faction against the other (cross-faction battles only), overall and split.
func _factions() -> void:
	_heading("Factions (cross-faction battles only; mirrors are 50% by definition)")
	var overall := {}
	var by_band := {}
	var by_dim := {}
	var by_enc := {}
	var mirrors := 0
	for b in _battles:
		if b["faction_1"] == b["faction_2"]:
			mirrors += 1
			continue
		var w := int(b["winner"])
		for team in [1, 2]:
			var f: String = b["faction_%d" % team]
			var s := 1.0 if w == team else (0.5 if w == 0 else 0.0)
			_add(overall, f, s)
			_add(by_band, "%s, ARV %s" % [f, _band(int(b["arv"]))], s)
			_add(by_dim, "%s in %s" % [f, b["dimension"] if b["dimension"] != "" else "no Dimension"], s)
			_add(by_enc, "%s, %s Encounters" % [f, b["encounters"]], s)
	_out.append("  Mirror battles: %d" % mirrors)
	_table(overall, 0.5, "Faction", Callable(), 1)
	_out.append("")
	_table(by_band, 0.5, "Faction by ARV", Callable(), 1)
	_out.append("")
	_table(by_dim, 0.5, "Faction by Dimension", Callable(), 1)
	_out.append("")
	_table(by_enc, 0.5, "Faction by Encounters (Ascensions held)", Callable(), 1)


## Per Dimension: battles, draws, fight length, and how much it moves each faction.
func _dimensions() -> void:
	_heading("Dimensions")
	var stats := {}
	for b in _battles:
		var d: String = b["dimension"] if b["dimension"] != "" else "none"
		var s: Dictionary = stats.get(d, {"n": 0, "draws": 0, "time": 0.0, "timeouts": 0})
		s["n"] += 1
		s["draws"] += 1 if int(b["winner"]) == 0 else 0
		s["timeouts"] += 1 if b["timed_out"] == "true" else 0
		s["time"] += float(b["duration"])
		stats[d] = s
	var total := 0.0
	var total_n := 0
	for d in stats:
		total += stats[d]["time"]
		total_n += stats[d]["n"]
	_out.append("  %-14s %7s %9s %9s %10s %12s" % ["Dimension", "battles", "share", "draws", "timeouts", "avg fight"])
	for d in stats:
		var s: Dictionary = stats[d]
		_out.append("  %-14s %7d %9s %9s %10d %8.1f s (%+.1f vs all)" % [d, s["n"], _pct(s["n"] / maxf(total_n, 1.0)),
				_pct(s["draws"] / maxf(s["n"], 1.0)), s["timeouts"], s["time"] / s["n"], s["time"] / s["n"] - total / maxf(total_n, 1.0)])


func _arv_and_encounters() -> void:
	_heading("Fight length and draws by Encounters held")
	var enc := {}
	for b in _battles:
		var s: Array = enc.get(int(b["encounters"]), [0, 0.0, 0])
		s[0] += 1
		s[1] += float(b["duration"])
		s[2] += 1 if int(b["winner"]) == 0 else 0
		enc[int(b["encounters"])] = s
	var keys := enc.keys()
	keys.sort()
	for k in keys:
		_out.append("  %d Encounters: %d battles, average fight %.1f s, draws %s" % [k, enc[k][0], enc[k][1] / enc[k][0], _pct(enc[k][2] / float(enc[k][0]))])


## Each Ascension (by name and tier): win rate of the teams holding it. Baseline: the
## holder's faction's win rate at the same number of Encounters (so faction strength and
## how many Ascensions everyone has don't show up as the Ascension's).
func _ascensions() -> void:
	_heading("Ascensions (team win rate when held; baseline = same faction at the same Encounter count)")
	var held := {}
	var base_tally := {}
	var holder_faction := {}
	for b in _battles:
		var w := int(b["winner"])
		for team in [1, 2]:
			var s := 1.0 if w == team else (0.5 if w == 0 else 0.0)
			var f: String = b["faction_%d" % team]
			_add(base_tally, "%s|%s" % [f, b["encounters"]], s)
	var baselines := {}
	for b in _battles:
		var w := int(b["winner"])
		for team in [1, 2]:
			var s := 1.0 if w == team else (0.5 if w == 0 else 0.0)
			var f: String = b["faction_%d" % team]
			var names: String = b["ascensions_%d" % team]
			if names == "":
				continue
			for a in names.split("; "):
				_add(held, a, s)
				# Average baseline over the battles it was held in.
				var acc: Array = baselines.get(a, [0.0, 0])
				acc[0] += _rate(base_tally["%s|%s" % [f, b["encounters"]]])
				acc[1] += 1
				baselines[a] = acc
				holder_faction[a] = f
	var base := {}
	for a in baselines:
		base[a] = baselines[a][0] / baselines[a][1]
	_table(held, base, "Ascension (tier)", func(k): return holder_faction.get(k, ""), 30)


## Units: win rate of the unit's team when it's fielded. Baseline: its faction's overall
## team win rate (so the faction's strength isn't credited to the unit).
func _faction_baseline() -> Dictionary:
	var tally := {}
	for b in _battles:
		var w := int(b["winner"])
		for team in [1, 2]:
			_add(tally, b["faction_%d" % team], 1.0 if w == team else (0.5 if w == 0 else 0.0))
	var out := {}
	for f in tally:
		out[f] = _rate(tally[f])
	return out


func _units_section() -> void:
	_heading("Units (team win rate when fielded; baseline = its faction's team win rate)")
	var fb := _faction_baseline()
	var tally := {}
	var base := {}
	var output := {}
	for u in _units:
		var name: String = u["unit"]
		_add(tally, name, _score(u["result"]))
		base[name] = fb.get(u["faction"], 0.5)
		var o: Array = output.get(name, [0.0, 0.0, 0.0, 0, 0])
		o[0] += float(u["damage"])
		o[1] += float(u["healing"])
		o[2] += float(u["shielding"])
		o[3] += 1 if u["survived"] == "true" else 0
		o[4] += 1
		output[name] = o
	_table(tally, base, "Unit", func(k):
		var o: Array = output[k]
		return "dmg %6.0f  heal %5.0f  shield %5.0f  survives %s" % [o[0] / o[4], o[1] / o[4], o[2] / o[4], _pct(o[3] / float(o[4]))])


## Unit + upgrade path. Baseline: that unit's own win rate (so the path's effect shows).
func _paths() -> void:
	_heading("Upgrade paths (baseline = the unit's own win rate)")
	var unit_tally := {}
	var tally := {}
	for u in _units:
		_add(unit_tally, u["unit"], _score(u["result"]))
		var path: String = u["path"]
		var branch := "base" if path == "base" else path.left(1)
		_add(tally, "%s %s" % [u["unit"], branch], _score(u["result"]))
		if path.length() == 2:
			_add(tally, "%s %s" % [u["unit"], path], _score(u["result"]))
	var base := {}
	for k in tally:
		base[k] = _rate(unit_tally[k.rsplit(" ", true, 1)[0]])
	_table(tally, base, "Unit and path (A/B = whole branch)")


func _tiers_and_classes() -> void:
	_heading("Tiers and classes (baseline = 50%)")
	var tiers := {}
	var classes := {}
	var class_by_faction := {}
	for u in _units:
		var s := _score(u["result"])
		_add(tiers, "Tier %s" % u["tier"], s)
		_add(tiers, "Tier %s, ARV %s" % [u["tier"], _band(int(u["arv"]))], s)
		_add(classes, u["class"] if u["class"] != "" else "(none)", s)
		_add(class_by_faction, "%s %s" % [u["faction"], u["class"]], s)
	_table(tiers, 0.5, "Tier")
	_out.append("")
	_table(classes, 0.5, "Class")
	_out.append("")
	_table(class_by_faction, 0.5, "Class by faction")


## Keepsakes and Shards: win rate of units holding one. Baseline: those same units' own
## win rates (so a Keepsake isn't credited for the units it happens to land on).
func _items() -> void:
	_heading("Keepsakes and Shards (baseline = the holders' own unit win rates)")
	var unit_tally := {}
	for u in _units:
		_add(unit_tally, u["unit"], _score(u["result"]))
	var tally := {}
	var base_acc := {}
	for u in _units:
		if u["keepsakes"] == "":
			continue
		var seen := {}
		for item in u["keepsakes"].split("; "):
			if seen.has(item):
				continue   # a unit with two of a Shard counts once
			seen[item] = true
			_add(tally, item, _score(u["result"]))
			var acc: Array = base_acc.get(item, [0.0, 0])
			acc[0] += _rate(unit_tally[u["unit"]])
			acc[1] += 1
			base_acc[item] = acc
	var base := {}
	for k in base_acc:
		base[k] = base_acc[k][0] / base_acc[k][1]
	_table(tally, base, "Item")


## Each unit's win rate in each Dimension, against its own overall win rate: only the
## biggest swings.
func _unit_dimensions() -> void:
	_heading("Units by Dimension (baseline = the unit's overall win rate; biggest swings)")
	var unit_tally := {}
	var tally := {}
	for u in _units:
		_add(unit_tally, u["unit"], _score(u["result"]))
		_add(tally, "%s in %s" % [u["unit"], u["dimension"] if u["dimension"] != "" else "none"], _score(u["result"]))
	_swings(tally, unit_tally, " in ")


## Each unit's win rate per ARV band against its overall: early vs late strength.
func _unit_arv() -> void:
	_heading("Units by ARV (baseline = the unit's overall win rate; biggest swings)")
	var unit_tally := {}
	var tally := {}
	for u in _units:
		_add(unit_tally, u["unit"], _score(u["result"]))
		_add(tally, "%s at ARV %s" % [u["unit"], _band(int(u["arv"]))], _score(u["result"]))
	_swings(tally, unit_tally, " at ARV ")


## The rows of `tally` whose win rate is furthest from their unit's, beyond noise first.
func _swings(tally: Dictionary, unit_tally: Dictionary, separator: String) -> void:
	var rows: Array = []
	for k in tally:
		var t: Array = tally[k]
		if t[1] < _min:
			continue
		var unit: String = k.split(separator)[0]
		var d := _rate(t) - _rate(unit_tally[unit])
		rows.append([k, t, d])
	rows.sort_custom(func(a, b): return absf(a[2]) > absf(b[2]))
	_out.append("  %-46s %7s  %16s  %7s" % ["", "n", "win rate", "delta"])
	for r in rows.slice(0, 30):
		var t: Array = r[1]
		var flag := "" if absf(r[2]) > _ci(t) else "   (within noise)"
		_out.append("  %-46s %7d  %7s ±%5.1f  %7s%s" % [str(r[0]).left(46), t[1], _pct(_rate(t)), _ci(t) * 100.0, _delta(r[2]), flag])
