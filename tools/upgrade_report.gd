extends SceneTree
## Winrate per unit per upgrade (base, A, A1, ...) from tools/real_sim results, each compared
## with every other unit (any faction) of the same tier at the same upgrade level.
##
##   godot --headless --path . -s res://tools/upgrade_report.gd -- <results folder>
##
## Two views:
##   final army: the player's match result, once per unit in their final army
##   combats:    the combat result, once per unit fielded in every combat (many more samples,
##               but early rounds weigh in)
## Peers are pooled the same way (a player with three tier-1 level-2 units adds three peer
## samples). The +/- is one standard error; ** marks a delta beyond 2 of them.
## Writes upgrade_report.txt next to matches.jsonl and prints it.

const MIN_FINAL := 5
const MIN_COMBAT := 20

var out: PackedStringArray = []
var tiers := {}     # display name -> tier
var factions := {}  # display name -> faction abbreviation
# key "name|path" -> {"final": [results], "combat": [results]}
var samples := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else ""
	var file := FileAccess.open(folder.path_join("matches.jsonl"), FileAccess.READ)
	if file == null:
		print("No matches.jsonl in ", folder)
		quit(1)
		return
	for data in MatchRules.roster():
		tiers[data.display_name] = data.tier
		var f := MatchRules.faction_of(data)
		factions[data.display_name] = {"Sword Court": "SC", "Obelisk": "OB", "Admonistration": "ADM"}.get(f, f.substr(0, 2))
	var count := 0
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line == "":
			continue
		var m = JSON.parse_string(line)
		if m == null:
			continue
		count += 1
		for p in m["players"]:
			for u in p["army"]:
				_add(u, "final", float(p["result"]))
		for c in m["combat_log"]:
			var winner := int(c["winner"])
			for side in 2:
				var won := 1.0 if winner == side + 1 else (0.5 if winner != 1 and winner != 2 else 0.0)
				for u in c["armies"][side]:
					_add(u, "combat", won)
	say("UPGRADE WINRATES: %d matches (%s)" % [count, folder.get_file()])
	say("Each unit at each upgrade vs all OTHER units of the same tier at the same upgrade level (any faction).")
	say("Final army: match result per unit in the final army (n>=%d). Combats: result per combat fielded (n>=%d)." % [MIN_FINAL, MIN_COMBAT])
	say("Level 0 = base, 1 = A/B, 2 = A1/A2/B1/B2. +/- is one standard error; ** = beyond 2 of them.")
	say()
	for tier in [1, 2, 3, 4]:
		_tier_section(tier)
	var text := "\n".join(out)
	var w := FileAccess.open(folder.path_join("upgrade_report.txt"), FileAccess.WRITE)
	w.store_string(text)
	w.close()
	print(text)
	quit()


func _add(entry: String, view: String, result: float) -> void:
	var parts := entry.split("|")
	if parts.size() < 2 or not tiers.has(parts[0]):
		return
	var key := "%s|%s" % [parts[0], parts[1]]
	if not samples.has(key):
		samples[key] = {"final": [], "combat": []}
	samples[key][view].append(result)


static func level_of(path: String) -> int:
	return 0 if path == "base" else (1 if path.length() == 1 else 2)


func _tier_section(tier: int) -> void:
	var names := tiers.keys().filter(func(n): return tiers[n] == tier)
	names.sort()
	if names.is_empty():
		return
	say("=== TIER %d ===" % tier)
	for level in 3:
		var pool := {"final": [], "combat": []}
		for key in samples:
			var parts: PackedStringArray = key.split("|")
			if tiers[parts[0]] == tier and level_of(parts[1]) == level:
				for view in pool:
					pool[view].append_array(samples[key][view])
		say("  Level %d (all tier-%d units: final %s n=%d, combats %s n=%d)" % [level, tier,
				pct(mean(pool["final"])), pool["final"].size(), pct(mean(pool["combat"])), pool["combat"].size()])
		var rows := []
		for key in samples:
			var parts: PackedStringArray = key.split("|")
			if tiers[parts[0]] != tier or level_of(parts[1]) != level:
				continue
			var cells := []
			var sort_value := -INF
			for view in ["final", "combat"]:
				var mine: Array = samples[key][view]
				var peers := _without(pool[view], mine)
				var min_n := MIN_FINAL if view == "final" else MIN_COMBAT
				if mine.size() < min_n or peers.size() < 3:
					cells.append(pad("—  (n=%d)" % mine.size(), 34))
					continue
				var w1 := mean(mine)
				var w0 := mean(peers)
				var d := w1 - w0
				var err := sqrt(pow(se(w1, mine.size()), 2) + pow(se(w0, peers.size()), 2))
				cells.append(pad("%s n=%-4d %+6.1f ±%4.1f%s" % [pct(w1), mine.size(), d * 100.0, err * 100.0,
						" **" if absf(d) > 2.0 * err else ""], 34))
				if view == "final":
					sort_value = d
				elif sort_value == -INF:
					sort_value = d - 1.0   # only combat data: below every final-army row
			var label := "%s %s (%s)" % [parts[0], parts[1], factions[parts[0]]]
			rows.append([sort_value, "    %s final %s combats %s" % [pad(label, 26), cells[0], cells[1]]])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for r in rows:
			say(r[1])
		say()


## `pool` minus one copy of each value in `mine` (mine is a sub-multiset of pool).
static func _without(pool: Array, mine: Array) -> Array:
	var wins := 0.0
	for v in pool:
		wins += v
	for v in mine:
		wins -= v
	var n := pool.size() - mine.size()
	# Only the mean and size matter downstream: rebuild an equivalent sample.
	var result := []
	if n <= 0:
		return result
	var avg := wins / n
	result.resize(n)
	result.fill(avg)
	return result


func say(text: String = "") -> void:
	out.append(text)


func se(p: float, n: int) -> float:
	return sqrt(maxf(p * (1.0 - p), 0.0) / maxf(n, 1))


func pct(x: float) -> String:
	return "%5.1f%%" % (x * 100.0)


func mean(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s := 0.0
	for x in v:
		s += x
	return s / v.size()


func pad(text: String, width: int) -> String:
	return text + " ".repeat(maxi(width - text.length(), 0))
