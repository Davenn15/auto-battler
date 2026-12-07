class_name ColumnBeamWeapon
extends ColumnWeapon
## A continuous lime beam at an enemy in range. Over one Interval it deals Damage Share of a
## normal attack, in short ticks that each roll Wrack. Things that happen once per attack
## (on-attack and on-hit effects, item hit effects, the damage number, the enemy's Charge
## from being hit) happen once per Interval's worth of beam, so items don't trigger every
## tick. Column's two beams pick different enemies when they can: beam 2 avoids beam 1's
## target, and both fire at the same enemy only when it's the only one in range.
## A Beam (see Beam): ramps up the longer it stays on one target, and reads Column's Beam
## settings each frame (range, rate, Ramp Speed and Max Ramp, charge-up,
## extra ricochets).

## Share of a normal attack's damage each Interval of beam deals.
@export var damage_share: float = 0.6
## Seconds the beam charges up after switching targets before it deals damage.
@export var retarget_delay: float = 0.3
## Which beam this is (0 = first). Later beams avoid earlier beams' targets.
@export var slot: int = 0
## Its hum's note (BeamTone.NOTES: 0 Root, 1 Minor 3rd, 2 4th, 3 5th, 4 Minor 7th, 5 Octave).
@export_range(0, 5) var note: int = 0
## Where the beam leaves Column's sprite, in the sprite's own pixels from its centre: one
## of the two green portals on his sides.
@export var portal: Vector2 = Vector2.ZERO


func make_status() -> Status:
	return BeamStatusColumn.new(self)


class BeamStatusColumn extends Status:
	var weapon: ColumnBeamWeapon
	var target = null   # untyped: may be freed
	var _charging := 0.0
	var _firing_time := 0.0   # seconds on the current target, for the ramp
	var _ramp := 0.0          # what the ramp adds right now (Beam.ramp_bonus)
	var _maxed := false       # reached Max Ramp on this target already (Beam.reached_max_ramp)
	var _tick_left := 0.0
	var _progress := 0.0
	var _dealt := 0.0
	var _best_wrack := 0
	var _hum := Sfx.Loop.new(Sfx.BEAM_LOOP, BeamStatus.BEAM_HUM_GROUP, BeamStatus.BEAM_HUM_MAX)
	var _visual: BeamStatus.BeamLine = null
	var _ricochet_lines := Beam.RicochetLines.new()
	var _beam: Beam.Settings
	var _tuned := false   # its hum's note has been settled

	func _init(p_weapon: ColumnBeamWeapon) -> void:
		weapon = p_weapon

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## Its set note is taken at the start of combat (see BeamStatus.on_applied).
	func on_applied(_unit: BattleUnit) -> void:
		_tuned = true
		_hum.pitch_scale = BeamTone.pitch(BeamTone.claim(self, weapon.note))
		_hum.share_volume = true

	func on_removed(_unit: BattleUnit) -> void:
		_hum.stop()
		if is_instance_valid(_visual):
			_visual.queue_free()
		_ricochet_lines.clear()

	func tick(unit: BattleUnit, delta: float) -> void:
		_beam = Beam.settings(unit, Beam.Kind.WEAPON)
		if not ColumnWeapon.can_act(unit):
			_show(unit, null, false)
			_ricochet_lines.clear()
			return
		var enemy := _pick_target(unit)
		if enemy == null:
			_flush(unit)
			target = null
			_show(unit, null, false)
			_ricochet_lines.clear()
			return
		if enemy != target:
			_flush(unit)
			target = enemy
			_charging = Beam.retarget_time(weapon.interval * ColumnWeapon.speed_scale(unit))
			_firing_time = 0.0
			_maxed = false
			_ramp = 0.0
			_tick_left = 0.0
		if _charging > 0.0:
			_charging -= delta * _beam.charge_up_speed
			_show(unit, enemy, false)
			_ricochet_lines.clear()
			return
		_firing_time += delta
		_ramp = Beam.ramp_bonus(_beam, _firing_time)
		_show(unit, enemy, true)
		if is_instance_valid(_visual):
			_visual.ramp = _ramp
		_tick_left -= delta
		var cooldown := weapon.interval * ColumnWeapon.speed_scale(unit)
		var ricochets: Array = []
		if _beam.extra_ricochets > 0:
			ricochets = Beam.ricochet_targets(unit, enemy, _beam.extra_ricochets, _beam.ricochet_range, [enemy])
		_ricochet_lines.show(enemy, ricochets, ColumnWeapon.COLOR)
		if not _maxed and Beam.at_max_ramp(_beam, _ramp):
			_maxed = true
			Beam.reached_max_ramp(unit, [enemy] + ricochets)
		while _tick_left <= 0.0 and is_instance_valid(enemy) and enemy.alive:
			_tick_left += Beam.tick_interval(cooldown)
			var share := Beam.tick_share(_beam)
			_fire_tick(unit, enemy, share)
			Beam.notify_tick(unit, enemy)
			if not ricochets.is_empty():
				_dealt += Beam.hit_ricochets(unit, ricochets,
						Beam.tick_damage(unit, share) * (1.0 + _ramp) * weapon.damage_share * _beam.ricochet_share)
			if is_instance_valid(_visual):
				_visual.pulse()
			_ricochet_lines.pulse()

	## Keeps its target while it's still valid; otherwise the nearest enemy in range that an
	## earlier beam isn't firing at (or any, if that's the only one).
	func _pick_target(unit: BattleUnit) -> BattleUnit:
		var in_range := ColumnWeapon.enemies_in_range(unit, unit.attack_range + (_beam.range_bonus if _beam != null else 0))
		if in_range.is_empty():
			return null
		var taken := _taken_by_earlier_beams(unit)
		if is_instance_valid(target) and in_range.has(target) and (not taken.has(target) or in_range.size() == 1):
			return target
		for enemy in in_range:
			if not taken.has(enemy):
				return enemy
		return in_range[0]

	func _taken_by_earlier_beams(unit: BattleUnit) -> Array:
		var taken := []
		for status in unit.statuses:
			if status is BeamStatusColumn and status != self and status.weapon.slot < weapon.slot \
					and is_instance_valid(status.target):
				taken.append(status.target)
		return taken

	func _fire_tick(unit: BattleUnit, enemy: BattleUnit, share: float) -> void:
		var chance := unit.get_stat(Stats.Stat.WRACK_CHANCE)
		for status in unit.statuses:
			chance = status.modify_wrack_chance(unit, enemy, chance)
		var wrack_level := Stats.roll_wrack(chance)
		var base := Stats.attack_damage(unit.get_stat(Stats.Stat.MIGHT))
		for status in unit.statuses.duplicate():
			base = status.modify_outgoing_damage(unit, base)
		var hit := base * (1.0 + _ramp) * weapon.damage_share * share * Stats.wrack_multiplier(wrack_level, unit.get_wrack_damage_against(enemy))
		var dealt := enemy.take_damage(hit, wrack_level, unit.get_attack_damage_type(), unit.ignores_wards(), unit, false)
		unit.get_tree().call_group("damage_tracker", "record_damage", unit.get_credit_id(), dealt, true, self)
		enemy.add_running_damage("beam_%d" % get_instance_id(), dealt, Stats.damage_color(unit.get_attack_damage_type(), wrack_level), wrack_level)
		_dealt += dealt
		_best_wrack = maxi(_best_wrack, wrack_level)
		_progress += share
		if _progress >= 1.0 or not enemy.alive:
			_flush(unit)

	func is_attack_beam() -> bool:
		return true

	## One attack's worth of beam has landed: the once-per-attack effects.
	func _flush(unit: BattleUnit) -> void:
		if _progress <= 0.0:
			return
		var enemy = target
		var dealt := _dealt
		var wrack := _best_wrack
		_progress = 0.0
		_dealt = 0.0
		_best_wrack = 0
		var effects: Array[HitEffect] = []
		Beam.flushing = true   # on_attack here is the Beam's attack's worth, not a tick
		for status in unit.statuses.duplicate():
			var effect: HitEffect = status.get_hit_effect(unit)
			if effect != null:
				effects.append(effect)
			status.on_attack(unit)
		Beam.flushing = false
		effects = unit.repeat_hit_effects(effects)
		if not is_instance_valid(enemy):
			return
		if dealt > 0.0:
			enemy.gain_charge_from_hit(dealt)
		enemy.notify_attacked(unit, dealt)
		unit.notify_attack_hit(enemy, dealt)
		BattleUnit.run_hit_effects(effects, enemy, dealt, wrack)

	func _show(unit: BattleUnit, enemy, firing: bool) -> void:
		if not _tuned:
			_tuned = true
			_hum.pitch_scale = BeamTone.pitch(BeamTone.claim(self, weapon.note))
			_hum.share_volume = true
		_hum.set_playing(unit, enemy != null and firing and not unit.previewing)
		ColumnBeamWeapon.show_beam(self, unit, enemy, firing, ColumnWeapon.COLOR)
		if is_instance_valid(_visual):
			_visual.sprite_point = _portal(unit)

	## This beam's own portal, unless the other beam has a different target on the other
	## side: then each fires from the portal on its target's side, so they never cross.
	func _portal(unit: BattleUnit) -> Vector2:
		if not is_instance_valid(target) or not is_instance_valid(unit.sprite):
			return weapon.portal
		for status in unit.statuses:
			if status is BeamStatusColumn and status != self and is_instance_valid(status.target) \
					and status.target != target:
				var mine := unit.sprite.to_local(target.global_position).x
				var theirs := unit.sprite.to_local(status.target.global_position).x
				var side := -1.0 if mine < theirs else 1.0
				return Vector2(absf(weapon.portal.x) * side, weapon.portal.y)
		return weapon.portal


## Draws a beam for `holder` (any object with a `_visual` BeamLine field) from Column to
## `to_unit`, or hides it when that's null.
static func show_beam(holder, unit: BattleUnit, to_unit, firing: bool, color: Color) -> void:
	if not KeepsakeVfx.enabled():
		return
	if to_unit == null:
		if is_instance_valid(holder._visual):
			holder._visual.visible = false
		return
	if not is_instance_valid(holder._visual):
		holder._visual = BeamStatus.BeamLine.new()
		holder._visual.owner_unit = unit
		holder._visual.z_index = 9
		unit.get_tree().current_scene.add_child(holder._visual)
	holder._visual.visible = true
	holder._visual.target = to_unit
	holder._visual.firing = firing
	holder._visual.color = color
