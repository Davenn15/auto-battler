class_name PurebladeGambit
extends Gambit
## Dorrigan B (Soulsworn)'s Second Gambit: sends her pureblade above the head of the enemy
## her soul-orbed ally is targeting (her own target while no ally has the orb) and channels
## for Channel Time (she can't attack meanwhile). Then it sinks into that enemy for Pure
## damage that grows with its missing health. If that enemy dies mid-channel, the blade
## moves over the orbed ally's target at the time and the channel carries on. B1: if the
## sink kills, she (both bars) and the orbed ally each gain Kill Charge.

@export var damage: float = 150.0
@export var scaling: float = 0.5          # times her Insight
@export var missing_health: float = 0.3   # share of the enemy's missing health added
@export var channel_time: float = 2.0
## B1: Charge she and the orbed ally gain when the sink kills.
@export var kill_charge: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return victim(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var enemy := victim(caster)
	if enemy != null:
		caster.add_status(ChannelStatus.new(self, enemy))


## Her soul-orbed ally, or null if no living ally has the orb.
static func orbed_ally(caster: BattleUnit) -> BattleUnit:
	var tracker := DorriganTracker.find(caster)
	if tracker != null and is_instance_valid(tracker.orbed) and tracker.orbed.alive:
		return tracker.orbed
	return null


## The enemy the blade goes over now: the orbed ally's target, or her own while no ally has
## the orb.
static func victim(caster: BattleUnit) -> BattleUnit:
	var ally := orbed_ally(caster)
	var enemy = ally.target if ally != null else caster.target
	if is_instance_valid(enemy) and caster._is_valid_target(enemy):
		return enemy
	return null


func sink(caster: BattleUnit, enemy: BattleUnit, blade: Node2D) -> void:
	if enemy == null or not enemy.alive:
		if is_instance_valid(blade):
			blade.queue_free()   # nobody left under it: it fades
		return
	if is_instance_valid(blade) and blade is DorriganFx.HoverBlade:
		var body := DorriganFx.body_of(enemy)
		blade.sink(enemy.global_position, body.y - body.z)
	var hit := Stats.scaled(damage, scaling, caster.get_stat(Stats.Stat.INSIGHT)) \
			+ missing_health * maxf(enemy.max_health - enemy.health, 0.0)
	DorriganFx.strike(caster, enemy, hit, Stats.DamageType.PURE, self)
	if not enemy.alive and kill_charge > 0.0:
		caster.grant_charge(kill_charge)
		var ally := orbed_ally(caster)
		if ally != null and ally != caster:
			ally.grant_charge(kill_charge)


## Dorrigan channelling: held in place (no attacks) while the blade hangs over its enemy.
class ChannelStatus extends Status:
	var gambit: PurebladeGambit
	var enemy   # untyped: may be freed
	var left := 0.0
	var _blade: Node2D

	func _init(p_gambit: PurebladeGambit, p_enemy: BattleUnit) -> void:
		gambit = p_gambit
		enemy = p_enemy
		left = p_gambit.channel_time
		source_name = p_gambit.gambit_name

	func on_applied(unit: BattleUnit) -> void:
		unit.lock_for(0.1)
		if KeepsakeVfx.enabled():
			var blade := DorriganFx.HoverBlade.new()
			blade.unit = enemy
			blade.z_index = 12
			unit.get_tree().current_scene.add_child(blade)
			_blade = blade

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive:
			return
		if not is_instance_valid(enemy) or not enemy.alive:
			# Its enemy died: over to whoever the orbed ally is targeting now.
			var next := PurebladeGambit.victim(unit)
			if next != null:
				enemy = next
				if is_instance_valid(_blade):
					_blade.unit = next
		left -= delta
		if left > 0.0:
			unit.lock_for(0.1)   # channelling: no attacks, no moving
			return
		var blade := _blade
		_blade = null   # it sinks rather than vanishing with this status
		unit.remove_status(self)
		gambit.sink(unit, enemy if is_instance_valid(enemy) else null, blade)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_blade):
			_blade.queue_free()   # cut off (her death, combat's end): no sink
