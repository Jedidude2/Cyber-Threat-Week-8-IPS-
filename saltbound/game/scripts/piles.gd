class_name Piles
extends RefCounted
## Goods laid out in slots, one pile of one thing in each. Pockets, lockers, chests and traders all use it.
##
## Whoever owns the goods has a dictionary called "goods" (kind: how many), and those numbers are what counts. Anyone may
## change them. The piles are only how they lie, and sort_out() makes them agree again. Everything here does that by itself.
## A slot holds Pockets.PILE of one thing. More than fits, from an old save, lies past the last slot until it is used up.

var slots := 12 ## how many piles there is room for
var piles: Array[Dictionary] = [] ## one for each slot: {"kind": StringName, "n": int}, or {} if it is empty

var _of: Object # whose goods these are
var _next := -1 # the pile that the next ones come out of


func _init(of: Object, room: int) -> void:
	_of = of
	slots = room


## The piles of anything that has "goods": a locker, a chest, a sack. It keeps them with it, so that two people who
## look at once see the same.
static func of(owner: Object, room := 20) -> Piles:
	if owner.get(&"piles") is Piles:
		return owner.get(&"piles")
	if not owner.has_meta(&"piles"):
		owner.set_meta(&"piles", Piles.new(owner, room))
	return owner.get_meta(&"piles")


func _goods() -> Dictionary:
	return _of.get(&"goods")


# ---------------------------------------------------------------- how many

func used() -> int:
	sort_out()
	return piles.reduce(func(n: int, p: Dictionary) -> int: return n + int(not p.is_empty()), 0)


func is_full() -> bool:
	return used() >= slots


func count(kind: StringName) -> int:
	return int(_goods().get(kind, 0))


## How many more of this would fit.
func room_for(kind: StringName) -> int:
	sort_out()
	var n := 0
	var free := slots
	for i in piles.size():
		if not piles[i].is_empty():
			free -= 1
			if piles[i].kind == kind and i < slots:
				n += Pockets.PILE - int(piles[i].n)
	return n + maxi(free, 0) * Pockets.PILE


# ---------------------------------------------------------------- in and out

## Puts some in and says how many fitted.
func put(kind: StringName, amount: int) -> int:
	var fits := clampi(amount, 0, room_for(kind))
	if fits > 0:
		_goods()[kind] = count(kind) + fits
		sort_out()
	return fits


## Takes some out and says how many there were.
func take(kind: StringName, amount: int) -> int:
	var got := clampi(amount, 0, count(kind))
	if got > 0:
		_goods()[kind] = count(kind) - got
		sort_out()
	return got


## The next of this kind to go comes out of this pile.
func next_from(which: int) -> void:
	_next = which


## Moves some of a pile to somewhere else in here. Onto the same thing it makes one pile, onto something else they swap.
func shift(from: int, to: int, amount: int) -> bool:
	sort_out()
	if from == to or from < 0 or from >= piles.size() or to < 0 or to >= slots or piles[from].is_empty():
		return false
	amount = clampi(amount, 0, piles[from].n)
	if piles[to].is_empty():
		piles[to] = {"kind": piles[from].kind, "n": 0}
	elif piles[to].kind != piles[from].kind:
		if amount < piles[from].n: # half of one thing can't trade places with all of another
			return false
		var other := piles[to]
		piles[to] = piles[from]
		piles[from] = other
		return true
	amount = mini(amount, Pockets.PILE - int(piles[to].n))
	piles[to].n += amount
	piles[from].n -= amount
	if piles[from].n <= 0:
		piles[from] = {}
	return amount > 0


## Moves this many of a pile into somebody else's. Says how many fitted there. What didn't stays where it is.
func give(which: int, to: Piles, amount: int) -> int:
	sort_out()
	if which < 0 or which >= piles.size() or piles[which].is_empty():
		return 0
	var kind: StringName = piles[which].kind
	var went := to.put(kind, mini(amount, piles[which].n))
	next_from(which)
	take(kind, went)
	return went


# ---------------------------------------------------------------- keeping it tidy

## Makes the piles agree with the goods again, whoever changed them.
func sort_out() -> void:
	var goods := _goods()
	while piles.size() < slots:
		piles.append({})
	var lie := {}
	for p in piles:
		if not p.is_empty():
			lie[p.kind] = lie.get(p.kind, 0) + p.n
	for kind: StringName in lie:
		var over := int(lie[kind]) - int(goods.get(kind, 0))
		if over <= 0:
			continue
		if _next >= 0 and _next < piles.size() and piles[_next].get("kind", &"") == kind:
			over -= _less(_next, over)
		for i in range(piles.size() - 1, -1, -1):
			if over > 0 and piles[i].get("kind", &"") == kind:
				over -= _less(i, over)
	_next = -1
	for kind: StringName in goods:
		var short := int(goods[kind]) - int(lie.get(kind, 0))
		if short > 0:
			_lay(kind, short)
	# whatever lies past the last slot moves up as soon as there is room
	for i in range(slots, piles.size()):
		if not piles[i].is_empty():
			var free := piles.find({})
			if free >= 0 and free < slots:
				piles[free] = piles[i]
				piles[i] = {}
	while piles.size() > slots and piles[-1].is_empty():
		piles.pop_back()


func _less(which: int, by: int) -> int:
	var off := mini(by, piles[which].n)
	piles[which].n -= off
	if piles[which].n <= 0:
		piles[which] = {}
	return off


func _lay(kind: StringName, amount: int) -> void:
	for i in mini(slots, piles.size()):
		if amount > 0 and piles[i].get("kind", &"") == kind:
			var more := mini(amount, Pockets.PILE - int(piles[i].n))
			piles[i].n += more
			amount -= more
	while amount > 0:
		var free := piles.find({})
		if free < 0:
			free = piles.size()
			piles.append({})
		piles[free] = {"kind": kind, "n": mini(amount, Pockets.PILE)}
		amount -= Pockets.PILE


# ---------------------------------------------------------------- copies and saving

## The same goods in the same piles, to try things on. Nothing you do to it touches the real ones.
func copy() -> Piles:
	sort_out()
	var twin := Piles.new(Loan.new(_goods().duplicate()), slots)
	twin.piles = piles.duplicate(true)
	return twin


## How they lie, for a save. The goods themselves are saved by whoever owns them.
func pack() -> Array:
	sort_out()
	return piles.map(func(p: Dictionary) -> Array: return [] if p.is_empty() else [String(p.kind), p.n])


func unpack(from: Array) -> void:
	piles.clear()
	for one: Variant in from.slice(0, 200):
		var fine: bool = one is Array and one.size() == 2 and one[0] is String and Catalogue.GOODS.has(StringName(one[0])) and (one[1] is float or one[1] is int) and is_finite(one[1])
		piles.append({"kind": StringName(one[0]), "n": clampi(int(one[1]), 1, Pockets.PILE)} if fine else {})
	sort_out()


## Goods that belong to nobody.
class Loan extends RefCounted:
	var goods: Dictionary

	func _init(some: Dictionary) -> void:
		goods = some
