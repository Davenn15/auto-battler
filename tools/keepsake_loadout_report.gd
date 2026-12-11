extends SceneTree
## Best 3-Keepsake loadouts per unit, from a tools/real_sim run (its combats' unit_stats).
##
##   godot --headless --path . -s tools/keepsake_loadout_report.gd -- tools/sim_results/real_<time> [--min N]
##
## For every unit fielded with exactly three full Keepsakes (Shards don't count), its loadout
## is those three, in any order. For each unit it lists the loadout with the highest:
##   - winrate: combats its side won (a draw counts half);
##   - damage: average damage dealt per combat (a summon's counts for its summoner);
##   - support: average healing plus shielding given per combat (its own Regeneration
##     included, like the Support meter);
##   - tank: average damage taken per combat (health lost plus shield soaked).
## Only loadouts seen in at least --min combats (default 5) count. Writes keepsake_loadouts.txt
## next to matches.jsonl and prints it.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else ""
	var min_n := int(args[args.find("--min") + 1]) if args.has("--min") else 5
	if folder == "" or not FileAccess.file_exists(folder.path_join("matches.jsonl")):
		print("No matches.jsonl in '%s'" % folder)
		quit(1)
		return
	var rows := {}         # "unit\tloadout" -> {unit, loadout, n, wins, damage, support, tank}
	var fielded := {}      # unit -> combats fielded
	var full_three := {}   # unit -> combats fielded with three full Keepsakes
	var matches := 0
	var combats := 0
	var file := FileAccess.open(folder.path_join("matches.jsonl"), FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line == "":
			continue
		var match_record = JSON.parse_string(line)
		if match_record == null:
			continue
		matches += 1
		for combat in match_record.get("combat_log", []):
			if not combat.has("unit_stats"):
				continue
			combats += 1
			var winner := int(combat["winner"])
			for side in 2:
				var won := 1.0 if winner == side + 1 else (0.5 if winner == 0 else 0.0)
				for entry in combat["unit_stats"][side]:
					var parts: PackedStringArray = str(entry[0]).split("|", true, 4)
					var unit := parts[0]
					fielded[unit] = fielded.get(unit, 0) + 1
					var keepsakes: Array = Array(parts[4].split("+", false)).filter(func(k): return not k.ends_with("Shard"))
					if keepsakes.size() != 3:
						continue
					full_three[unit] = full_three.get(unit, 0) + 1
					keepsakes.sort()
					var loadout := " + ".join(keepsakes)
					var key := unit + "\t" + loadout
					var row: Dictionary = rows.get(key, {"unit": unit, "loadout": loadout, "n": 0, "wins": 0.0,
							"damage": 0.0, "support": 0.0, "tank": 0.0})
					row["n"] += 1
					row["wins"] += won
					row["damage"] += float(entry[1])
					row["support"] += float(entry[2])
					row["tank"] += float(entry[3])
					rows[key] = row
	var out := PackedStringArray()
	out.append("Keepsake loadouts: %d matches, %d combats with unit stats, from %s" % [matches, combats, folder])
	out.append("Loadouts need at least %d combats to count. Damage, support and tank are per-combat averages." % min_n)
	out.append("")
	var units: Array = fielded.keys()
	units.sort_custom(func(a, b): return a.to_lower() < b.to_lower())
	for unit in units:
		var all: Array = rows.values().filter(func(r): return r["unit"] == unit)
		var seen: Array = all.filter(func(r): return r["n"] >= min_n)
		out.append("%s  (fielded %d times, %d with 3 full Keepsakes, %d different loadouts)" % [unit,
				fielded[unit], full_three.get(unit, 0), all.size()])
		if seen.is_empty():
			out.append("    no loadout seen %d+ times" % min_n)
			out.append("")
			continue
		for spec in [["Winrate", "wins", "%5.1f%% won", 100.0], ["Damage", "damage", "%7.0f damage", 1.0],
				["Support", "support", "%7.0f support", 1.0], ["Tank", "tank", "%7.0f taken", 1.0]]:
			var best: Dictionary = seen[0]
			for r in seen:
				var value: float = r[spec[1]] / r["n"]
				var top: float = best[spec[1]] / best["n"]
				if value > top or (value == top and r["n"] > best["n"]):
					best = r
			var shown: String = spec[2] % (best[spec[1]] / best["n"] * spec[3])
			out.append("    %-8s %-62s %s  (n=%d)" % [spec[0], best["loadout"], shown, best["n"]])
		out.append("")
	var text := "\n".join(out)
	var report := FileAccess.open(folder.path_join("keepsake_loadouts.txt"), FileAccess.WRITE)
	report.store_string(text + "\n")
	report.close()
	print(text)
	quit()
