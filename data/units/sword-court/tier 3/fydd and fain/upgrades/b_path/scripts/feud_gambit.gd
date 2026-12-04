class_name FeudGambit
extends Gambit
## Fydd and Fain B (Feuding)'s Gambit, The Feud: they argue and part ways for the rest of
## combat. Their current health is split evenly between the two; both keep the same max
## health, keepsakes, Buff Tally gains and other stats. This unit stays on as Fydd; Fain
## steps out beside him as a new unit (a summon: it doesn't count toward surviving Aura,
## and its damage is credited to Fydd).
##   Fydd: +Fydd Wards to each Ward, attack range set to 1, and his Gambit becomes Pent Up.
##   Fain: +Fain Celerity, attack range set to 1, Hit Effect: Bleed, and no Gambit.
## B1: Pent Up stuns around Fydd (Pent Up Radius). B2: Fain gains Celerity per Takedown.

const UNIT_SCENE := preload("uid://b3w2tay7iu387")   # scenes/battle_unit.tscn
const FYDD_SPRITE := preload("res://assets/fydd.png")
const FAIN_SPRITE := preload("res://assets/fain.png")
const TUMBLE_TIME := 0.3   # Fain tumbling out of the cloud

@export var pent_up: Gambit
@export var pent_up_charge: float = 80.0
## B1: Pent Up stuns every enemy within this many cells of Fydd (0 = just his target).
@export var pent_up_radius: float = 0.0
@export var fydd_wards: float = 30.0
@export var fain_celerity: float = 40.0
@export var fain_bleed: float = 40.0
## B2: Celerity Fain gains for the rest of combat per Takedown.
@export var fain_takedown_celerity: float = 0.0


## The argument: a scuffle cloud over them while they cast.
func on_cast(caster: BattleUnit) -> void:
	if KeepsakeVfx.enabled() and cast_time > 0.0:
		var cloud := ScuffleCloud.new()
		cloud.unit = caster
		cloud.lifetime = cast_time
		cloud.z_index = 12
		caster.add_child(cloud)
		cloud.position = Vector2(0, -16)


## Only casts if Fain has somewhere to stand.
func can_use(caster: BattleUnit) -> bool:
	return not Replicator.free_cells_near(caster.grid, caster.cell, 1).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var cells := Replicator.free_cells_near(caster.grid, caster.cell, 1)
	if cells.is_empty():
		return
	var half := caster.health / 2.0
	var fain := _spawn_fain(caster, cells[0], half)
	if fain == null:
		return
	caster.resize_health(caster.max_health, half)
	_become_fydd(caster)


## Fain: a full copy of them (upgrades, keepsakes, Tally gains), made a summon of Fydd.
func _spawn_fain(caster: BattleUnit, cell: Vector2i, health: float) -> BattleUnit:
	var fain := UNIT_SCENE.instantiate() as BattleUnit
	fain.data = caster.data
	fain.team = caster.team
	fain.upgrade_path.assign(caster.upgrade_path)
	fain.buffs = caster.buffs
	fain.glory = caster.glory
	fain.auto_place = false
	caster.get_parent().add_child(fain)   # _ready builds it from its data
	for item in caster.keepsakes:
		fain.equip(item)
	fain.place_at(cell)
	fain.is_summon = true
	fain._summoner_id = caster.get_credit_id()
	caster.get_tree().call_group("battle_manager", "add_summon", fain)
	if not is_instance_valid(fain) or fain.is_queued_for_deletion():
		return null
	# After add_summon: start_combat resets health and Charge.
	fain.resize_health(caster.max_health, health)
	BuffTallyPassive.TallyStatus.of(fain).copy_from(fain, BuffTallyPassive.TallyStatus.of(caster))
	fain.gambit = null
	fain.charge = 0.0
	fain._update_charge_bar()
	fain.attack_range = 1
	fain.sprite.texture = FAIN_SPRITE
	fain.add_status(FainStatus.new(self, caster))
	_tumble_out(fain, caster)
	return fain


## Fain tumbles out of the cloud to his own cell (picture only: he's already there).
func _tumble_out(fain: BattleUnit, from: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or fain.melee_motion == null:
		return
	var motion := fain.melee_motion
	motion.position = from.global_position - fain.global_position
	var tween := motion.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(motion, "position", Vector2.ZERO, TUMBLE_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fain.lock_for(TUMBLE_TIME)


## A cartoon dust cloud of a brawl over Fydd and Fain while they argue, with little stars
## flying out of it. Goes when the cast ends (or is cut short).
class ScuffleCloud extends Node2D:
	const DUST := Color(0.79, 0.73, 0.63)
	var unit: BattleUnit
	var lifetime := 1.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime or not is_instance_valid(unit) or not unit.alive \
				or (_age > 0.1 and not unit._casting):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var grow := clampf(_age / 0.15, 0.0, 1.0)
		for i in 7:   # puffs churning round
			var a := i * 0.9 + _age * 9.0
			draw_circle(Vector2(cos(a) * 14.0, sin(a) * 9.0) * grow, 11.0 * grow, Color(DUST, 0.65))
		for i in 3:   # stars flying out of the scrap
			var a := _age * 7.0 + i * 2.1
			var at := Vector2(cos(a) * 22.0, -14.0 + sin(a) * 6.0) * grow
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE)


func _become_fydd(caster: BattleUnit) -> void:
	var stun := pent_up.duplicate() as PentUpGambit
	stun.radius_cells = int(pent_up_radius)
	caster.gambit = stun
	caster.max_charge = pent_up_charge
	caster.charge = 0.0
	caster.attack_range = 1
	caster.sprite.texture = FYDD_SPRITE
	caster.add_status(FyddStatus.new(self))
	caster._update_charge_bar()


## Fydd after the split: stronger Wards.
class FyddStatus extends Status:
	var wards := 0.0

	func _init(p_gambit: FeudGambit) -> void:
		wards = p_gambit.fydd_wards
		source_name = p_gambit.gambit_name

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			return value + wards
		return value


## Fain after the split: Celerity, Hit Effect: Bleed, and (B2) Celerity per Takedown.
class FainStatus extends Status:
	var celerity := 0.0
	var bleed := 0.0
	var takedown_celerity := 0.0
	var fydd_id := 0

	func _init(p_gambit: FeudGambit, fydd: BattleUnit) -> void:
		celerity = p_gambit.fain_celerity
		bleed = p_gambit.fain_bleed
		takedown_celerity = p_gambit.fain_takedown_celerity
		fydd_id = fydd.get_instance_id()
		source_name = p_gambit.gambit_name

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + celerity if stat == Stats.Stat.CELERITY else value

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return FainBleedHitEffect.new(unit, bleed)

	func on_takedown(unit: BattleUnit, _victim: BattleUnit) -> void:
		if takedown_celerity > 0.0:
			unit.add_status(PermanentStatStatus.new(Stats.Stat.CELERITY, takedown_celerity))


class FainBleedHitEffect extends HitEffect:
	var holder: BattleUnit
	var amount := 0.0

	func _init(p_holder: BattleUnit, p_amount: float) -> void:
		holder = p_holder
		amount = p_amount

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		Bleed.apply(target, amount, holder)
