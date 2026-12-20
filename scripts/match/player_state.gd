class_name PlayerState
extends RefCounted

## Taxman A1 gave back Reserve after a spend (the shop header pops it).
signal refunded(amount: int)
## Everything one player has during a match: health, money, army, items and shop.

var player_name := "Player"
var is_ai := false
var faction := MatchRules.DEFAULT_FACTION

var hp: int = MatchRules.START_HP
var aura: int = MatchRules.start_aura()
var aura_received: int = MatchRules.start_aura()   # counts toward MatchRules.max_aura_received()
var reserve: int = MatchRules.START_RESERVE:
	set(value):
		reserve = value
		sync_bank()
## Aura sunk into the army-wide boost once all Aura has been granted (MatchRules.sink_aura).
var sunk_aura := 0
## Combats won in a row (a loss resets it); raises the round part of your loss damage.
var win_streak := 0
## Last Chance saves already spent (see MatchRules.health_loss).
var death_saves_used := 0
## True only for the person playing on this computer: spending makes a sound (see spent).
var plays_sounds := false

var units: Array[ArmyUnit] = []
var inventory: Array[Keepsake] = []   # Shards and keepsakes not on a unit

var unit_offers: Array[UnitData] = []   # the shop; a bought slot is removed
var shard_offers: Array[Keepsake] = []
var keepsake_offer: Keepsake   # the discounted full Keepsake; null before it unlocks or once bought
var keepsake_bought := false   # bought the discounted Keepsake this round (once a round)
var reroll_cost: int = MatchRules.REROLL_START
## Ascensions taken at Encounters, for the whole match.
var ascensions: Array[Ascension] = []
## The Ascensions on offer at the current Encounter (empty outside one).
var ascension_offers: Array[Ascension] = []
## Reserve the next reroll of the Encounter's offer costs (back to the start each Encounter).
var ascension_reroll_cost: int = MatchRules.ASCENSION_REROLL_START
## This Encounter's rerolls: the card slots already rerolled (each rerolls once), and the
## Ascensions rerolled away (not offered again until the next Encounter).
var ascension_rerolled_slots: Array[int] = []
var ascension_rerolled_away: Array[Ascension] = []
## Keeps this shop for the next planning phase instead of a fresh one (then unlocks).
var shop_locked := false
## Units the next fresh shop is sure to offer: ones an Ascension they took buffs but they
## don't own yet (see MatchRules.take_ascension). Used up by that shop.
var promised_units: Array[UnitData] = []
## The round of this match's Challenge (it replaces that Neutral Encounter; 0 = none). The
## same for both players. See Challenge.
var challenge_round := 0
## The challenge picked for it (a Challenge.Kind), -1 before the pick.
var challenge_kind := -1
## Raises the Aura income cap (Challenge rewards' Max Aura), on top of Ascensions'.
var max_aura_bonus := 0

## The army as it was when this player last fought: what the other player gets to see
## (and what the computer opponent plans against). Empty before the first combat.
var last_fielded: Array[ArmyUnit] = []
var last_fielded_round := 0
## The Ascensions that army had (what the other player has seen of them).
var last_fielded_ascensions: Array[Ascension] = []


func is_alive() -> bool:
	return hp > 0


func find_unit(data: UnitData) -> ArmyUnit:
	for unit in units:
		if unit.data == data:
			return unit
	return null


func board_units() -> Array[ArmyUnit]:
	return units.filter(func(u): return u.placed)


func bench_units() -> Array[ArmyUnit]:
	return units.filter(func(u): return not u.placed)


func unit_at(cell: Vector2i) -> ArmyUnit:
	for unit in units:
		if unit.placed and unit.cell == cell:
			return unit
	return null


## Aura spent on the whole army.
func army_aura() -> int:
	var total := 0
	for unit in units:
		total += unit.aura_value()
	return total


## A full copy, for the computer opponent to try out plans on without touching the real one.
func copy() -> PlayerState:
	var other := PlayerState.new()
	other.player_name = player_name
	other.is_ai = is_ai
	other.faction = faction
	other.hp = hp
	other.aura = aura
	other.aura_received = aura_received
	other.sunk_aura = sunk_aura
	other.win_streak = win_streak
	other.death_saves_used = death_saves_used
	other.reserve = reserve
	other.units = ArmyUnit.copy_army(units)
	other.inventory = inventory.duplicate()
	other.unit_offers = unit_offers.duplicate()
	other.shard_offers = shard_offers.duplicate()
	other.keepsake_offer = keepsake_offer
	other.keepsake_bought = keepsake_bought
	other.reroll_cost = reroll_cost
	other.shop_locked = shop_locked
	other.promised_units = promised_units.duplicate()
	other.challenge_round = challenge_round
	other.challenge_kind = challenge_kind
	other.max_aura_bonus = max_aura_bonus
	other.last_fielded = ArmyUnit.copy_army(last_fielded)
	other.last_fielded_round = last_fielded_round
	other.ascensions = ascensions.duplicate()
	other.ascension_offers = ascension_offers.duplicate()
	other.ascension_reroll_cost = ascension_reroll_cost
	other.ascension_rerolled_slots = ascension_rerolled_slots.duplicate()
	other.ascension_rerolled_away = ascension_rerolled_away.duplicate()
	other.last_fielded_ascensions = last_fielded_ascensions.duplicate()
	return other


## Takes on the army, items, money and shop of `other` (a plan the computer chose).
func adopt(other: PlayerState) -> void:
	aura = other.aura
	reserve = other.reserve
	units = other.units
	inventory = other.inventory
	unit_offers = other.unit_offers
	shard_offers = other.shard_offers
	keepsake_offer = other.keepsake_offer
	keepsake_bought = other.keepsake_bought
	ascensions = other.ascensions
	ascension_offers = other.ascension_offers
	reroll_cost = other.reroll_cost
	promised_units = other.promised_units
	challenge_kind = other.challenge_kind


## Called after this player pays for something (MatchRules): the spend sounds, only for
## the person playing here, never the computer or the other player online.
func spent(aura_spent: int, reserve_spent: int) -> void:
	if reserve_spent > 0:
		var back := ReserveRefundPassive.refund(units, reserve_spent)   # Taxman A1
		if back > 0:
			reserve += back
			refunded.emit(back)
	if not plays_sounds:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if aura_spent > 0:
		Sfx.play(tree, Sfx.SPEND_AURA)
	if reserve_spent > 0:
		Sfx.play(tree, Sfx.SPEND_RESERVE)


## Copies the bank onto every unit, so a fight knows it (Taxman). Kept in step by `reserve`.
func sync_bank() -> void:
	for unit in units:
		unit.bank = reserve
