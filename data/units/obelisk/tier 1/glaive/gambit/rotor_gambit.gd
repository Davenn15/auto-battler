class_name RotorGambit
extends Gambit
## Glaive conjures an energy rotor that circles him for the rest of combat, damaging enemies
## it sweeps through (see GlaiveRotor). Casting again speeds his rotors up by Speed Bonus
## for Duration seconds (a cast during a speed-up restarts its timer).
##   A (Cycling): his second cast also adds a second rotor, opposite the first.
##   A1: each rotor hit gives him a small Shield.
##   A2: every cast adds another rotor (spread evenly around him).
## Each hit = Damage + Celerity Scaling x Celerity, worked out as it lands.

## Seconds a speed-up lasts. (Named `duration` so Extended Cycle, which doubles a Gambit's
## duration, doubles it.)
@export var duration: float = 4.0
@export var speed_bonus: float = 0.75
## Laps per second, before speed-ups.
@export var laps_per_second: float = 1.0
## How far out the blade circles, in hexes (1 = sweeps the cells next to him).
@export var radius_cells: float = 0.75
@export var damage: float = 30.0
@export var celerity_scaling: float = 0.2
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 2
## A: the second cast adds a second rotor.
@export var second_rotor: bool = false
## A2: every cast adds another rotor.
@export var rotor_per_cast: bool = false
## A1: Shield per rotor hit (Shield + Shield Insight Scaling x Insight), for Shield Duration.
@export var shield: float = 0.0
@export var shield_insight_scaling: float = 0.0
@export var shield_duration: float = 3.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var status: RotorStatus = null
	for s in caster.statuses:
		if s is RotorStatus:
			status = s
	if status == null:
		status = RotorStatus.new()
		caster.add_status(status)
		_add_rotor(caster, status)
		caster.show_float_text("Rotor", GlaiveRotor.ROTOR_COLOR)
		return
	status.speed_up(speed_bonus, duration)
	if rotor_per_cast or (second_rotor and status.rotors.size() < 2):
		_add_rotor(caster, status)
	caster.show_float_text("Spin up", GlaiveRotor.ROTOR_COLOR)


func _add_rotor(caster: BattleUnit, status: RotorStatus) -> void:
	var rotor := GlaiveRotor.new()
	rotor.caster = caster
	rotor.status = status
	rotor.gambit = self
	var spacing := caster.grid.cell_spacing()
	rotor.radius = radius_cells * spacing
	rotor.blade_half = spacing * 0.45
	rotor.z_index = 8
	caster.get_tree().current_scene.add_child(rotor)
	rotor.global_position = caster.global_position
	status.rotors.append(rotor)
	status.spread()


## One rotor hit's damage, from Glaive's Celerity right now.
func hit_damage(caster: BattleUnit) -> float:
	return Stats.scaled(damage, celerity_scaling, caster.get_stat(Stats.Stat.CELERITY))


## A1's Shield per hit, from his Insight right now (0 without A1).
func hit_shield(caster: BattleUnit) -> float:
	if shield <= 0.0 and shield_insight_scaling <= 0.0:
		return 0.0
	return Stats.scaled(shield, shield_insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
