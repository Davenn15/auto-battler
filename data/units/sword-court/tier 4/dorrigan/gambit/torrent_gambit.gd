class_name TorrentGambit
extends Gambit
## Dorrigan's Second Gambit: her soul orb looses a torrent of soul blades at the enemy her
## pureblade is lodged in (First Gambit), wherever it is, each dealing Insight damage. It
## waits (can't be cast) while nothing is lodged.

@export var blades: int = 8
@export var damage: float = 35.0
@export var scaling: float = 0.2   # times her Insight
## A1: more blades, plus more again for each lodged enemy that has died this combat.
@export var extra_blades: int = 0
@export var blades_per_lodged_death: int = 0

const GAP := 0.06   # seconds between blades
const HALO_META := &"dorrigan_blade_halo"


func can_use(caster: BattleUnit) -> bool:
	return lodged_enemy(caster) != null


## The cast begins: her orb lights up and the blades start forming in a ring around it.
func on_cast(caster: BattleUnit) -> void:
	if not KeepsakeVfx.enabled():
		return
	var count := blade_count(caster)
	var orb := DorriganFx.SoulOrb.new()
	orb.unit = caster
	orb.orbit = false
	orb.lifetime = cast_time + count * GAP + 0.4
	caster.add_child(orb)
	var halo := DorriganFx.BladeHalo.new()
	halo.unit = caster
	halo.count = count
	halo.form_time = maxf(cast_time * 0.8 - DorriganFx.BladeHalo.APPEAR, 0.0)
	halo.z_index = 12
	caster.get_tree().current_scene.add_child(halo)
	halo.global_position = DorriganFx.orb_point(caster)
	caster.set_meta(HALO_META, halo)


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var halo = null   # none when effects are off (get_meta with a null default still errors)
	if caster.has_meta(HALO_META):
		halo = caster.get_meta(HALO_META)
		caster.remove_meta(HALO_META)
	var enemy := lodged_enemy(caster)
	if enemy == null:
		return
	var count := blade_count(caster)
	var hit := blade_damage(caster)
	var land := func(target: BattleUnit) -> void:
		if is_instance_valid(caster):
			DorriganFx.strike(caster, target, hit, Stats.DamageType.INSIGHT, self)
	if is_instance_valid(halo) and not halo.is_queued_for_deletion():
		halo.launch(enemy, count, GAP, land)   # the ring's blades fly off one by one
		return
	var from := DorriganFx.orb_point(caster)
	for i in count:
		DorriganFx.fire_blade(caster, from, enemy, land, i * GAP)


## How many blades she looses now (A1 adds some, and more per lodged enemy that has died).
func blade_count(caster: BattleUnit) -> int:
	var count := blades + extra_blades
	var tracker := DorriganTracker.find(caster)
	if tracker != null:
		count += blades_per_lodged_death * tracker.lodged_deaths
	return count


## One blade's damage for `caster` now (A2's attack blades deal the same).
func blade_damage(caster: BattleUnit) -> float:
	return Stats.scaled(damage, scaling, caster.get_stat(Stats.Stat.INSIGHT))


## The living enemy `caster`'s pureblade is lodged in (it has LodgedStatus), or null.
static func lodged_enemy(caster: BattleUnit) -> BattleUnit:
	var tracker := DorriganTracker.find(caster)
	if tracker == null or not is_instance_valid(tracker.lodged) or not tracker.lodged.alive:
		return null
	if not LodgeGambit._is_lodged(tracker.lodged):
		return null   # thrown but not landed yet
	return tracker.lodged
