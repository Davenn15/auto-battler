class_name VirtuosoEffect
extends Passive
## An Ascension effect (Prancelot, Virtuoso): whenever he plays a note (of any kind; his
## Gambit's Lulling Notes each count), he also sends a healing note like his passive's to
## the most hurt ally, at the same strength. The extra healing note doesn't count as a
## note played, so it never makes another.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(VirtuosoStatus.new())


class VirtuosoStatus extends Status:
	var _echo: SoothingNoteStatus   # sends the extra notes; itself never answered

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_note_played(unit: BattleUnit, note: NoteStatus) -> void:
		if note == _echo:
			return
		if _echo == null:
			var base: SoothingNoteStatus = null
			for status in unit.statuses:
				if status is SoothingNoteStatus:
					base = status
			if base == null:
				return
			_echo = SoothingNoteStatus.new(1, base.range_cells, base.heal_per_second, base.duration)
		var target := _echo._pick_target(unit)
		if target != null:
			_echo._send(unit, target, NoteStatus.potency(unit))
