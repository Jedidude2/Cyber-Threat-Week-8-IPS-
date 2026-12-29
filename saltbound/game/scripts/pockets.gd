class_name Pockets
extends Node
## What one person is carrying. Aboard, it counts what is in the lockers too, so nobody has to move things between boxes.

signal changed
signal got(kind: StringName, amount: int)
signal no_room(kind: StringName)

const STRING := 5 ## how many dead fish hang on your string at most

var goods: Dictionary[StringName, int] = {}
var fish: Array[Dictionary] = [] ## dead ones, on a string at your belt: {"kind": StringName, "kilos": float}

@onready var player: Player = get_parent()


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
		var mine := mini(owed, goods.get(kind, 0))
		goods[kind] = goods.get(kind, 0) - mine
		owed -= mine
		for l in _lockers():
			owed -= l.take(kind, owed)
	changed.emit()
	return true


## Puts something in your pockets, and what doesn't fit in a locker. Gives back how much was left over.
func add(kind: StringName, amount: int, quietly := false) -> int:
	if amount <= 0:
		return 0
	var left := amount
	var fits := mini(left, Catalogue.CARRY - int(goods.get(kind, 0)))
	goods[kind] = goods.get(kind, 0) + fits
	left -= fits
	for l in _lockers():
		left -= l.put(kind, left)
	if amount > left and not quietly:
		got.emit(kind, amount - left)
	if left > 0:
		no_room.emit(kind)
	changed.emit()
	return left


## How much more of each thing fits, in your pockets and the lockers aboard.
func room() -> Dictionary:
	var out := {}
	for kind in Catalogue.GOODS:
		out[kind] = Catalogue.CARRY - int(goods.get(kind, 0))
		for l in _lockers():
			out[kind] += Catalogue.LOCKER - int(l.goods.get(kind, 0))
	return out


## Puts away as much of this as fits. Gives back the rest.
func add_all(some: Dictionary, quietly := false) -> Dictionary:
	var left := {}
	for kind: StringName in Catalogue.GOODS:
		var over := add(kind, int(some.get(kind, 0)), quietly)
		if over > 0:
			left[kind] = over
	return left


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
	if player.ship:
		for t in player.ship.deck.things():
			if t is Locker:
				out.append(t as Locker)
	return out
