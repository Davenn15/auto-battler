class_name ThornsGambit
extends Gambit
## Matrimite B: fires Thorns thorns, each at one of the two Lovebugs' targets at random (see
## Lovebugs), dealing Damage + Celerity Scaling x Celerity as Celerity damage.
## B1 (Reave above 0): each thorn Reaves its target by Reave for Reave Duration; thorns add up.
## B2 (Attack Thorns above 0): the Lovebugs' attacks gain Hit Effect: a thorn at their
## target and the other Lovebug's target (see Lovebugs.LovebugStatus).

@export var thorns: int = 8
@export var damage: float = 25.0
@export var celerity_scaling: float = 0.2
@export_range(0.0, 1.0, 0.01) var reave: float = 0.0
@export var reave_duration: float = 0.0
@export var attack_thorns: float = 0.0

const THORN_COLOR := Color(0.55, 0.85, 0.45)
static var _reave_count := 0   # each thorn's Reave gets its own key, so they add up


func can_use(caster: BattleUnit) -> bool:
	return not _marks(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var marks := _marks(caster)
	if marks.is_empty():
		return
	for i in thorns:
		fire_thorn(caster, caster, CombatRng.pick(marks))


## One thorn from `from` at `target`, as Matrimite's (`matrimite`) Gambit damage.
func fire_thorn(matrimite: BattleUnit, from: BattleUnit, target: BattleUnit) -> void:
	if not is_instance_valid(target) or not target.alive or not from.is_inside_tree():
		return
	var shooter: BattleUnit = matrimite if is_instance_valid(matrimite) else from
	var amount := Stats.scaled(damage, celerity_scaling, shooter.get_stat(Stats.Stat.CELERITY))
	var shot := ThornShot.new()
	shot.reave = reave
	shot.reave_duration = reave_duration
	shot.setup(shooter, target, amount, THORN_COLOR, 0, Stats.DamageType.CELERITY)
	shot.grants_charge = false
	shot.is_attack = false
	shot.gambit_damage = true
	shot.source = self
	from.get_tree().current_scene.add_child(shot)
	shot.global_position = from.global_position + Vector2(CombatRng.randf() * 16.0 - 8.0, CombatRng.randf() * 16.0 - 8.0)


## The living Lovebugs' valid targets (a target both share counts twice: as likely as two).
func _marks(caster: BattleUnit) -> Array:
	var found: Array = []
	var bond := Lovebugs.bond_of(caster)
	if bond == null:
		return found
	for bug in bond.pair:
		if is_instance_valid(bug) and bug.alive and bug._is_valid_target(bug.target):
			found.append(bug.target)
	return found


## A thorn: not an attack, so it carries no Hit Effects; B1's Reave lands here instead.
class ThornShot extends Projectile:
	var reave := 0.0
	var reave_duration := 0.0

	func _hit() -> void:
		var mark = target
		super._hit()
		if reave > 0.0 and is_instance_valid(mark) and mark == target and mark.alive:
			ThornsGambit._reave_count += 1
			ReaveStatus.apply(mark, "matrimite_thorn_%d" % ThornsGambit._reave_count, reave, reave_duration)
