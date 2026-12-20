@tool

class_name UnitData
extends Resource
@export var display_name: String = "Unit"
## Shop tier (1-4). Sets how much Aura this unit costs; see Economy.tier_aura_costs.
@export_range(1, 4) var tier: int = 1

## Only created by other units, like Sumpton's blade bag. Never bought or drafted.
@export var summon_only: bool = false
## Not in the game yet: shows in the Glossary (to help plan a faction) but is never bought,
## drafted or simmed.
@export var glossary_only: bool = false

@export_group("Upgrades")
## The choices for this unit's first upgrade. Each holds its own follow-up choices.
@export var upgrades: Array[Upgrade] = []

@export var max_health: float = 1000.0
## How far this unit can attack, in hex cells. 1 = melee (adjacent cells only).
@export_range(1, 10, 1, "or_greater") var attack_range_cells: int = 1
## Where computer-run armies (random battles, the sims, the computer opponent) place this
## unit. Its upgrades can change it (Upgrade.placement).
##   Front: the front row; it counts as a front-liner, whatever its range.
##   Second Row: one row behind the front, preferably right behind a front-liner.
##   Back: as far back as it can stand.
##   Ranged: behind its team's front-liners, where its attack range reaches best.
enum Placement { FRONT, SECOND_ROW, BACK, RANGED }
@export var placement: Placement = Placement.FRONT
@export_range(0.0, 1.0, 0.01, "or_greater") var wrack_chance: float = 0.25
@export_range(0.0, 5.0, 0.05, "or_greater") var wrack_damage: float = 0.3
@export var health_regen: float = 2.0   # health restored per second during combat
## Charge gained per second during combat, before Insight adds to it (see Stats.charge_regen).
## Only used with the Insight rework (Stats.insight_charge_regen).
@export var charge_regen: float = 0.5

@export var passives: Array[Passive] = []

@export var gambit: Gambit
@export var max_charge: float = 100.0
## A second Gambit (Dorrigan), with its own Charge bar: every Charge gain fills both bars,
## and each Gambit is cast when its own bar is full. Starts with Starting Charge too.
@export var second_gambit: Gambit
@export var second_max_charge: float = 100.0
@export var starting_charge: float = 0.0
@export var charge_on_attack: float = 7       # flat, when this unit's attack hits
@export var charge_on_hit: float = 2.5           # flat, when this unit takes an attack hit
@export var charge_per_damage: float = 0.03      # extra charge per point of damage taken

@export var sprite: Texture2D
## The unit's accent colour: what effects it gains later are drawn in (a Beam from Laser
## Optics, say). Leave it transparent to have it picked from the sprite (UnitAccent).
@export var accent_color: Color = Color(0, 0, 0, 0)
## Floats off the ground: a gentle bob over a shadow that shrinks as it rises. Picture only.
@export var hovers: bool = false
## With `hovers`: this many rows at the bottom of the sprite stay on the ground while the
## rest floats (Petrikor's helper under its head). In battle the ground part shuffles about
## and trails behind when the unit moves. Picture only.
@export_range(0, 256) var ground_rows: int = 0
## Its own melee attack animation, in place of the generic swing and lunge (none = generic).
@export var attack_animation: AttackAnimation
## Its own attack sound (none = the generic melee or ranged one).
@export var attack_sound: AudioStream


@export_group("Attributes")
@export var might: float = 100.0
@export var celerity: float = 100.0
@export var insight: float = 100.0

@export_group("Wards")
@export var might_ward: float = 20.0
@export var celerity_ward: float = 20.0
@export var insight_ward: float = 20.0

@export_group("Combat")
## The damage type of this unit's basic attacks.
@export_enum("Might:0", "Celerity:2", "Insight:1") var attack_damage_type: int = 0

@export_group("Class")
## The unit's main role, shown as a chip in the shop, its hover box and the Glossary (see UnitClass).
@export_enum("None", "Tank", "Fighter", "Carry", "Assassin", "Caster", "Support", "Specialist") var unit_class: int = 0
## The damage type its chip shows: Auto follows attack_damage_type; set it for a unit whose
## damage is mostly another type, or Mixed.
@export_enum("Auto:0", "Might:1", "Celerity:3", "Insight:2", "Mixed:4") var damage_label: int = 0


func get_base_stat(stat: Stats.Stat) -> float:
	match stat:
		Stats.Stat.MIGHT: return might
		Stats.Stat.INSIGHT: return insight
		Stats.Stat.CELERITY: return celerity
		Stats.Stat.MIGHT_WARD: return might_ward
		Stats.Stat.INSIGHT_WARD: return insight_ward
		Stats.Stat.CELERITY_WARD: return celerity_ward
		Stats.Stat.WRACK_CHANCE: return wrack_chance
		Stats.Stat.WRACK_DAMAGE: return wrack_damage
	return 0.0


## The name as players see it: as written when it has capitals ("M-Path", "Mother-Chip"),
## otherwise capitalized ("von carrow" -> "Von Carrow").
func get_title() -> String:
	return display_name if display_name != display_name.to_lower() else display_name.capitalize()


## The adjective for a unit on `chosen` (its upgrades, in order): the deepest one's own
## Adjective if it has one, otherwise its path's name (the first upgrade's). "" with none.
static func path_adjective(chosen: Array) -> String:
	for i in range(chosen.size() - 1, -1, -1):
		var upgrade: Upgrade = chosen[i]
		if upgrade.adjective != "":
			return upgrade.adjective
	if chosen.is_empty():
		return ""
	var first: Upgrade = chosen[0]
	return first.upgrade_name if first.upgrade_name not in ["", "Upgrade"] else ""
