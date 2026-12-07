class_name BeamTone
extends RefCounted
## Every Beam's hum plays on its own note, so several Beams firing together make a chord
## instead of one louder drone. The notes are a minor pentatonic scale, so any mix of them
## sounds consonant. A unit with a Beam of its own (Scour, Beam, Mother-Chip, Column's
## weapons, Relay's Nodes) has a set note, its passive's Note. A Beam given to a unit later
## (Laser Optics) takes a random note no Beam on the field is using, if there is one.

## Each note's pitch, as a multiple of the hum's own (index = the Note setting).
const NOTES := [1.0, 6.0 / 5.0, 4.0 / 3.0, 3.0 / 2.0, 9.0 / 5.0, 2.0]
const NOTE_NAMES := ["Root", "Minor 3rd", "4th", "5th", "Minor 7th", "Octave"]
## For a Note setting: no set note (a random free one is picked when the Beam first hums).
const ANY := -1

## The notes Beams on the field are using: [weakref to the Beam, note]. Beams that are
## gone drop out by themselves, so nothing has to be cleared between fights.
static var _taken: Array = []
## Picking random notes doesn't touch the fight's random numbers (CombatRng), so it can't
## change how a fight plays out.
static var _rng := RandomNumberGenerator.new()


## The note `beam` hums on: `fixed` when it has one, else a random note no other Beam is
## using (the least used when all are). Remembers it as taken while `beam` exists.
static func claim(beam: Object, fixed: int) -> int:
	_taken = _taken.filter(func(entry): return entry[0].get_ref() != null and entry[0].get_ref() != beam)
	var note := fixed
	if note < 0 or note >= NOTES.size():
		var uses: Array = []
		uses.resize(NOTES.size())
		uses.fill(0)
		for entry in _taken:
			uses[entry[1]] += 1
		var fewest: int = uses.min()
		var choices: Array = []
		for i in NOTES.size():
			if uses[i] == fewest:
				choices.append(i)
		note = choices[_rng.randi_range(0, choices.size() - 1)]
	_taken.append([weakref(beam), note])
	return note


## The hum's pitch for `note` (see NOTES).
static func pitch(note: int) -> float:
	return NOTES[clampi(note, 0, NOTES.size() - 1)]
