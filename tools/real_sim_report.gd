extends SceneTree
## Report for tools/real_sim results (a GDScript port of real_sim_report.py, for machines
## without Python): faction winrates, unit / keepsake / Ascension winrate deltas, upgrade
## paths, other patterns, plus which Ascensions lift which units and which Ascension pairs
## compound each other.
##
##   godot --headless --path . -s res://tools/real_sim_report.gd -- <results folder>
##
## Writes report.txt next to matches.jsonl and prints it. "Delta" = winrate of players who
## had it minus winrate of comparable players who didn't (same faction for units and
## faction Ascensions). The +/- is one standard error; treat anything inside about 2 of them
## as noise. ** marks a delta beyond 2 standard errors.

const ABBR := {"Sword Court": "SC", "Obelisk": "OB", "Admonistration": "ADM"}
const TIER_SUFFIXES := [" IV", " III", " II", " I"]

var out: PackedStringArray = []
var matches: Array = []
var players: Array = []   # [match, player, opponent]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else ""
	var file := FileAccess.open(folder.path_join("matches.jsonl"), FileAccess.READ)
	if file == null:
		print("No matches.jsonl in ", folder)
		quit(1)
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line != "":
			var m = JSON.parse_string(line)
			if m != null:
				matches.append(m)
	for m in matches:
		players.append([m, m["players"][0], m["players"][1]])
		players.append([m, m["players"][1], m["players"][0]])
	_overview()
	_factions()
	_dimensions()
	_units()
	_paths()
	_keepsakes()
	_ascensions()
	_ascension_units()
	_ascension_pairs()
	_challenges()
	_challenge_probes()
	_patterns()
	var text := "\n".join(out)
	var w := FileAccess.open(folder.path_join("report.txt"), FileAccess.WRITE)
	w.store_string(text)
	w.close()
	print(text)
	quit()


# ---------- Helpers ----------

func say(text: String = "") -> void:
	out.append(text)


func se(p: float, n: int) -> float:
	return sqrt(maxf(p * (1.0 - p), 0.01) / maxi(n, 1))


func pct(x: float) -> String:
	return "%5.1f%%" % (x * 100.0)


func mean(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s := 0.0
	for x in v:
		s += float(x)
	return s / v.size()


func pad(text: String, width: int) -> String:
	return text.rpad(width) if text.length() < width else text


## [delta, line, error] or null.
func delta_row(name: String, with_results: Array, without_results: Array, min_n: int):
	var n1 := with_results.size()
	var n0 := without_results.size()
	if n1 < min_n or n0 < 3:
		return null
	var w1 := mean(with_results)
	var w0 := mean(without_results)
	var d := w1 - w0
	var err := sqrt(pow(se(w1, n1), 2) + pow(se(w0, n0), 2))
	var flag := " **" if absf(d) > 2.0 * err else ""
	return [d, "  %s %s (n=%s) vs %s without   delta %+6.1f ±%4.1f%s" %
			[pad(name, 28), pct(w1), pad(str(n1), 4), pct(w0), d * 100.0, err * 100.0, flag], err]


## Rows re-ranked by the cautious end of each estimate (delta minus one error toward zero),
## so a big delta from a handful of matches doesn't outrank a solid one.
func cautious(rows: Array, worst: bool = false) -> Array:
	var kept := rows.filter(func(r): return r != null)
	return kept.map(func(r): return [(r[0] + r[2]) if worst else (r[0] - r[2]), r[1], r[2]])


func table(title: String, rows: Array, note: String = "", limit: int = -1) -> void:
	say(title)
	if note != "":
		say(note)
	var kept := rows.filter(func(r): return r != null)
	kept.sort_custom(func(a, b): return a[0] > b[0])
	if limit > 0 and kept.size() > limit:
		kept = kept.slice(0, limit)
	for r in kept:
		say(r[1])
	say()


func unit_name(entry: String) -> String:
	return entry.split("|")[0]


func unit_path(entry: String) -> String:
	return entry.split("|")[1]


func items_of(entry: String) -> Array:
	var parts := entry.split("|")
	if parts.size() < 5:
		return []
	return Array(parts[4].split("+")).filter(func(i): return i != "")


func abbr(faction: String) -> String:
	return ABBR.get(faction, faction.substr(0, 2))


## An Ascension's name without its tier numeral ("Celerity Shards II" -> "Celerity Shards"),
## so every tier of one Ascension pools its samples.
func base_name(name: String) -> String:
	for suffix in TIER_SUFFIXES:
		if name.ends_with(suffix):
			return name.substr(0, name.length() - suffix.length())
	return name


func army_names(p: Dictionary) -> Dictionary:
	var names := {}
	for u in p["army"]:
		names[unit_name(u)] = true
	return names


# ---------- Sections ----------

func _overview() -> void:
	say("REAL-GAME SIM REPORT: %d matches, %d player results" % [matches.size(), players.size()])
	var combats := matches.map(func(m): return int(m["combats"]))
	var secs := matches.map(func(m): return float(m["seconds"]))
	var draws := matches.filter(func(m): return float(m["players"][0]["result"]) == 0.5).size()
	say("Combats per match: avg %.1f (min %d, max %d); draws %d; avg %.1f min of simulation per match" %
			[mean(combats), combats.min(), combats.max(), draws, mean(secs) / 60.0])
	say()


func _factions() -> void:
	say("FACTIONS")
	var cross := {}
	var mirror := {}
	for m in matches:
		var a: Dictionary = m["players"][0]
		var b: Dictionary = m["players"][1]
		if a["faction"] == b["faction"]:
			mirror[a["faction"]] = mirror.get(a["faction"], 0) + 1
		else:
			for p in [a, b]:
				if not cross.has(p["faction"]):
					cross[p["faction"]] = []
				cross[p["faction"]].append(float(p["result"]))
	var keys := cross.keys()
	keys.sort()
	for f in keys:
		var w := mean(cross[f])
		say("  %s %s in %d cross-faction matches  (±%.1f)" % [pad(f, 14), pct(w), cross[f].size(), se(w, cross[f].size()) * 100.0])
	keys = mirror.keys()
	keys.sort()
	for f in keys:
		say("  %s mirror matches: %d" % [pad(f, 14), mirror[f]])
	var seat := matches.map(func(m): return float(m["players"][0]["result"]))
	say("  Seat check (player 0 fights at the bottom): %s winrate" % pct(mean(seat)))
	say()


func _units() -> void:
	var by_faction := {}
	for e in players:
		var p: Dictionary = e[1]
		if not by_faction.has(p["faction"]):
			by_faction[p["faction"]] = []
		by_faction[p["faction"]].append(p)
	var rows := []
	var pick_lines := []
	var factions := by_faction.keys()
	factions.sort()
	for faction in factions:
		var group: Array = by_faction[faction]
		var names := {}
		for p in group:
			names.merge(army_names(p))
		var sorted_names := names.keys()
		sorted_names.sort()
		for name in sorted_names:
			var has := []
			var hasnt := []
			for p in group:
				(has if army_names(p).has(name) else hasnt).append(float(p["result"]))
			rows.append(delta_row("%s (%s)" % [name, abbr(faction)], has, hasnt, 8))
			var share := float(has.size()) / group.size()
			pick_lines.append([share, "  %s (%s) in %s of final armies" % [pad(name, 14), abbr(faction), pct(share)]])
	table("UNITS: match winrate with the unit in the final army (vs same-faction players without it)", rows)

	# Combat level: fielded armies in every combat (many more samples).
	var samples := {}   # "faction|unit" -> [with, without]
	for m in matches:
		var factions_here := [m["players"][0]["faction"], m["players"][1]["faction"]]
		for c in m["combat_log"]:
			for side in 2:
				for u in c["armies"][side]:
					var key := "%s|%s" % [factions_here[side], unit_name(u)]
					if not samples.has(key):
						samples[key] = [[], []]
	for m in matches:
		var factions_here := [m["players"][0]["faction"], m["players"][1]["faction"]]
		for c in m["combat_log"]:
			var winner := int(c["winner"])
			for side in 2:
				var won := 1.0 if winner == side + 1 else (0.5 if winner != 1 and winner != 2 else 0.0)
				var fielded := {}
				for u in c["armies"][side]:
					fielded[unit_name(u)] = true
				for key in samples:
					var parts: PackedStringArray = key.split("|")
					if parts[0] != factions_here[side]:
						continue
					samples[key][0 if fielded.has(parts[1]) else 1].append(won)
	rows = []
	var keys := samples.keys()
	keys.sort()
	for key in keys:
		var parts: PackedStringArray = key.split("|")
		rows.append(delta_row("%s (%s)" % [parts[1], abbr(parts[0])], samples[key][0], samples[key][1], 20))
	table("UNITS: combat winrate when fielded (every combat; vs same-faction armies without it)", rows,
			"  (more samples, but early rounds weigh in; strong late units can look weaker here)")

	say("UNITS: how often they end up in the final army")
	pick_lines.sort_custom(func(a, b): return a[0] > b[0])
	for r in pick_lines:
		say(r[1])
	say()


func _paths() -> void:
	say("UPGRADE PATHS (final armies, units with 8+ samples): winrate by first upgrade")
	var paths := {}
	for e in players:
		for u in e[1]["army"]:
			var path := unit_path(u)
			var branch := "base" if path == "base" else path.substr(0, 1)
			var name := unit_name(u)
			if not paths.has(name):
				paths[name] = {}
			if not paths[name].has(branch):
				paths[name][branch] = []
			paths[name][branch].append(float(e[1]["result"]))
	var names := paths.keys()
	names.sort()
	for name in names:
		var total := 0
		for b in paths[name]:
			total += paths[name][b].size()
		if total < 8:
			continue
		var parts := []
		var branches: Array = paths[name].keys()
		branches.sort()
		for b in branches:
			parts.append("%s: %s n=%d" % [b, pct(mean(paths[name][b])), paths[name][b].size()])
		say("  %s " % pad(name, 14) + "   ".join(parts))
	say()


func _keepsakes() -> void:
	var all_items := {}
	var owned := []   # per player: {item: true}
	for e in players:
		var items := {}
		for u in e[1]["army"]:
			for i in items_of(u):
				items[i] = true
		owned.append(items)
		all_items.merge(items)
	var rows := []
	var shard_rows := []
	var names := all_items.keys()
	names.sort()
	for item in names:
		var has := []
		var hasnt := []
		for k in players.size():
			(has if owned[k].has(item) else hasnt).append(float(players[k][1]["result"]))
		var row = delta_row(item, has, hasnt, 10)
		(shard_rows if item.ends_with("Shard") else rows).append(row)
	table("KEEPSAKES: match winrate with it equipped in the final army (vs players without it)", rows)
	table("SHARDS (loose stat items equipped)", shard_rows)


func _ascensions() -> void:
	var names := {}
	for e in players:
		for a in e[1]["ascensions"]:
			names[a["name"]] = true
		for n in e[1]["offers"]:
			names[n] = true
	var rows := []
	var pick_rate := []
	var sorted_names := names.keys()
	sorted_names.sort()
	for name in sorted_names:
		var took := []
		var passed := []
		for e in players:
			var p: Dictionary = e[1]
			if not p["offers"].has(name):
				continue
			var taken: bool = p["ascensions"].any(func(a): return a["name"] == name)
			(took if taken else passed).append(float(p["result"]))
		var offered := took.size() + passed.size()
		if offered == 0:
			continue
		rows.append(delta_row(name, took, passed, 6))
		var rate := float(took.size()) / offered
		pick_rate.append([rate, "  %s offered %s taken %s" % [pad(name, 28), pad(str(offered), 4), pct(rate)]])
	table("ASCENSIONS: match winrate when taken (vs players offered it who took something else)", rows,
			"  (an Ascension offered alongside better ones still counts as 'offered')")
	say("ASCENSIONS: how often the computer takes it when offered")
	pick_rate.sort_custom(func(a, b): return a[0] > b[0])
	for r in pick_rate:
		say(r[1])
	say()


## Which Ascensions lift which units most: for each unit and Ascension, players with that
## unit in their final army who took the Ascension vs those with the unit who didn't. An
## Ascension aimed at one unit (Duelist, a hero Ascension...) is paired only with that unit.
func _ascension_units() -> void:
	var with := {}      # "unit|asc" -> results with both
	var unit_all := {}  # unit -> [[results], [ascension sets]] of players with the unit
	for e in players:
		var p: Dictionary = e[1]
		var units := army_names(p)
		var taken := {}
		var aimed := {}   # ascension -> the unit it was put on
		for a in p["ascensions"]:
			var n := base_name(a["name"])
			taken[n] = true
			if str(a.get("unit", "")) != "":
				aimed[n] = str(a["unit"])
		for u in units:
			var key_unit := "%s (%s)" % [u, abbr(p["faction"])]
			if not unit_all.has(key_unit):
				unit_all[key_unit] = []
			unit_all[key_unit].append([float(p["result"]), taken, aimed])
	var rows := []
	for key_unit in unit_all:
		var name: String = key_unit.split(" (")[0]
		var entries: Array = unit_all[key_unit]
		var ascs := {}
		for entry in entries:
			ascs.merge(entry[1])
		for asc in ascs:
			var has := []
			var hasnt := []
			for entry in entries:
				var on_it: bool = entry[1].has(asc) and (not entry[2].has(asc) or entry[2][asc] == name)
				(has if on_it else hasnt).append(entry[0])
			rows.append(delta_row(pad("%s + %s" % [key_unit, asc], 44), has, hasnt, 15))
	table("ASCENSIONS x UNITS: which Ascensions lift which units most (top 40)", cautious(rows),
			"  (players with the unit in their final army who took it vs those with the unit who didn't;\n" +
			"   tiers pooled; an Ascension put on one unit counts only for that unit; n >= 15;\n" +
			"   ranked by delta minus its error, so solid results beat lucky small ones. With this\n" +
			"   many pairings, expect a few ** rows to be chance.)", 40)
	var low := cautious(rows, true)
	low.sort_custom(func(a, b): return a[0] < b[0])
	say("ASCENSIONS x UNITS: the worst pairings (bottom 15, same ranking from the other end)")
	for r in low.slice(0, 15):
		say(r[1])
	say()


## Which Ascension pairs compound each other: the interaction between two Ascensions, i.e.
## how much more taking both is worth than the two are worth apart:
##   (both - only A) - (only B - neither)
## Players are compared within their faction, so faction strength doesn't leak in.
func _ascension_pairs() -> void:
	var by_faction := {}
	for e in players:
		var p: Dictionary = e[1]
		var taken := {}
		for a in p["ascensions"]:
			taken[base_name(a["name"])] = true
		if not by_faction.has(p["faction"]):
			by_faction[p["faction"]] = []
		by_faction[p["faction"]].append([float(p["result"]), taken])
	var rows := []
	for faction in by_faction:
		var group: Array = by_faction[faction]
		var counts := {}
		for entry in group:
			var names: Array = entry[1].keys()
			names.sort()
			for i in names.size():
				for j in range(i + 1, names.size()):
					var key := "%s|%s" % [names[i], names[j]]
					counts[key] = counts.get(key, 0) + 1
		for key in counts:
			if counts[key] < 12:
				continue
			var parts: PackedStringArray = key.split("|")
			var cells := [[], [], [], []]   # both, only A, only B, neither
			for entry in group:
				var ha: bool = entry[1].has(parts[0])
				var hb: bool = entry[1].has(parts[1])
				cells[0 if ha and hb else (1 if ha else (2 if hb else 3))].append(entry[0])
			if cells[1].size() < 5 or cells[2].size() < 5 or cells[3].size() < 5:
				continue
			var w := cells.map(func(c): return mean(c))
			var interaction: float = (w[0] - w[1]) - (w[2] - w[3])
			var err := 0.0
			for k in 4:
				err += pow(se(w[k], cells[k].size()), 2)
			err = sqrt(err)
			var flag := " **" if absf(interaction) > 2.0 * err else ""
			rows.append([interaction - err, "  %s both %s (n=%s)  A only %s  B only %s  neither %s   compound %+6.1f ±%4.1f%s" %
					[pad("%s + %s (%s)" % [parts[0], parts[1], abbr(faction)], 56), pct(w[0]), pad(str(cells[0].size()), 3),
					pct(w[1]), pct(w[2]), pct(w[3]), interaction * 100.0, err * 100.0, flag]])
	table("ASCENSION PAIRS: which compound each other most (top 30)", rows,
			"  (compound = how much more both together win than the two apart would suggest:\n" +
			"   (both - A only) - (B only - neither), within a faction; tiers pooled; both taken 12+ times;\n" +
			"   ranked by compound minus its error. These are noisy: read them as leads to test.)", 30)


func _patterns() -> void:
	say("OTHER PATTERNS")
	var first := []
	for m in matches:
		var log: Array = m["combat_log"]
		if log.is_empty() or not (int(log[0]["winner"]) in [1, 2]):
			continue
		first.append(float(m["players"][int(log[0]["winner"]) - 1]["result"]))
	if not first.is_empty():
		say("  Winning the first combat -> match winrate %s (n=%d)" % [pct(mean(first)), first.size()])
	var streak := {}
	for m in matches:
		for side in 2:
			var wins := 0
			for c in m["combat_log"].slice(0, 3):
				if int(c["winner"]) == side + 1:
					wins += 1
			if not streak.has(wins):
				streak[wins] = []
			streak[wins].append(float(m["players"][side]["result"]))
	var ks := streak.keys()
	ks.sort()
	for wins in ks:
		say("  Won %d of the first 3 combats -> %s (n=%d)" % [wins, pct(mean(streak[wins])), streak[wins].size()])
	var winners := players.filter(func(e): return float(e[1]["result"]) == 1.0).map(func(e): return e[1])
	var losers := players.filter(func(e): return float(e[1]["result"]) == 0.0).map(func(e): return e[1])
	if not winners.is_empty() and not losers.is_empty():
		var keepsakes := func(p) -> int:
			var n := 0
			for u in p["army"]:
				n += items_of(u).filter(func(i): return not i.ends_with("Shard")).size()
			return n
		say("  Final army Aura: winners %.1f, losers %.1f" % [mean(winners.map(func(p): return p["army_aura"])), mean(losers.map(func(p): return p["army_aura"]))])
		say("  Units in final army: winners %.1f, losers %.1f" % [mean(winners.map(func(p): return p["army"].size())), mean(losers.map(func(p): return p["army"].size()))])
		say("  Keepsakes equipped: winners %.1f, losers %.1f" % [mean(winners.map(keepsakes)), mean(losers.map(keepsakes))])
		say("  Winner HP left: avg %.1f" % mean(winners.map(func(p): return p["hp"])))
	var times := []
	var by_round := {}
	for m in matches:
		for c in m["combat_log"]:
			times.append(float(c["time"]))
			var r := int(c["round"])
			if not by_round.has(r):
				by_round[r] = []
			by_round[r].append(float(c["time"]))
	var long_fights := times.filter(func(t): return t >= 179.0).size()
	say("  Combat length: avg %.1fs; %d of %d hit the time limit" % [mean(times), long_fights, times.size()])
	var rounds := by_round.keys()
	rounds.sort()
	var parts := []
	for r in rounds:
		if by_round[r].size() >= 5:
			parts.append("R%d %.0fs" % [r, mean(by_round[r])])
	say("  Avg combat length by round: " + ", ".join(parts))
	say()


func _challenges() -> void:
	var by_kind := {}   # kind -> [entries], each the challenge plus the player's result
	for row in players:
		for c in row[1].get("challenges", []):
			if not by_kind.has(c["kind"]):
				by_kind[c["kind"]] = []
			by_kind[c["kind"]].append({"c": c, "result": row[1]["result"]})
	if by_kind.is_empty():
		return
	say("CHALLENGES: picks, levels reached and scores (by display round)")
	var total := 0
	for kind in by_kind:
		total += by_kind[kind].size()
	for kind in ["Survive", "Slay", "Excel"]:
		var entries: Array = by_kind.get(kind, [])
		if entries.is_empty():
			say("  %s  never picked" % pad(kind, 8))
			continue
		var levels := [0, 0, 0, 0]
		var results := []
		for e in entries:
			levels[clampi(int(e["c"]["level"]), 0, 3)] += 1
			results.append(e["result"])
		var avg_level := 0.0
		for l in 4:
			avg_level += l * levels[l]
		avg_level /= entries.size()
		say("  %s picked %s (n=%d)   levels 0/1/2/3: %d/%d/%d/%d   avg level %.2f   match winrate %s" % [pad(kind, 8),
				pct(float(entries.size()) / total), entries.size(), levels[0], levels[1], levels[2], levels[3], avg_level, pct(mean(results))])
		var rounds := {}
		for e in entries:
			var r := int(e["c"]["round"])
			if not rounds.has(r):
				rounds[r] = []
			rounds[r].append(e["c"])
		var keys := rounds.keys()
		keys.sort()
		for r in keys:
			var scores := []
			var lv := []
			for c in rounds[r]:
				scores.append(float(c["score"]))
				lv.append(float(c["level"]))
			scores.sort()
			say("      round %d: n=%d  score median %.0f (min %.0f, max %.0f)  avg level %.2f" % [(r + 1) / 2, scores.size(),
					scores[scores.size() / 2], scores[0], scores[-1], mean(lv)])
	say()


## --probe-challenges: every army at each Neutral Encounter round ran all three challenges.
## Score percentiles per challenge and round, and how many reached each level, to set the
## thresholds by.
func _challenge_probes() -> void:
	var rows := {}   # "kind|round" -> [probe, ...]
	for row in players:
		for probe in row[1].get("probes", []):
			var key := "%s|%d" % [probe["kind"], int(probe["round"])]
			if not rows.has(key):
				rows[key] = []
			rows[key].append(probe)
	if rows.is_empty():
		return
	say("CHALLENGE PROBES: every army ran each challenge at each Neutral Encounter round")
	say("  (score percentiles p10/p25/p50/p75/p90; share reaching level 1/2/3 with the current thresholds)")
	for kind in ["Survive", "Slay", "Excel"]:
		for r in [5, 9, 13, 17]:
			var key := "%s|%d" % [kind, r]
			if not rows.has(key):
				continue
			var list: Array = rows[key]
			var scores := list.map(func(p): return float(p["score"]))
			scores.sort()
			var at := func(q: float) -> float: return scores[clampi(int(q * (scores.size() - 1)), 0, scores.size() - 1)]
			var reach := [0, 0, 0]
			for p in list:
				for l in 3:
					if int(p["level"]) > l:
						reach[l] += 1
			say("  %s round %d (n=%d): %.0f / %.0f / %.0f / %.0f / %.0f   L1 %s  L2 %s  L3 %s" % [pad(kind, 8), (r + 1) / 2, list.size(),
					at.call(0.1), at.call(0.25), at.call(0.5), at.call(0.75), at.call(0.9),
					pct(float(reach[0]) / list.size()), pct(float(reach[1]) / list.size()), pct(float(reach[2]) / list.size())])
	say()


## Each Dimension: how many matches, how long they ran, and each faction's winrate in it.
func _dimensions() -> void:
	var by_dim := {}
	for m in matches:
		var d: String = m.get("dimension", "")
		if d == "":
			continue
		if not by_dim.has(d):
			by_dim[d] = []
		by_dim[d].append(m)
	if by_dim.is_empty():
		return
	say("DIMENSIONS: matches, length and faction winrates")
	var names := by_dim.keys()
	names.sort()
	for d in names:
		var list: Array = by_dim[d]
		var combats := list.map(func(m): return float(m["combats"]))
		var factions := {}
		for m in list:
			for p in m["players"]:
				if not factions.has(p["faction"]):
					factions[p["faction"]] = []
				factions[p["faction"]].append(float(p["result"]))
		var parts := []
		var fnames := factions.keys()
		fnames.sort()
		for fac in fnames:
			parts.append("%s %s (n=%d)" % [abbr(fac), pct(mean(factions[fac])), factions[fac].size()])
		say("  %s %d matches, %.1f combats on average   %s" % [pad(d, 9), list.size(), mean(combats), "   ".join(parts)])
	say()
