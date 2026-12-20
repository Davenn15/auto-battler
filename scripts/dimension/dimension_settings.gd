class_name DimensionSettings
extends Resource
## Every Dimension number in one place (data/dimensions/dimension_settings.tres).

@export_group("Odds")
## Relative chance of each Dimension (0 = never).
@export var kadd_weight := 1.0
@export var zip_nen_weight := 1.0
@export var telpario_weight := 1.0
@export var murderworld_weight := 1.0
@export var calil_hoarn_weight := 1.0
@export var forn_weight := 1.0

const WEIGHT_PROPS := ["kadd_weight", "zip_nen_weight", "telpario_weight", "murderworld_weight", "calil_hoarn_weight", "forn_weight"]


## Dimension `kind`'s relative chance.
func weight(kind: int) -> float:
	return maxf(float(get(WEIGHT_PROPS[kind])), 0.0) if kind >= 0 and kind < WEIGHT_PROPS.size() else 0.0

@export_group("Kadd")
## Extra max health, as a share (0.25 = +25%).
@export var kadd_health := 0.25
## Extra Might, as a share of base Might.
@export var kadd_might := 0.2
## Range change in cells (never below 1).
@export var kadd_range := -1

@export_group("Zip-Nen")
## Insight every unit starts combat with.
@export var zip_nen_insight := 10.0
## Insight gained per second of combat.
@export var zip_nen_insight_per_second := 1.5

@export_group("Telpario")
@export var telpario_start_aura := 10
@export var telpario_max_aura := 10

@export_group("Murderworld")
## Per Slaked stack: extra Might, Celerity and Insight, as a share of base (0.1 = +10%).
@export var slaked_attributes := 0.1
## Per Slaked stack: taken off each Ward.
@export var slaked_wards := 5.0

@export_group("Calil Hoarn")
## Seconds into combat when the ice monsters drop.
@export var ice_monster_drop_at := 15.0
## The ice monster's health and attributes grow by this share per round after the first
## (display rounds: 0.15 = +15% each).
@export var ice_monster_growth_per_round := 0.15

@export_group("Forn")
## What a unit starting combat on the Chosen hex gains: size, max health, Might, Celerity,
## Insight and each Ward, as a share (0.15 = +15%).
@export var forn_bonus := 0.15
