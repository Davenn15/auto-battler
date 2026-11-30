class_name RelayEchoGambit
extends Gambit
## Relay B: casts the last Gambit an ally played, as if it were Relay's own (Relay's stats).
## Allies' plays are heard by EchoListenerPassive (on Relay with B). Until an ally has played
## one, Relay keeps its full Charge and waits.
##   B1 (Highest Since Last): instead casts the highest Charge cost Gambit an ally played
##       since Relay's last cast (it waits if none has been played since).
##   B2 (Double Every): every Double Every-th cast of Relay's plays twice (0 = never).

@export var highest_since_last: bool = false
@export var double_every: int = 0


func can_use(caster: BattleUnit) -> bool:
	var choice = _choice(caster)
	return choice != null and choice["gambit"].can_use(caster)


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var listener := EchoListenerPassive.of(caster)
	var choice = _choice(caster)
	if listener == null or choice == null:
		return
	var copied: Gambit = choice["gambit"]
	listener.casts += 1
	listener.heard_since.clear()
	var times := 2 if double_every > 0 and listener.casts % double_every == 0 else 1
	if KeepsakeVfx.enabled():
		var rings := EchoRings.new()
		rings.start = choice["from"]
		rings.relay = caster
		rings.z_index = 12
		caster.get_parent().add_child(rings)
		rings.global_position = Vector2.ZERO
	caster.show_float_text(("Echo x2: " if times == 2 else "Echo: ") + copied.gambit_name, RelayCopyPassive.LIGHT)
	for i in times:
		if not caster.alive or not copied.can_use(caster):
			break
		copied.on_cast(caster)
		copied.execute(caster)


## {gambit, from (where its caster stood)} for the Gambit it would cast now, or null.
func _choice(caster: BattleUnit):
	var listener := EchoListenerPassive.of(caster)
	if listener == null:
		return null
	if not highest_since_last:
		return listener.last
	var best = null
	for heard in listener.heard_since:
		if best == null or heard["cost"] > best["cost"]:
			best = heard
	return best


## Pink rings travelling from the ally whose Gambit it copies to Relay.
class EchoRings extends Node2D:
	const TIME := 0.5
	var start := Vector2.ZERO
	var relay   # untyped: may be freed
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME + 0.2:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(relay):
			return
		var end: Vector2 = relay.global_position
		for i in 3:
			var t := clampf(_age / TIME * 1.2 - i * 0.15, 0.0, 1.0)
			if t <= 0.0:
				continue
			draw_arc(start.lerp(end, t), 4.0 + i * 3.0, 0.0, TAU, 20, Color(BattleUnit.CASTING_COLOR, 1.0 - t), 1.5, true)
