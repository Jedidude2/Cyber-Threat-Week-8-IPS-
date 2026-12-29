class_name Deck
extends Node3D
## The square pieces a ship is made of. Adds them, takes them away, and keeps the ship's solid shape to match.
## A building on land has one too, see plot.gd. What stands above the floor (walls, stairs, roofs) is the business of its Frame.
##
## Every piece has a cell, two whole numbers. The mast stands on the corner where the first four pieces meet, so
## those are (-1, -1), (0, -1), (-1, 0) and (0, 0). They can never be lost, so there is always something to stand on.
## Floors further up have a storey as well, counted from 1. The deck itself is storey 0.

signal changed

const CELL := 1.5 ## metres along one side of a piece
const FARTHEST := 11 ## how many pieces out from the mast you can build
const FIRST: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] ## bow, right, stern, left
const MAP_SIZE := 32
const STOREY := 2.5 ## metres from one floor to the next
const STOREYS := 3 ## floors one above the other, with the deck itself

var ship: Ship
var floors: Dictionary[Vector2i, FloorPiece] = {}
var upper: Dictionary[Vector3i, FloorPiece] = {} ## the floors further up, by cell and storey
var frame: Frame ## what stands above the floors
var on_land := false ## it stands on posts in the ground, and not on the water
var rooted: Array[Vector2i] = FIRST ## the pieces that can never be lost. A building has none
var middle := Vector2.ZERO ## the centre of all the pieces, measured from the mast
var half := Vector2(CELL, CELL) ## half the width and half the length of the box they fit in
var map: ImageTexture ## which cells hold a floor piece, for the sea to keep out from under them

var _shapes: Array[CollisionShape3D] = []


## Called by the ship once it is ready. Pieces already in the scene count as built.
func start(on: Ship) -> void:
	ship = on
	add_to_group(&"decks")
	map = ImageTexture.create_from_image(Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_R8))
	frame = Frame.new()
	frame.name = "Frame"
	add_child(frame)
	frame.start(self)
	for n in get_children():
		if n is FloorPiece:
			_take_in(n as FloorPiece, cell_at((n as FloorPiece).position))
	_refresh()


# ---------------------------------------------------------------- where things are

static func cell_at(on_ship: Vector3) -> Vector2i:
	return Vector2i(floori(on_ship.x / CELL), floori(on_ship.z / CELL))


static func centre_of(cell: Vector2i, storey := 0) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL, storey * STOREY, (cell.y + 0.5) * CELL)


## The storey someone whose feet are this high above the deck is on.
static func storey_at(high: float) -> int:
	return clampi(floori(high / STOREY + 0.12), 0, STOREYS - 1)


## The floor piece here, or null.
func piece_at(cell: Vector2i, storey := 0) -> FloorPiece:
	return floors.get(cell) if storey == 0 else upper.get(Vector3i(cell.x, cell.y, storey))


## Is there a floor here that things and walls can stand on?
func has_floor(cell: Vector2i, storey := 0) -> bool:
	return is_solid(cell) if storey == 0 else upper.has(Vector3i(cell.x, cell.y, storey))


## Is there floor under this point, or within "spare" metres of it? The point is measured from the ship.
func covers(on_ship: Vector3, spare := 0.0) -> bool:
	if floors.has(cell_at(on_ship)):
		return true
	if spare > 0.0:
		for x: float in [-spare, spare]:
			for z: float in [-spare, spare]:
				if floors.has(cell_at(on_ship + Vector3(x, 0.0, z))):
					return true
	return false


## Is there a floor piece here? A net does not count, because things drift into it.
func is_solid(cell: Vector2i) -> bool:
	return floors.has(cell) and floors[cell].kind == &"floor"


## The ways out from this cell that have no piece next to them.
func open_sides(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s in SIDES:
		if not floors.has(cell + s):
			out.append(s)
	return out


## Is this cell close enough to the mast to build on?
static func in_reach(cell: Vector2i) -> bool:
	return maxi(absi(cell.x * 2 + 1), absi(cell.y * 2 + 1)) < FARTHEST * 2


## Empty cells right beside the ship.
func free_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in floors:
		for s in SIDES:
			var c := cell + s
			if not floors.has(c) and not out.has(c) and in_reach(c):
				out.append(c)
	return out


## Would everything else still hang together without this piece?
func holds_without(cell: Vector2i) -> bool:
	if on_land: # every piece stands on posts of its own
		return true
	if rooted.has(cell):
		return false
	var seen: Dictionary[Vector2i, bool] = {FIRST[0]: true}
	var todo: Array[Vector2i] = [FIRST[0]]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for s in SIDES:
			var next := at + s
			if next != cell and floors.has(next) and not seen.has(next):
				seen[next] = true
				todo.append(next)
	return seen.size() == floors.size() - 1


## Pieces a shark can get its teeth into. It leaves nets alone, so they shelter what is behind them, and it can't get at
## a piece that holds up a wall.
func bitable() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if on_land:
		return out
	for cell in floors:
		var p := floors[cell]
		if p.kind == &"floor" and not p.guarded and not (p.thing is Bunk) and not open_sides(cell).is_empty() and holds_without(cell) and not frame.holds_up(cell):
			out.append(cell)
	return out


## A piece with nothing on it, for standing someone on. As near the mast as there is.
func clear_cell() -> Vector2i:
	var best := FIRST[2]
	var nearest := 1e6
	for cell in floors:
		var far := absf(cell.x + 0.5) + absf(cell.y + 0.5) - (0.1 if FIRST.has(cell) and cell.x < 0 and cell.y == 0 else 0.0)
		if floors[cell].kind == &"floor" and floors[cell].thing == null and far < nearest:
			nearest = far
			best = cell
	return best


## Everything that stands on it, on every storey.
func things() -> Array[Thing]:
	var out: Array[Thing] = []
	for cell in floors:
		out.append_array(floors[cell].things())
	for at in upper:
		out.append_array(upper[at].things())
	return out


## Kilos of everything that stands on this piece: things, walls, roofs and floors above it.
func weight_at(cell: Vector2i) -> float:
	return frame.weight_at(cell)


# ---------------------------------------------------------------- building and losing

func add_floor(kind: StringName, cell: Vector2i) -> FloorPiece:
	_add_quietly(kind, cell)
	_refresh()
	return floors[cell]


## A floor further up. The storey counts from 1.
func add_upper(kind: StringName, cell: Vector2i, storey: int) -> FloorPiece:
	_add_quietly(kind, cell, storey)
	_refresh()
	return upper[Vector3i(cell.x, cell.y, storey)]


## Stands something on a floor piece. Small things stand in one of its four corners, see Thing.
func add_thing(kind: StringName, cell: Vector2i, turn: int, storey := 0, corner := 0) -> Thing:
	var piece := piece_at(cell, storey)
	var thing: Thing = (load("res://scenes/pieces/%s.tscn" % kind) as PackedScene).instantiate()
	thing.piece = piece
	thing.turn = turn
	thing.corner = corner
	var goes: StringName = Catalogue.RECIPES.get(kind, {}).get("goes", &"on")
	thing.high = storey * STOREY
	match goes:
		&"small":
			thing.high += piece.thing.top if piece.thing else 0.0
			piece.small[corner] = thing
		&"flat":
			piece.rug = thing
		_:
			piece.thing = thing
	add_child(thing)
	thing.position = Thing.stands_at(goes, cell, corner) + Vector3.UP * thing.high
	thing.rotation.y = -turn * PI / 2.0
	# Only shapes directly under the ship are solid, so hand them over.
	for s: CollisionShape3D in thing.get_node("Solid").get_children():
		thing.solids.append(s)
		var at := transform * thing.transform * (thing.get_node("Solid") as Node3D).transform * s.transform
		s.get_parent().remove_child(s)
		s.owner = null
		ship.add_child(s)
		s.transform = at
	changed.emit()
	return thing


func guard(cell: Vector2i) -> void:
	floors[cell].guarded = true
	_refresh()


func unguard(cell: Vector2i) -> void:
	floors[cell].guarded = false
	_refresh()


func remove_thing(cell: Vector2i, storey := 0) -> void:
	take_out(piece_at(cell, storey).thing)


## Takes away one thing, wherever on the deck it stands.
func take_out(thing: Thing) -> void:
	for s in thing.solids:
		s.queue_free()
	thing.piece.forget(thing)
	thing.queue_free()
	changed.emit()


## The piece goes, with all that stands on it. Whatever has nothing left to rest on comes down.
func remove_floor(cell: Vector2i) -> void:
	_drop(floors[cell])
	floors.erase(cell)
	frame.settle()
	_refresh()


func remove_upper(cell: Vector2i, storey: int) -> void:
	var at := Vector3i(cell.x, cell.y, storey)
	_drop(upper[at])
	upper.erase(at)
	frame.settle()
	_refresh()


func _drop(piece: FloorPiece) -> void:
	for thing in piece.things():
		take_out(thing)
	piece.leaving()
	piece.queue_free()


func _take_in(piece: FloorPiece, cell: Vector2i, storey := 0) -> void:
	piece.deck = self
	piece.cell = cell
	piece.storey = storey
	if storey == 0:
		floors[cell] = piece
	else:
		upper[Vector3i(cell.x, cell.y, storey)] = piece


# ---------------------------------------------------------------- after every change

func _refresh() -> void:
	var low := Vector2(1e6, 1e6)
	var high := -low
	var picture := Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_R8)
	for cell in floors:
		low = low.min(Vector2(cell) * CELL)
		high = high.max(Vector2(cell + Vector2i.ONE) * CELL)
		if floors[cell].kind == &"floor":
			picture.set_pixel(cell.x + MAP_SIZE / 2, cell.y + MAP_SIZE / 2, Color.WHITE)
	map.update(picture)
	middle = (low + high) * 0.5
	half = (high - low) * 0.5
	for s in _shapes:
		ship.remove_child(s)
		s.queue_free()
	_shapes.clear()
	var solid: Array[Vector2i] = []
	for cell in floors:
		if floors[cell].kind == &"floor":
			solid.append(cell)
	for r in _cover(floors.keys()):
		_box(r, 0.06, 0.16, -0.08)
	if not on_land: # what floats underneath
		for r in _cover(solid):
			_box(r, -0.10, 0.48, -0.40)
	for storey in range(1, STOREYS):
		for r in _cover(upper.keys().filter(func(at: Vector3i) -> bool: return at.z == storey).map(func(at: Vector3i) -> Vector2i: return Vector2i(at.x, at.y))):
			_box(r, 0.06, 0.14, storey * STOREY - 0.07)
	for cell in floors:
		floors[cell].refresh()
	frame.refresh()
	ship.deck_changed()
	changed.emit()


## One solid box for a block of cells. "wider" is how far it sticks out past the pieces, both sides together.
func _box(cells: Rect2i, wider: float, tall: float, at: float) -> void:
	var b := BoxShape3D.new()
	b.size = Vector3(cells.size.x * CELL + wider, tall, cells.size.y * CELL + wider)
	var c := CollisionShape3D.new()
	c.shape = b
	ship.add_child(c)
	c.position = Vector3((cells.position.x + cells.size.x * 0.5) * CELL, at, (cells.position.y + cells.size.y * 0.5) * CELL)
	_shapes.append(c)


## Covers the cells with as few blocks as it easily can. Fewer blocks means fewer joins to walk over.
func _cover(cells: Array) -> Array[Rect2i]:
	var left: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		left[c] = true
	var out: Array[Rect2i] = []
	while not left.is_empty():
		var best := Rect2i()
		for c in left:
			if left.has(c + Vector2i.LEFT) and left.has(c + Vector2i.UP):
				continue # a bigger block starts further back
			var wide := 99
			var long := 0
			while left.has(c + Vector2i(0, long)):
				var w := 0
				while w < wide and left.has(c + Vector2i(w, long)):
					w += 1
				wide = w
				long += 1
				if wide * long > best.get_area():
					best = Rect2i(c, Vector2i(wide, long))
		for x in best.size.x:
			for y in best.size.y:
				left.erase(best.position + Vector2i(x, y))
		out.append(best)
	return out


# ---------------------------------------------------------------- saving

func pack() -> Array:
	var out := []
	for cell in floors:
		var p := floors[cell]
		var d := {"x": cell.x, "y": cell.y, "kind": p.kind, "bites": p.bites, "guard": p.guarded, "holds": p.pack()}
		_pack_things(p, d)
		out.append(d)
	for at in upper:
		var d := {"x": at.x, "y": at.y, "storey": at.z, "kind": upper[at].kind}
		_pack_things(upper[at], d)
		out.append(d)
	out.append_array(frame.pack())
	return out


func _pack_things(p: FloorPiece, d: Dictionary) -> void:
	if p.thing:
		d["thing"] = {"kind": p.thing.kind, "turn": p.thing.turn, "holds": p.thing.pack()}
	var more := []
	for t in p.things():
		if t != p.thing:
			more.append({"kind": t.kind, "turn": t.turn, "corner": t.corner, "holds": t.pack()})
	if not more.is_empty():
		d["small"] = more


## Swaps everything for what is in this list. It has been through Saves.clean_deck() if it comes from a file.
func unpack(pieces: Array) -> void:
	frame.clear()
	for p: FloorPiece in floors.values() + upper.values():
		for thing in p.things():
			thing.set_meta(&"put_away", true) # it comes back from the save, so nothing falls out of it
			take_out(thing)
	for p: FloorPiece in floors.values() + upper.values(): # only now, because everybody hears about each thing that goes
		p.free()
	floors.clear()
	upper.clear()
	for cell in rooted: # whatever the file says, there is always something to stand on
		_add_quietly(&"floor", cell)
	for d: Dictionary in pieces:
		var cell := Vector2i(int(d.x), int(d.y))
		var storey := int(d.get("storey", 0))
		if Frame.is_part(StringName(d.kind)):
			continue
		if piece_at(cell, storey) == null:
			_add_quietly(StringName(d.kind), cell, storey)
		if storey == 0:
			floors[cell].bites = int(d.get("bites", 0))
			floors[cell].guarded = bool(d.get("guard", false))
			floors[cell].unpack(d.get("holds", {}))
	frame.unpack(pieces)
	frame.settle()
	_refresh()
	for d: Dictionary in pieces:
		var cell := Vector2i(int(d.x), int(d.y))
		var storey := int(d.get("storey", 0))
		if d.has("thing"):
			add_thing(StringName(d.thing.kind), cell, int(d.thing.turn), storey).unpack(d.thing.get("holds", {}))
		for one: Dictionary in d.get("small", []):
			add_thing(StringName(one.kind), cell, int(one.turn), storey, int(one.get("corner", 0))).unpack(one.get("holds", {}))


func _add_quietly(kind: StringName, cell: Vector2i, storey := 0) -> void:
	var scene := &"foundation" if on_land and kind == &"floor" else kind
	var piece: FloorPiece = (load("res://scenes/pieces/%s.tscn" % scene) as PackedScene).instantiate()
	piece.position = centre_of(cell, storey)
	_take_in(piece, cell, storey)
	add_child(piece)
