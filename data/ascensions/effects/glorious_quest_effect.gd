class_name GloriousQuestEffect
extends Passive
## One Glorious Quest (Sword Court's Glorious Quest Ascension): the unit on the quest gains
## Glory once per combat when it gets there.
##   ATTACKS: makes Count attacks.
##   CASTS: plays its Gambit for the Count-th time (counted when the Gambit has run).
##   KILLS: gets its Count-th Kill.
##   DAMAGE_SURVIVED: has taken Health Multiple times its max health in damage, and is
##     still alive. Every hit counts in full before any mitigation: what Wards and Shields
##     stopped, and overkill too (a dodged hit, or one that kills it, gives nothing).

enum Quest { ATTACKS, CASTS, KILLS, DAMAGE_SURVIVED }
@export var quest: Quest = Quest.ATTACKS
@export var count: int = 3
## DAMAGE_SURVIVED: how many times its max health it must take (its max health when
## each hit lands).
@export var health_multiple: float = 1.5


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(QuestStatus.new(self))


class QuestStatus extends Status:
	var effect: GloriousQuestEffect
	var _progress := 0
	var _damage := 0.0
	var _done := false
	var _killed := {}   # enemies already counted, so one kill never counts twice

	func _init(p_effect: GloriousQuestEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_attack(unit: BattleUnit) -> void:
		if effect.quest == Quest.ATTACKS:
			_count(unit)

	func on_gambit_finished(unit: BattleUnit) -> void:
		if effect.quest == Quest.CASTS:
			_count(unit)

	func on_kill(unit: BattleUnit, target: BattleUnit) -> void:   # a Kill: the final blow was its own
		if effect.quest != Quest.KILLS or not is_instance_valid(target) or target.alive or target.team == unit.team:
			return
		if _killed.has(target.get_instance_id()):
			return
		_killed[target.get_instance_id()] = true
		_count(unit)

	func on_damage_survived(unit: BattleUnit, incoming: float) -> void:
		if effect.quest != Quest.DAMAGE_SURVIVED or _done:
			return
		_damage += incoming
		if _damage >= unit.max_health * effect.health_multiple:
			_complete(unit)

	func _count(unit: BattleUnit) -> void:
		if _done:
			return
		_progress += 1
		if _progress >= effect.count:
			_complete(unit)

	func _complete(unit: BattleUnit) -> void:
		_done = true
		unit.gain_glory()
