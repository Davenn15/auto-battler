class_name BeamPassive
extends Passive
## Scour's attack is a continuous beam rather than shots (see BeamStatus).

## Seconds the beam charges up after switching targets before it deals damage.
@export var retarget_delay: float = 0.6
## Its Beam hum's note (BeamTone.NOTES: 0 Root, 1 Minor 3rd, 2 4th, 3 5th, 4 Minor 7th, 5 Octave).
@export_range(0, 5) var note: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	var beam := BeamStatus.new(retarget_delay)
	beam.note = note
	unit.add_status(beam)
