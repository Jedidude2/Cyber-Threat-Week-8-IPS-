class_name Pockets
extends Node
## What one person is carrying. Aboard, it counts what is in the lockers too, so nobody has to move things between boxes.

const PILE := 20 ## the most of one thing that a slot holds. A full pile starts another slot
const SLOTS := 12 ## how many slots you have
const BACKPACK := 8 ## and how many more with a backpack on
const STRING := 5 ## how many dead fish hang on your string at most

const MOST := (SLOTS + BACKPACK) * PILE ## nobody can have more of one thing than this
const KEPT_AS := "pockets"

signal changed
signal got(kind: StringName, amount: int) ## it is yours now, in your pockets or in a locker
signal spent(kind: StringName, amount: int) ## paid, used or dropped
signal no_room(kind: StringName)

var goods: Dictionary[StringName, int] = {}
var fish: Array[Dictionary] = [] ## dead ones, on a string at your belt: {"kind": StringName, "kilos": float}

var _piles := Piles.new(self, SLOTS)

@onready var player: Player = get_parent()


# ---------------------------------------------------------------- slots

## How many slots you have just now.
func slots() -> int:
	return SLOTS + (BACKPACK if player.outfit.wears(&"backpack") else 0)


## Your goods as they lie in the slots. See piles.gd.
func piles() -> Piles:
	_piles.slots = slots()
	_piles.sort_out()
	return _piles


func is_full() -> bool:
	return piles().is_full()


## Your pockets, and every locker on the ship you are standing on, to try things on. "without" leaves out one locker.
func spare(without: Locker = null) -> Room:
	var room := Room.new()
	room.boxes.append(piles().copy())
	for l in _lockers():
		if l != without:
			room.boxes.append(l.piles.copy())
	return room


# ---------------------------------------------------------------- what you have

## How much of this you can use right now: your pockets, and every locker on the ship you are standing on.
func have(kind: StringName) -> int:
	var n: int = goods.get(kind, 0)
	for l in _lockers():
		n += l.goods.get(kind, 0)
	return n


func can_pay(cost: Dictionary) -> bool:
	for kind: StringName in cost:
		if have(kind) < cost[kind]:
			return false
	return true


## What is still missing for this, as goods.
func short_of(cost: Dictionary) -> Dictionary:
	var out := {}
	for kind: StringName in cost:
		if have(kind) < cost[kind]:
			out[kind] = cost[kind] - have(kind)
	return out


## Takes from your pockets first, then from the lockers.
func pay(cost: Dictionary) -> bool:
	if not can_pay(cost):
		return false
	for kind: StringName in cost:
		var owed: int = cost[kind]
		owed -= piles().take(kind, owed)
		for l in _lockers():
			owed -= l.take(kind, owed)
		spent.emit(kind, cost[kind])
	changed.emit()
	return true


## Puts something in your pockets, and what doesn't fit in a locker aboard. Gives back how many were left over: they are
## still wherever they were, so whoever calls this has to keep them. add_or_drop() never leaves any.
func add(kind: StringName, amount: int, quietly := false) -> int:
	if amount <= 0:
		return 0
	var left := amount - piles().put(kind, amount)
	for l in _lockers():
		left -= l.put(kind, left)
	if amount > left and not quietly:
		got.emit(kind, amount - left)
	if left > 0:
		no_room.emit(kind)
	changed.emit()
	return left


## Puts away as much of this as fits. Gives back the rest.
func add_all(some: Dictionary, quietly := false) -> Dictionary:
	var left := {}
	for kind: StringName in Catalogue.GOODS:
		var over := add(kind, int(some.get(kind, 0)), quietly)
		if over > 0:
			left[kind] = over
	return left


## The same, and what doesn't fit lies at your feet in a sack. For things that have nowhere else to go.
func add_or_drop(some: Dictionary, quietly := false) -> void:
	var left := add_all(some, quietly)
	if not left.is_empty():
		Sack.drop_from(player, left)
		player.say("Your bag is full. The rest is in a sack at your feet", 4.0)


## How much more of each thing fits, in your pockets and the lockers aboard, if you take nothing else. See spare() for a whole haul.
func room() -> Dictionary:
	var out := {}
	for kind in Catalogue.GOODS:
		out[kind] = piles().room_for(kind)
		for l in _lockers():
			out[kind] += l.piles.room_for(kind)
	return out


## Uses up one of these from your pockets. False if you have none on you.
func use_up(kind: StringName) -> bool:
	if piles().take(kind, 1) < 1:
		return false
	spent.emit(kind, 1)
	changed.emit()
	return true


## Puts this many out of one slot down at your feet, in a sack.
func drop(which: int, amount: int) -> void:
	var lie := piles()
	if which < 0 or which >= lie.piles.size() or lie.piles[which].is_empty():
		return
	var kind: StringName = lie.piles[which].kind
	lie.next_from(which)
	var n := lie.take(kind, mini(amount, lie.piles[which].n))
	if n > 0:
		Sack.drop_from(player, {kind: n})
		spent.emit(kind, n)
		changed.emit()


# ---------------------------------------------------------------- the string of fish

## Hangs a dead fish on your string. False if it is full.
func add_fish(kind: StringName, kilos: float) -> bool:
	if fish.size() >= STRING:
		return false
	fish.append({"kind": kind, "kilos": kilos})
	changed.emit()
	return true


## How many pieces for the pan a fish of this weight gives.
static func portions(kilos: float) -> int:
	return clampi(roundi(kilos * 0.8), 1, 10)


## Takes a fish off it, the last one if you don't say which. Nothing if there isn't one.
func take_fish(which := -1) -> Dictionary:
	if fish.is_empty() or which >= fish.size():
		return {}
	var one: Dictionary = fish.pop_at(which)
	changed.emit()
	return one


## Cuts one up into pieces for the pan. False if there is no room for them, and then it stays whole.
func cut_up(which: int) -> bool:
	if which < 0 or which >= fish.size():
		return false
	var pieces := portions(fish[which].kilos)
	if spare().put(&"raw_fish", pieces) < pieces:
		no_room.emit(&"raw_fish")
		return false
	take_fish(which)
	add(&"raw_fish", pieces)
	return true


# ---------------------------------------------------------------- losing it all

func is_empty() -> bool:
	for kind in goods:
		if goods[kind] > 0:
			return false
	return true


## Turns everything out, for when you pass out in the sea.
func turn_out() -> Dictionary:
	var out := {}
	for kind in goods:
		if goods[kind] > 0:
			out[kind] = goods[kind]
	goods.clear()
	changed.emit()
	return out


func _lockers() -> Array[Locker]:
	var out: Array[Locker] = []
	var on: Ship = player.ship
	if on == null and Land.of(player): # on the ground beside a house
		on = Land.of(player).near(player.global_position, 6.0)
	if on:
		for t in on.deck.things():
			if t is Locker and not t.is_queued_for_deletion():
				out.append(t as Locker)
	return out


# ---------------------------------------------------------------- saving. The goods and the fish are in saves.gd

func pack() -> Dictionary:
	return {"piles": piles().pack()}


func unpack(d: Dictionary) -> void:
	_piles.unpack(Saves.list(d, "piles"))
	changed.emit()
