class_name Deck
extends Node3D
## The square pieces a ship is made of. Adds them, takes them away, and keeps the ship's solid shape to match.
##
## Every piece has a cell, two whole numbers. The mast stands on the corner where the first four pieces meet, so
## those are (-1, -1), (0, -1), (-1, 0) and (0, 0). They can never be lost, so there is always something to stand on.

signal changed

const CELL := 1.5 ## metres along one side of a piece
const FARTHEST := 11 ## how many pieces out from the mast you can build
const FIRST: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] ## bow, right, stern, left
const MAP_SIZE := 32

var ship: Ship
var floors: Dictionary[Vector2i, FloorPiece] = {}
var middle := Vector2.ZERO ## the centre of all the pieces, measured from the mast
var half := Vector2(CELL, CELL) ## half the width and half the length of the box they fit in
var map: ImageTexture ## which cells hold a floor piece, for the sea to keep out from under them

var _shapes: Array[CollisionShape3D] = []


## Called by the ship once it is ready. Pieces already in the scene count as built.
func start(on: Ship) -> void:
	ship = on
	map = ImageTexture.create_from_image(Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_R8))
	for n in get_children():
		if n is FloorPiece:
			_take_in(n as FloorPiece, cell_at((n as FloorPiece).position))
	_refresh()


# ---------------------------------------------------------------- where things are

static func cell_at(on_ship: Vector3) -> Vector2i:
	return Vector2i(floori(on_ship.x / CELL), floori(on_ship.z / CELL))


static func centre_of(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)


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
	if FIRST.has(cell):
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


## Pieces a shark can get its teeth into. It leaves nets alone, so they shelter what is behind them.
func bitable() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in floors:
		var p := floors[cell]
		if p.kind == &"floor" and not p.guarded and not (p.thing is Bunk) and not open_sides(cell).is_empty() and holds_without(cell):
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


func things() -> Array[Thing]:
	var out: Array[Thing] = []
	for cell in floors:
		if floors[cell].thing:
			out.append(floors[cell].thing)
	return out


# ---------------------------------------------------------------- building and losing

func add_floor(kind: StringName, cell: Vector2i) -> FloorPiece:
	_add_quietly(kind, cell)
	_refresh()
	return floors[cell]


func add_thing(kind: StringName, cell: Vector2i, turn: int) -> Thing:
	var thing: Thing = (load("res://scenes/pieces/%s.tscn" % kind) as PackedScene).instantiate()
	thing.piece = floors[cell]
	thing.turn = turn
	floors[cell].thing = thing
	add_child(thing)
	thing.position = centre_of(cell)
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


func remove_thing(cell: Vector2i) -> void:
	var piece := floors[cell]
	for s in piece.thing.solids:
		s.queue_free()
	piece.thing.queue_free()
	piece.thing = null
	changed.emit()


func remove_floor(cell: Vector2i) -> void:
	if floors[cell].thing:
		remove_thing(cell)
	floors[cell].leaving()
	floors[cell].queue_free()
	floors.erase(cell)
	_refresh()


func _take_in(piece: FloorPiece, cell: Vector2i) -> void:
	piece.deck = self
	piece.cell = cell
	floors[cell] = piece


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
	for r in _cover(solid):
		_box(r, -0.10, 0.48, -0.40)
	for cell in floors:
		floors[cell].refresh()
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
		if p.thing:
			d["thing"] = {"kind": p.thing.kind, "turn": p.thing.turn, "holds": p.thing.pack()}
		out.append(d)
	return out


func unpack(pieces: Array) -> void:
	for cell: Vector2i in floors.keys():
		if floors[cell].thing:
			remove_thing(cell)
		floors[cell].free()
	floors.clear()
	for cell in FIRST: # whatever the file says, there is always something to stand on
		_add_quietly(&"floor", cell)
	for d: Dictionary in pieces:
		var cell := Vector2i(int(d.x), int(d.y))
		if not floors.has(cell):
			_add_quietly(StringName(d.kind), cell)
		floors[cell].bites = int(d.get("bites", 0))
		floors[cell].guarded = bool(d.get("guard", false))
		floors[cell].unpack(d.get("holds", {}))
	_refresh()
	for d: Dictionary in pieces:
		if d.has("thing"):
			var t := add_thing(StringName(d.thing.kind), Vector2i(int(d.x), int(d.y)), int(d.thing.turn))
			t.unpack(d.thing.get("holds", {}))


func _add_quietly(kind: StringName, cell: Vector2i) -> void:
	var piece: FloorPiece = (load("res://scenes/pieces/%s.tscn" % kind) as PackedScene).instantiate()
	piece.position = centre_of(cell)
	_take_in(piece, cell)
	add_child(piece)
