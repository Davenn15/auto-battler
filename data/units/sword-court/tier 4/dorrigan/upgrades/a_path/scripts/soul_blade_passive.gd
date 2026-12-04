class_name SoulBladePassive
extends Passive
## Dorrigan A2: Hit Effect: fire a soul blade at the enemy her pureblade is lodged in (her
## attack target if none), dealing a Torrent blade's
## damage (Insight).


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(SoulBladeAttackStatus.new())


class SoulBladeAttackStatus extends Status:
	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return SoulBladeHitEffect.new(unit)


class SoulBladeHitEffect extends HitEffect:
	var caster: BattleUnit

	func _init(p_caster: BattleUnit) -> void:
		caster = p_caster

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(caster) or not caster.alive or not is_instance_valid(target) or not target.alive:
			return
		var torrent: TorrentGambit = null
		for gambit in caster.first_and_second_gambits():
			if gambit is TorrentGambit:
				torrent = gambit
		if torrent == null:
			return
		var hit := torrent.blade_damage(caster)
		var land := func(enemy: BattleUnit) -> void:
			if is_instance_valid(caster):
				DorriganFx.strike(caster, enemy, hit, Stats.DamageType.INSIGHT, "Soul Blades", false)
		# At the enemy her pureblade is lodged in, else the one she hit.
		var lodged := TorrentGambit.lodged_enemy(caster)
		DorriganFx.fire_blade(caster, DorriganFx.orb_point(caster), lodged if lodged != null else target, land)
