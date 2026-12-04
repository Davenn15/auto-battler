extends SceneTree
## Keepsake effectiveness per unit from balance-sim _units.csv files (one subfolder per worker).
##   godot --headless --path . -s res://tools/keepsake_report.gd -- <results folder>
## Writes keepsake_report.txt and keepsake_by_unit.csv into that folder.
## Lift = win (0/1) minus the same unit's average win rate with the same number of items
## in the same ARV bucket (10 wide), averaged over rows that carried the item.

const MIN_N := 40
var rows: Array = []

func _initialize() -> void:
	var root: String = OS.get_cmdline_user_args()[0]
	for d in DirAccess.get_directories_at(root):
		for f in DirAccess.get_files_at(root + "/" + d):
			if f.ends_with("_units.csv"):
				_load(root + "/" + d + "/" + f)
	print("rows: ", rows.size())
	var base := {}   # unit|bucket|n -> [wins, count, dmg]
	for r in rows:
		var k := _bk(r)
		if not base.has(k): base[k] = [0.0, 0, 0.0]
		base[k][0] += r.w; base[k][1] += 1; base[k][2] += r.dmg
	var lift := {}   # unit -> item -> [sum_lift, n, sum_dmg_ratio]
	var overall := {}   # item -> [sum_lift, n, units set]
	for r in rows:
		var b: Array = base[_bk(r)]
		if b[1] < 8: continue
		var l: float = r.w - b[0] / b[1]
		var dr: float = r.dmg / maxf(b[2] / b[1], 1.0)
		var seen := {}
		for item in r.items:
			if seen.has(item): continue
			seen[item] = true
			if not lift.has(r.unit): lift[r.unit] = {}
			if not lift[r.unit].has(item): lift[r.unit][item] = [0.0, 0, 0.0]
			lift[r.unit][item][0] += l; lift[r.unit][item][1] += 1; lift[r.unit][item][2] += dr
			if not overall.has(item): overall[item] = [0.0, 0]
			overall[item][0] += l; overall[item][1] += 1
	var out := PackedStringArray()
	out.append("OVERALL (avg win-rate lift across all units, n rows)")
	var items := overall.keys()
	items.sort_custom(func(a, b): return overall[a][0] / overall[a][1] > overall[b][0] / overall[b][1])
	for it in items:
		out.append("  %-26s %+6.1f%%  n=%d  %s" % [it, 100.0 * overall[it][0] / overall[it][1], overall[it][1], "shard" if it.ends_with("Shard") else ""])
	out.append("")
	out.append("PER UNIT (n >= %d): lift in win rate, damage vs baseline" % MIN_N)
	var csv := PackedStringArray(["unit,item,n,win_lift,damage_ratio"])
	var units := lift.keys()
	units.sort()
	for u in units:
		var list := []
		for it in lift[u]:
			var e: Array = lift[u][it]
			csv.append("%s,%s,%d,%.4f,%.3f" % [u, it, e[1], e[0] / e[1], e[2] / e[1]])
			if e[1] >= MIN_N:
				list.append([it, e[0] / e[1], e[1], e[2] / e[1]])
		list.sort_custom(func(a, b): return a[1] > b[1])
		out.append("%s" % u)
		var parts := PackedStringArray()
		for x in list.slice(0, 5):
			parts.append("%s %+.0f%% (dmg x%.2f, n%d)" % [x[0], 100 * x[1], x[3], x[2]])
		out.append("  best:  " + "; ".join(parts))
		parts = PackedStringArray()
		for x in list.slice(maxi(list.size() - 3, 0)):
			parts.append("%s %+.0f%% (dmg x%.2f, n%d)" % [x[0], 100 * x[1], x[3], x[2]])
		out.append("  worst: " + "; ".join(parts))
	var f := FileAccess.open(root + "/keepsake_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f = FileAccess.open(root + "/keepsake_by_unit.csv", FileAccess.WRITE)
	f.store_string("\n".join(csv))
	print("written")
	quit()

func _bk(r) -> String:
	return "%s|%d|%d" % [r.unit, r.arv / 10, mini(r.items.size(), 6)]

func _load(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var head := f.get_csv_line()
	var ix := {}
	for i in head.size(): ix[head[i]] = i
	while not f.eof_reached():
		var c := f.get_csv_line()
		if c.size() < head.size(): continue
		var res: String = c[ix["result"]]
		if res != "win" and res != "loss": continue
		var items := []
		for s in c[ix["keepsakes"]].split(";"):
			if s.strip_edges() != "": items.append(s.strip_edges())
		rows.append({"unit": c[ix["unit"]], "arv": c[ix["arv"]].to_int(), "w": 1.0 if res == "win" else 0.0,
				"dmg": c[ix["damage"]].to_float(), "items": items})
