class_name Challenge
extends RefCounted
## Challenge Combats (temp name): a special Encounter that replaces one random Neutral
## Ascension Encounter each match. The player picks one of three challenges, plans as for a
## normal combat, then fights a preset enemy for a score:
##   Survive: The Mirrored One, a boss that keeps growing. Score: seconds survived.
##   Slay:    a steady trickle of Kreebles from the board's edges. Score: kills.
##   Excel:   the Monolith, which pulses when damaged. Score: damage dealt to it.
## Three levels, with thresholds rising with the round. The highest level reached gives
## random rewards from the buckets (Reserve, Keepsakes, Max Aura); nothing is lost either way.
## The numbers are in data/challenges/challenge_settings.tres (ChallengeSettings).

enum Kind { SURVIVE, SLAY, EXCEL }
enum Bucket { RESERVE, KEEPSAKES, MAX_AURA }

const KINDS := [Kind.SURVIVE, Kind.SLAY, Kind.EXCEL]
const NAMES := {Kind.SURVIVE: "Survive", Kind.SLAY: "Slay", Kind.EXCEL: "Excel"}
const ENEMY_NAMES := {Kind.SURVIVE: "The Mirrored One", Kind.SLAY: "Kreebles", Kind.EXCEL: "The Monolith"}
const BLURBS := {
	Kind.SURVIVE: "Last as long as you can against The Mirrored One, which grows stronger over time.",
	Kind.SLAY: "Kill as many Kreebles as you can before time runs out.",
	Kind.EXCEL: "Deal as much damage as you can to the Monolith before time runs out.",
}
const BUCKET_NAMES := {Bucket.RESERVE: "Reserve", Bucket.KEEPSAKES: "Keepsakes", Bucket.MAX_AURA: "Max Aura"}
const SETTINGS_PATH := "res://data/challenges/challenge_settings.tres"
## The first Neutral Encounter's round: thresholds and enemies grow per round after it.
const FIRST_ROUND := 5

static var _settings: ChallengeSettings


static func settings() -> ChallengeSettings:
	if _settings == null:
		_settings = load(SETTINGS_PATH) as ChallengeSettings
		if _settings == null:
			_settings = ChallengeSettings.new()
	return _settings


# ---------- Schedule ----------

## The round of the match's challenge, picked with `rng_seed` from the Neutral Encounters in
## the settings (the same seed gives the same round, so both players online agree).
## 0 if none can come.
static func pick_round(rng_seed: int) -> int:
	var choices: Array[int] = []
	for k in settings().neutral_encounters:
		if k >= 1 and k <= MatchRules.MAX_ASCENSION_TIER:
			choices.append(neutral_round(k))
	if choices.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return choices[rng.randi() % choices.size()]


## The round of the `k`th Neutral Encounter (1st = round 5, 2nd = round 9, ...).
static func neutral_round(k: int) -> int:
	return 4 * k + 1


static func is_challenge_round(player: PlayerState, round_number: int) -> bool:
	return player != null and player.challenge_round > 0 and round_number == player.challenge_round


## Display rounds since the first round a challenge can come (0 for that round).
static func round_step(round_number: int) -> int:
	return maxi(MatchRules.display_round(round_number) - MatchRules.display_round(FIRST_ROUND), 0)


# ---------- Levels ----------

## What reaching level 1, 2 and 3 takes at `round_number`: seconds survived, kills or damage.
static func thresholds(kind: Kind, round_number: int) -> Array[float]:
	var s := settings()
	var base: Array[float] = []
	var growth := 0.0
	match kind:
		Kind.SURVIVE:
			base = s.survive_thresholds
		Kind.SLAY:
			base = s.slay_thresholds
			growth = s.slay_threshold_growth
		Kind.EXCEL:
			base = s.excel_thresholds
			growth = s.excel_threshold_growth
	var scale := 1.0 + growth * round_step(round_number)
	var result: Array[float] = []
	for value in base:
		result.append(roundf(value * scale) if kind != Kind.SURVIVE else value)
	return result


## The highest level (0 to 3) that `score` reaches.
static func level_for(kind: Kind, round_number: int, score: float) -> int:
	var level := 0
	for value in thresholds(kind, round_number):
		if score >= value:
			level += 1
	return level


## How far `score` goes toward level 3, as a share (0 to 1, past the last threshold counts
## as 1). For the computer, to rank plans that reach the same level.
static func progress(kind: Kind, round_number: int, score: float) -> float:
	var t := thresholds(kind, round_number)
	if t.is_empty() or t[t.size() - 1] <= 0.0:
		return 0.0
	return clampf(score / t[t.size() - 1], 0.0, 1.0)


## The level reached plus the share of the way to the next (0 to 3), for the computer to
## rank plans and challenges by.
static func value_of(kind: Kind, round_number: int, score: float) -> float:
	var t := thresholds(kind, round_number)
	var level := level_for(kind, round_number, score)
	if level >= t.size():
		return float(t.size())
	var low := t[level - 1] if level > 0 else 0.0
	return level + clampf((score - low) / maxf(t[level] - low, 0.001), 0.0, 1.0)


## How long the fight lasts at most, in seconds.
static func time_limit(kind: Kind) -> float:
	match kind:
		Kind.SURVIVE:
			return settings().survive_time_cap
		Kind.SLAY:
			return settings().slay_time
	return settings().excel_time


## "12 s", "20 kills", "6,000 damage": a score or threshold as text.
static func score_text(kind: Kind, value: float) -> String:
	match kind:
		Kind.SURVIVE:
			return "%.1f s" % value if value < 10.0 and value != floorf(value) else "%d s" % int(value)
		Kind.SLAY:
			return "%d kill%s" % [int(value), "" if int(value) == 1 else "s"]
	return "%s damage" % _thousands(int(value))


static func _thousands(n: int) -> String:
	var text := str(absi(n))
	var out := ""
	while text.length() > 3:
		out = "," + text.substr(text.length() - 3) + out
		text = text.substr(0, text.length() - 3)
	return ("-" if n < 0 else "") + text + out


# ---------- Rewards ----------

## The rewards for reaching `level` (0 = none): random buckets, which can repeat, each
## giving its amount for that level. [{bucket, amount}, ...]
static func roll_rewards(level: int, rng: RandomNumberGenerator = null) -> Array:
	var s := settings()
	var rewards := []
	if level < 1:
		return rewards
	var index := mini(level, 3) - 1
	var rolls: int = s.rolls_per_level[index] if index < s.rolls_per_level.size() else 0
	for i in rolls:
		var bucket: int = (rng.randi() if rng != null else randi()) % Bucket.size()
		rewards.append({"bucket": bucket, "amount": bucket_amount(bucket, level)})
	return rewards


static func bucket_amount(bucket: int, level: int) -> int:
	var s := settings()
	var amounts: Array[int] = s.reserve_reward
	match bucket:
		Bucket.KEEPSAKES:
			amounts = s.keepsake_reward
		Bucket.MAX_AURA:
			amounts = s.max_aura_reward
	var index := clampi(level, 1, 3) - 1
	return amounts[index] if index < amounts.size() else 0


## Gives `player` the rewards: Reserve, random full Keepsakes into their inventory, and a
## higher Aura income cap (Max Aura only raises the cap).
static func apply_rewards(player: PlayerState, rewards: Array) -> void:
	for reward in rewards:
		var amount := int(reward["amount"])
		match int(reward["bucket"]):
			Bucket.RESERVE:
				player.reserve += amount
			Bucket.KEEPSAKES:
				var made := MatchRules.keepsakes()
				for i in amount:
					if not made.is_empty():
						player.inventory.append(made[randi() % made.size()])
			Bucket.MAX_AURA:
				player.max_aura_bonus += amount


## "+8 Reserve, +2 Keepsakes": the rewards as text, the same buckets added together.
static func rewards_text(rewards: Array) -> String:
	if rewards.is_empty():
		return "No reward"
	var totals := {}
	for reward in rewards:
		totals[int(reward["bucket"])] = totals.get(int(reward["bucket"]), 0) + int(reward["amount"])
	var parts := PackedStringArray()
	for bucket in [Bucket.RESERVE, Bucket.KEEPSAKES, Bucket.MAX_AURA]:
		if totals.has(bucket):
			var amount: int = totals[bucket]
			var label: String = BUCKET_NAMES[bucket]
			if bucket == Bucket.KEEPSAKES and amount == 1:
				label = "Keepsake"
			parts.append("+%d %s" % [amount, label])
	return ", ".join(parts)


## "Level 1: 2 rewards (4 Reserve, 1 Keepsake or 4 Max Aura each)": what each level gives.
static func level_reward_text(level: int) -> String:
	var s := settings()
	var index := clampi(level, 1, 3) - 1
	var rolls: int = s.rolls_per_level[index] if index < s.rolls_per_level.size() else 0
	var k := bucket_amount(Bucket.KEEPSAKES, level)
	return "%d rewards, each %d Reserve, %d Keepsake%s or %d Max Aura" % [rolls, bucket_amount(Bucket.RESERVE, level),
			k, "" if k == 1 else "s", bucket_amount(Bucket.MAX_AURA, level)]
