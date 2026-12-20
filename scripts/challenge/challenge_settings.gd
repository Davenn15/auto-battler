class_name ChallengeSettings
extends Resource
## Every number for Challenge Combats (temp name), in one place to edit:
## data/challenges/challenge_settings.tres. See Challenge for the rules that read them.
##
## "Round step" below means each display round after the first round a challenge can come
## (the first Neutral Encounter's round): later challenges get tougher enemies and higher
## thresholds by that much per round.

@export_group("Schedule")
## Neutral Encounters (1st, 2nd, ...) the challenge may replace, one picked at random per
## match. 1 = the first Neutral Encounter (tier 1).
@export var neutral_encounters: Array[int] = [1, 2, 3, 4]

@export_group("Rewards")
## Reward rolls for reaching level 1, 2 and 3 (not cumulative: the highest level reached).
@export var rolls_per_level: Array[int] = [2, 2, 3]
## Each bucket's reward at level 1, 2 and 3.
@export var reserve_reward: Array[int] = [4, 8, 12]
@export var keepsake_reward: Array[int] = [1, 2, 3]
@export var max_aura_reward: Array[int] = [4, 8, 12]

@export_group("Survive: The Mirrored One")
## Seconds survived for level 1, 2 and 3 (the boss grows instead of these thresholds):
## level 1 from the start, +1 per 10 s survived, at most 3 (user's rule, 2026-12-20).
@export var survive_thresholds: Array[float] = [0.0, 10.0, 20.0]
## The fight ends here, whoever is standing.
@export var survive_time_cap: float = 60.0
## Overtime: at this time its stats jump once and all its damage becomes Pure.
@export var survive_overtime_at: float = 30.0
## Overtime's one-time multiplier on its attributes (Might, Celerity, Insight).
@export var survive_overtime_attributes: float = 2.5
## Its health and attributes grow by this share per round step (0.15 = +15%).
@export var survive_growth_per_round: float = 0.2

@export_group("Slay: Kreebles")
## Kills for level 1, 2 and 3 at the first round a challenge can come.
@export var slay_thresholds: Array[float] = [12.0, 20.0, 28.0]
## Thresholds grow by this share per round step.
@export var slay_threshold_growth: float = 0.15
@export var slay_time: float = 30.0
## Seconds between Kreebles at the start, and at the end (it speeds up across the fight).
@export var slay_spawn_interval_start: float = 0.9
@export var slay_spawn_interval_end: float = 0.45
## Kreebles come this share faster per round step (the intervals are divided by 1 + this x step).
@export var slay_spawn_rate_growth: float = 0.15
## Kreebles on the board at once, at most (plus 1 per round step).
@export var slay_max_alive: int = 14
## Kreebles' health and attributes grow by this share per round step.
@export var slay_growth_per_round: float = 0.2

@export_group("Excel: The Monolith")
## Damage for level 1, 2 and 3 at the first round a challenge can come.
@export var excel_thresholds: Array[float] = [6000.0, 11000.0, 17000.0]
## Thresholds grow by this share per round step.
@export var excel_threshold_growth: float = 0.25
@export var excel_time: float = 30.0
## A pulse comes after this much damage taken.
@export var excel_pulse_every_damage: float = 1500.0
## Each pulse adds this much to each of its Wards (a Bolster), for the rest of the fight.
@export var excel_pulse_wards: float = 6.0
## Pulse damage to each enemy: Max at its feet, falling to Min at Range cells or further.
@export var excel_pulse_damage_max: float = 120.0
@export var excel_pulse_damage_min: float = 20.0
@export var excel_pulse_range: int = 7
## Pulse damage grows by this share per round step.
@export var excel_growth_per_round: float = 0.15
