class_name LullingNoteStatus
extends NoteStatus
## A Lulling note (Prancelot B): it puts the enemy it reaches to Sleep for Sleep Time
## seconds, waking early once it takes Wake Share of its max health in damage. The Gambit
## sends one to each enemy in its area (see LullabyGambit); with B2, every Every attacks one
## goes to the enemy within his attack range that the fewest allies are targeting (the
## nearest of them on a tie).

const LULL_COLOR := Color("c9519c")   # rose, like the Sleep "Zz"

var sleep_time: float
var wake_share: float
var ward_cut: float = 0.0


func _init(p_every: int, p_sleep_time: float, p_wake_share: float) -> void:
	super(p_every, 0)
	sleep_time = p_sleep_time
	wake_share = p_wake_share
	color = LULL_COLOR


func _pick_target(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_count := 0
	var best_dist := 0
	for node in unit.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or not enemy.alive or enemy.team == unit.team or not unit._is_valid_target(enemy):
			continue
		var dist := unit.grid.get_distance(unit.cell, enemy.cell)
		if dist > unit.attack_range:
			continue
		var count := 0
		for other in unit.get_tree().get_nodes_in_group("units"):
			var ally := other as BattleUnit
			if ally != null and ally != unit and ally.alive and ally.team == unit.team and ally.target == enemy:
				count += 1
		if best == null or count < best_count or (count == best_count and dist < best_dist):
			best = enemy
			best_count = count
			best_dist = dist
	return best


## Puts `target` to sleep (a new Sleep replaces an old one). `strength` multiplies the
## time (Crescendo's potency; a Wracking control effect from the Gambit).
func _arrive(_unit, target: BattleUnit, strength: float) -> Status:
	if target.is_cc_immune():
		target.show_float_text("Immune", Color(0.8, 0.8, 0.8))
		return null
	for old in target.statuses.duplicate():
		if old is SleepStatus:
			target.remove_status(old)   # a new lullaby restarts the sleep
	var sleep := SleepStatus.new(sleep_time * strength, target.max_health * wake_share, minf(ward_cut, 0.95))
	target.add_status(sleep)
	return sleep
