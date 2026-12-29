class_name Frame
extends Node3D
## Everything above the floors of a deck that belongs to the building: walls, doors, pillars, stairs, ladders and roofs.
##
## None of it is a node of its own. A part is a few numbers in "parts", a Crowd draws them all together, and walls in a line
## share one solid box, so a big house costs next to nothing and there are no joins to catch on.
##
## A part has a slot, four whole numbers: its cell, which place in that cell, and its storey. The places are the bow edge,
## the left edge, the roof, the post on the bow left corner, the stairs, and something leaning on each of the four sides.
## The right and stern edges of a cell are the left and bow edges of the next one, so there is only one name for each.

enum Place { BOW_EDGE, LEFT_EDGE, ROOF, CORNER, STAIRS, SIDE } ## SIDE and the three after it are the four sides, in the order of Deck.SIDES

const GOES: Array[StringName] = [&"edge", &"roof", &"corner", &"stairs", &"lean", &"steps"] ## what a recipe says it goes on, if it is one of these parts
const STRONG: Array[StringName] = [&"wall", &"window", &"doorway", &"wall_tin", &"window_tin", &"doorway_tin", &"pillar"] ## these hold up a floor or a roof
const TALL: Dictionary[StringName, float] = {&"half_wall": 1.06, &"half_wall_tin": 1.06, &"fence": 1.02} ## the rest reach the ceiling
const CEILING := 2.45
const THICK := 0.11
const DOOR := Vector2(0.47, 2.06) ## half the width of a doorway, and its height
const FROM_A_WALL := 2 ## how many pieces out from what holds it up a floor or a roof can reach
const KILOS: Dictionary[StringName, float] = {&"timber": 6.0, &"scrap": 4.0, &"stone": 5.0, &"metal": 5.0, &"plastic": 1.5, &"glass": 2.0, &"rope": 1.0, &"palm_leaf": 1.0, &"twine": 0.3, &"cloth": 0.8}


## One part. "turn" is which way it faces: 0 or 1 for what stands on an edge, 0 to 3 for the rest.
class Part:
	var kind := &""
	var slot := Vector4i.ZERO
	var turn := 0
	var copies: Array = [] # [number in the crowd, where it belongs]
	var node: Node3D = null # a door or a ladder has something of its own that you can use

	func cell() -> Vector2i:
		return Vector2i(slot.x, slot.y)

	func place() -> int:
		return slot.z

	func storey() -> int:
		return slot.w

	func side() -> int:
		return slot.z - Place.SIDE


var deck: Deck
var parts: Dictionary[Vector4i, Part] = {}
var crowd := Crowd.new()

var _boxes: Dictionary[Array, CollisionShape3D] = {} # the solid shapes, by what they are
var _roofs: Dictionary[int, Array] = {} # the nodes that show the roofs of each storey
var _roof_like := {} # and what they were made from, so that they are only made again when they change
var _coming: Array[Array] = [] # parts that are still dropping into place: [part, seconds so far, from how high]
var _posts: Dictionary[Vector2i, int] = {} # posts in the ground, one for each corner of a floor on land
var _joints: Dictionary[Vector4i, int] = {} # and the ones where walls meet: corner, storey, and 1 if it is a tall one


static func is_part(kind: StringName) -> bool:
	return Catalogue.RECIPES.get(kind, {}).get("goes", &"") in GOES


## Can this kind of part go in this sort of place?
static func fits(kind: StringName, place: int) -> bool:
	match Catalogue.RECIPES[kind].goes:
		&"edge": return place in [Place.BOW_EDGE, Place.LEFT_EDGE]
		&"roof": return place == Place.ROOF
		&"corner": return place == Place.CORNER
		&"stairs": return place == Place.STAIRS
	return place >= Place.SIDE


func start(on: Deck) -> void:
	deck = on
	crowd.name = "Crowd"
	add_child(crowd)
	set_process(false)


# ---------------------------------------------------------------- slots

## The slot of the edge on this side of a cell.
static func edge(cell: Vector2i, side: int, storey: int) -> Vector4i:
	match side:
		0: return Vector4i(cell.x, cell.y, Place.BOW_EDGE, storey)
		1: return Vector4i(cell.x + 1, cell.y, Place.LEFT_EDGE, storey)
		2: return Vector4i(cell.x, cell.y + 1, Place.BOW_EDGE, storey)
	return Vector4i(cell.x, cell.y, Place.LEFT_EDGE, storey)


## The two cells an edge lies between.
static func beside(slot: Vector4i) -> Array[Vector2i]:
	var cell := Vector2i(slot.x, slot.y)
	return [cell, cell + (Vector2i(0, -1) if slot.z == Place.BOW_EDGE else Vector2i(-1, 0))]


## The four cells that meet at a corner.
static func around(corner: Vector2i) -> Array[Vector2i]:
	return [corner, corner - Vector2i(1, 0), corner - Vector2i(0, 1), corner - Vector2i(1, 1)]


## Where a part stands, measured from the deck.
static func where(slot: Vector4i, turn: int) -> Transform3D:
	var up := slot.w * Deck.STOREY
	match slot.z:
		Place.BOW_EDGE:
			return Transform3D(Basis(Vector3.UP, PI * turn), Vector3((slot.x + 0.5) * Deck.CELL, up, slot.y * Deck.CELL))
		Place.LEFT_EDGE:
			return Transform3D(Basis(Vector3.UP, PI * 0.5 + PI * turn), Vector3(slot.x * Deck.CELL, up, (slot.y + 0.5) * Deck.CELL))
		Place.ROOF:
			return Transform3D(Basis.IDENTITY, Deck.centre_of(Vector2i(slot.x, slot.y), slot.w) + Vector3.UP * CEILING)
		Place.CORNER:
			return Transform3D(Basis(Vector3.UP, PI * 0.5 * turn), Vector3(slot.x * Deck.CELL, up, slot.y * Deck.CELL))
		Place.STAIRS:
			return Transform3D(Basis(Vector3.UP, -PI * 0.5 * turn), Deck.centre_of(Vector2i(slot.x, slot.y), slot.w))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5 * (slot.z - Place.SIDE)), Deck.centre_of(Vector2i(slot.x, slot.y), slot.w))


## Every cell this part takes up or stands on.
static func cells_of(slot: Vector4i, turn: int) -> Array[Vector2i]:
	var cell := Vector2i(slot.x, slot.y)
	match slot.z:
		Place.BOW_EDGE, Place.LEFT_EDGE: return beside(slot)
		Place.CORNER: return around(cell)
		Place.STAIRS: return [cell, cell + Deck.SIDES[turn]]
	return [cell]


# ---------------------------------------------------------------- adding and taking away

func put(kind: StringName, slot: Vector4i, turn := 0) -> Part:
	var p := _put_quietly(kind, slot, turn)
	refresh()
	deck.changed.emit()
	return p


func _put_quietly(kind: StringName, slot: Vector4i, turn: int) -> Part:
	if parts.has(slot):
		_drop(parts[slot])
	var p := Part.new()
	p.kind = kind
	p.slot = slot
	p.turn = turn
	parts[slot] = p
	if slot.z != Place.ROOF:
		_draw(p)
	if kind.begins_with("doorway"):
		p.node = Door.new()
	elif kind == &"ladder":
		p.node = Ladder.new()
	if p.node:
		add_child(p.node)
		p.node.transform = where(slot, turn)
		p.node.call(&"start", self, p)
	return p


func take(p: Part) -> void:
	_drop(p)
	settle()
	refresh()
	deck.changed.emit()


func _drop(p: Part) -> void:
	for one: Array in p.copies:
		crowd.take(one[0])
	p.copies.clear()
	if p.node:
		p.node.call(&"stop")
		p.node.queue_free()
		p.node = null
	parts.erase(p.slot)


func clear() -> void:
	for p: Part in parts.values():
		_drop(p)
	_coming.clear()


## Takes away whatever has nothing left to rest on.
func settle() -> void:
	for one: Variant in unheld():
		if one is Part:
			_drop(one)
		else:
			var at: Vector3i = one
			for thing in deck.upper[at].things():
				deck.take_out(thing)
			deck.upper[at].queue_free()
			deck.upper.erase(at)


func _draw(p: Part) -> void:
	var looks := Crowd.looks_of(p.kind)
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([p.slot, p.kind])
	var look: Array = looks[luck.randi() % looks.size()]
	var here := where(p.slot, p.turn)
	if p.slot.z < Place.ROOF: # nobody hangs a wall perfectly straight
		here.basis = here.basis * Basis.from_euler(Vector3(luck.randf_range(-0.004, 0.004), luck.randf_range(-0.004, 0.004), luck.randf_range(-0.005, 0.005)))
	var shade := luck.randf_range(0.90, 1.05)
	for one: Array in look:
		var at := here * (one[2] as Transform3D)
		p.copies.append([crowd.put(one[0], one[1], at, Color(shade, shade * luck.randf_range(0.985, 1.0), shade * luck.randf_range(0.96, 1.0))), at])


# ---------------------------------------------------------------- what holds up what

## Everything that would come down if "without" were gone: parts, and the places of upper floors. Without can be a part, the
## cell of a floor on the deck, or the cell and storey of one further up.
func unheld(without: Variant = null) -> Array:
	var out := []
	var fine: Dictionary[Vector4i, bool] = {} # parts that stand firm
	var floors: Dictionary[Vector3i, bool] = {}
	for cell in deck.floors:
		if deck.is_solid(cell) and not is_same(without, cell):
			floors[Vector3i(cell.x, cell.y, 0)] = true
	for storey in Deck.STOREYS:
		for slot in parts:
			if slot.w != storey or slot.z == Place.ROOF or is_same(parts[slot], without):
				continue
			var cells := cells_of(slot, parts[slot].turn)
			var on: Callable = func(c: Vector2i) -> bool: return floors.has(Vector3i(c.x, c.y, storey))
			var ok := false
			if slot.z == Place.STAIRS:
				ok = cells.all(on)
			else:
				ok = cells.any(on)
			var below := slot - Vector4i(0, 0, 0, 1)
			if not ok and slot.z in [Place.BOW_EDGE, Place.LEFT_EDGE, Place.CORNER]:
				ok = fine.has(below) and parts[below].kind in STRONG
			if ok:
				fine[slot] = true
			else:
				out.append(parts[slot])
		var roof: Array[Vector2i] = []
		for slot in parts:
			if slot.z == Place.ROOF and slot.w == storey and not is_same(parts[slot], without):
				roof.append(Vector2i(slot.x, slot.y))
		var firm := _reached(roof, storey, fine)
		for cell in roof:
			if not firm.has(cell):
				out.append(parts[Vector4i(cell.x, cell.y, Place.ROOF, storey)])
		var next: Array[Vector2i] = []
		for at in deck.upper:
			if at.z == storey + 1 and not is_same(without, at):
				next.append(Vector2i(at.x, at.y))
		firm = _reached(next, storey, fine)
		for cell in next:
			if firm.has(cell):
				floors[Vector3i(cell.x, cell.y, storey + 1)] = true
			else:
				out.append(Vector3i(cell.x, cell.y, storey + 1))
	return out


## Which of these cells hold together: those right on top of something strong, and those a little way out from them.
func _reached(cells: Array[Vector2i], storey: int, fine: Variant) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var edge_of: Array[Vector2i] = []
	for cell in cells:
		if _rests(cell, storey, fine):
			out[cell] = 0
			edge_of.append(cell)
	for far in range(1, FROM_A_WALL + 1):
		var next: Array[Vector2i] = []
		for cell in edge_of:
			for side in Deck.SIDES:
				if cells.has(cell + side) and not out.has(cell + side):
					out[cell + side] = far
					next.append(cell + side)
		edge_of = next
	return out


## Does something strong stand right under the ceiling of this cell? "fine" is null to count everything that is there.
func _rests(cell: Vector2i, storey: int, fine: Variant = null) -> bool:
	for side in 4:
		var slot := edge(cell, side, storey)
		if parts.has(slot) and parts[slot].kind in STRONG and (fine == null or fine.has(slot)):
			return true
	for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
		var slot := Vector4i(corner.x, corner.y, Place.CORNER, storey)
		if parts.has(slot) and (fine == null or fine.has(slot)):
			return true
	return false


## Would a floor or a roof over this cell have something to rest on?
func would_hold(cell: Vector2i, storey: int, roof: bool) -> bool:
	var there: Array[Vector2i] = [cell]
	for slot in parts:
		if roof and slot.z == Place.ROOF and slot.w == storey:
			there.append(Vector2i(slot.x, slot.y))
	for at in deck.upper:
		if not roof and at.z == storey + 1:
			there.append(Vector2i(at.x, at.y))
	return _reached(there, storey, null).has(cell)


## Do stairs or a ladder stand on this cell?
func stairs_on(cell: Vector2i, storey: int) -> bool:
	for side in 4:
		if parts.has(Vector4i(cell.x, cell.y, Place.SIDE + side, storey)) and parts[Vector4i(cell.x, cell.y, Place.SIDE + side, storey)].kind == &"ladder":
			return true
	return _stairs_over(cell, storey)


## Do stairs or a ladder need the space over this cell?
func stairs_through(cell: Vector2i, storey: int) -> bool:
	for side in 4:
		var slot := Vector4i(cell.x, cell.y, Place.SIDE + side, storey)
		if parts.has(slot) and parts[slot].kind == &"ladder":
			return true
	return _stairs_over(cell, storey)


func _stairs_over(cell: Vector2i, storey: int) -> bool:
	for at: Vector2i in [cell, cell + Vector2i(0, 1), cell + Vector2i(0, -1), cell + Vector2i(1, 0), cell + Vector2i(-1, 0)]:
		var slot := Vector4i(at.x, at.y, Place.STAIRS, storey)
		if parts.has(slot) and cells_of(slot, parts[slot].turn).has(cell):
			return true
	return false


## Do stairs run over this edge?
func stairs_cross(slot: Vector4i) -> bool:
	var sides := beside(slot)
	for at in sides:
		var s := Vector4i(at.x, at.y, Place.STAIRS, slot.w)
		if parts.has(s) and cells_of(s, parts[s].turn).has(sides[1] if at == sides[0] else sides[0]):
			return true
	return false


## The part that a solid shape belongs to, when it was hit at this point. Null if it is not one of these.
func part_hit(shape: Node, at: Vector3, normal: Vector3) -> Part:
	for storey: int in _roofs:
		if _roofs[storey].has(shape):
			var cell := Deck.cell_at(at)
			var slot := Vector4i(cell.x, cell.y, Place.ROOF, storey)
			if not parts.has(slot): # the part that sticks out past the wall
				cell = Deck.cell_at(at - normal * Vector3(1, 0, 1) * 1.2)
				slot = Vector4i(cell.x, cell.y, Place.ROOF, storey)
			return parts.get(slot)
	for slot in parts:
		if parts[slot].node is Door and (parts[slot].node as Door).is_block(shape):
			return parts[slot]
	for key in _boxes:
		if _boxes[key] == shape:
			if key[0] != "wall":
				return parts.get(key[1])
			var line: Array = key[1]
			var along := (at.x if line[0] == Place.BOW_EDGE else at.z) - 0.001
			var n := floori(clampf(along, key[2].x + 0.01, key[2].y - 0.01) / Deck.CELL)
			return parts.get(Vector4i(n, line[2], line[0], line[1]) if line[0] == Place.BOW_EDGE else Vector4i(line[2], n, line[0], line[1]))
	return null


## Does anything of the building stand on this piece of the deck? The shark can't get at one that carries a wall.
func holds_up(cell: Vector2i) -> bool:
	for slot in parts:
		if slot.w == 0 and slot.z != Place.ROOF and slot.z < Place.SIDE and cells_of(slot, parts[slot].turn).has(cell):
			return true
	return false


## Is there a roof or a floor over this cell of this storey?
func is_covered(cell: Vector2i, storey := 0) -> bool:
	return parts.has(Vector4i(cell.x, cell.y, Place.ROOF, storey)) or deck.upper.has(Vector3i(cell.x, cell.y, storey + 1))


## Kilos of everything that stands on this piece of the deck, on every storey.
func weight_at(cell: Vector2i) -> float:
	var out := 0.0
	for slot in parts:
		var cells := cells_of(slot, parts[slot].turn).filter(func(c: Vector2i) -> bool: return deck.floors.has(c))
		if cells.has(cell):
			out += kilos_of(parts[slot].kind) / cells.size()
	for storey in Deck.STOREYS:
		var p := deck.piece_at(cell, storey)
		if p:
			if storey > 0:
				out += kilos_of(p.kind)
			for t in p.things():
				out += kilos_of(t.kind)
				var inside := t.contents()
				for good: StringName in inside:
					out += KILOS.get(good, 0.5) * inside[good]
	return out


static func kilos_of(kind: StringName) -> float:
	var out := 0.0
	var cost: Dictionary = Catalogue.RECIPES.get(kind, {}).get("cost", {})
	for good: StringName in cost:
		out += KILOS.get(good, 1.0) * cost[good]
	return out


# ---------------------------------------------------------------- solid shapes, roofs and posts, after every change

func refresh() -> void:
	_make_solid()
	for storey in Deck.STOREYS:
		_make_roof(storey)
	_make_joints()
	if deck.on_land:
		_make_posts()


## Walls that stand in a line become one long box, from the start of the first to the end of the last.
func _make_solid() -> void:
	var lines := {} # [place, storey, line, how high it starts, how high it ends] to pieces of that line: from and to, in metres
	var want := {}
	for slot in parts:
		var p := parts[slot]
		match slot.z:
			Place.BOW_EDGE, Place.LEFT_EDGE:
				var along := slot.z == Place.BOW_EDGE
				var from := (slot.x if along else slot.y) * Deck.CELL
				var line := slot.y if along else slot.x
				var spans := [[from, from + Deck.CELL, 0.0, TALL.get(p.kind, CEILING)]]
				if p.kind.begins_with("doorway"):
					var mid := from + Deck.CELL * 0.5
					spans = [[from, mid - DOOR.x, 0.0, CEILING], [mid + DOOR.x, from + Deck.CELL, 0.0, CEILING], [mid - DOOR.x, mid + DOOR.x, DOOR.y, CEILING]]
				for one: Array in spans:
					var key := [slot.z, slot.w, line, one[2], one[3]]
					if not lines.has(key):
						lines[key] = []
					lines[key].append(Vector2(one[0], one[1]))
			Place.CORNER:
				want[["corner", slot]] = [Vector3(0.17, CEILING, 0.17), where(slot, 0) * Transform3D(Basis.IDENTITY, Vector3(0, CEILING * 0.5, 0))]
			Place.STAIRS:
				var ramp := _ramp(-Deck.CELL * 1.5 + 0.03, Deck.STOREY, atan2(Deck.STOREY, Deck.CELL * 2.0), 4.02, 0.24)
				want[["stairs", slot, p.turn]] = [ramp[0], where(slot, p.turn) * (ramp[1] as Transform3D)]
			Place.ROOF:
				pass
			_:
				if p.kind == &"steps":
					var ramp := _ramp(Deck.CELL * 0.5 + 0.03, 0.0, atan2(0.19, 0.27), 2.9, 0.2)
					want[["steps", slot]] = [ramp[0], where(slot, 0) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (ramp[1] as Transform3D)]
				elif p.kind == &"ladder":
					want[["ladder", slot]] = [Vector3(0.5, CEILING, 0.06), where(slot, 0) * Transform3D(Basis.IDENTITY, Vector3(0, CEILING * 0.5, -Deck.CELL * 0.5 + 0.10))]
	for key: Array in lines:
		var spans: Array = lines[key]
		spans.sort()
		var runs := [spans[0]]
		for one: Vector2 in spans.slice(1):
			if one.x <= runs.back().y + 0.001:
				runs[-1] = Vector2(runs.back().x, maxf(runs.back().y, one.y))
			else:
				runs.append(one)
		for run: Vector2 in runs:
			var from := run.x - (THICK * 0.5 if is_zero_approx(fposmod(run.x + 0.001, Deck.CELL) - 0.001) else 0.0) # round the corner
			var to := run.y + (THICK * 0.5 if is_zero_approx(fposmod(run.y + 0.001, Deck.CELL) - 0.001) else 0.0)
			var size := Vector3(to - from, key[4] - key[3], THICK)
			var at := Vector3((from + to) * 0.5, key[1] * Deck.STOREY + (key[3] + key[4]) * 0.5, key[2] * Deck.CELL)
			var turned := Basis.IDENTITY
			if key[0] == Place.LEFT_EDGE:
				at = Vector3(at.z, at.y, at.x)
				turned = Basis(Vector3.UP, PI * 0.5)
			want[["wall", key, run]] = [size, Transform3D(turned, at)]
	for key: Array in _boxes.keys():
		if not want.has(key):
			_boxes[key].queue_free()
			_boxes.erase(key)
	for key: Array in want:
		if not _boxes.has(key):
			var box := BoxShape3D.new()
			box.size = want[key][0]
			_boxes[key] = solid(box, want[key][1])


## The slope you walk up on: its size and where it is. It comes down towards +z from the edge of a floor this high. The solid
## part of a floor sticks out 3 cm past its boards, and the slope ends a finger higher than that, or your feet would catch on it.
static func _ramp(edge: float, high: float, steep: float, long: float, thick: float) -> Array:
	var down := Vector3(0, -sin(steep), cos(steep))
	var up := Vector3(0, cos(steep), sin(steep))
	var top := Vector3(0, high + 0.010 + 0.015 * tan(steep), edge - 0.015)
	return [Vector3(1.24, thick, long), Transform3D(Basis(Vector3.RIGHT, steep), top + down * long * 0.5 - up * thick * 0.5)]


## A solid shape has to be right under the ship. This puts one there.
func solid(shape: Shape3D, at: Transform3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.set_meta(&"of_a_house", true)
	c.shape = shape
	c.transform = deck.transform * at
	deck.ship.add_child(c)
	return c


## The roof pieces of one storey make one shape together, see roof_shape.gd.
func _make_roof(storey: int) -> void:
	var cells := {}
	for slot in parts:
		if slot.z == Place.ROOF and slot.w == storey:
			cells[Vector2i(slot.x, slot.y)] = parts[slot].kind
	var likes := {}
	if not cells.is_empty():
		var closed := goes_on_at.bind(storey)
		var high := RoofShape.heights(cells, closed)
		for cell: Vector2i in cells:
			likes[cell] = [cells[cell], RoofShape.describe(cell, cells, high, closed)]
	if likes == _roof_like.get(storey, {}):
		return
	_roof_like[storey] = likes
	for n: Node in _roofs.get(storey, []):
		n.queue_free()
	_roofs[storey] = []
	if likes.is_empty():
		return
	var up := Vector3.UP * (storey * Deck.STOREY + CEILING)
	var meshes := {}
	var top := PackedVector3Array()
	for cell: Vector2i in likes:
		var look: StringName = likes[cell][0]
		var made := RoofShape.piece(look, likes[cell][1])
		var at := Transform3D(Basis.IDENTITY, Deck.centre_of(cell))
		for one: Array in [[look, made[0]], [&"wood", made[1]]]:
			if not meshes.has(one[0]):
				meshes[one[0]] = []
			meshes[one[0]].append([one[1], at])
		for p: Vector3 in made[2]:
			top.append(p + at.origin)
	var home := Node3D.new()
	home.position = up
	add_child(home)
	_roofs[storey].append(home)
	for look: StringName in meshes:
		var m := MeshInstance3D.new()
		m.mesh = RoofShape.join(meshes[look])
		m.material_override = load("res://materials/%s.tres" % {&"roof_palm": "thatch", &"roof_tin": "tin"}.get(look, String(look)))
		home.add_child(m)
	var skin := ConcavePolygonShape3D.new()
	skin.backface_collision = true
	skin.set_faces(top)
	_roofs[storey].append(solid(skin, Transform3D(Basis.IDENTITY, up)))


## Does the house go on above this cell, so that a roof beside it should lean against the wall there?
func goes_on_at(cell: Vector2i, cells: Dictionary, storey: int) -> bool:
	if not deck.upper.has(Vector3i(cell.x, cell.y, storey + 1)):
		return false
	for side in 4:
		if cells.has(cell + Deck.SIDES[side]):
			var slot := edge(cell, side, storey + 1)
			if parts.has(slot) and parts[slot].kind in STRONG:
				return true
	return false


## One post in the ground for every corner of a floor on land, however many pieces share it.
func _make_posts() -> void:
	var want := {}
	for cell in deck.floors:
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			want[corner] = true
	for corner: Vector2i in _posts.keys():
		if not want.has(corner):
			crowd.take(_posts[corner])
			_posts.erase(corner)
	for corner: Vector2i in want:
		if not _posts.has(corner):
			var looks := Crowd.looks_of(&"post")
			var luck := absi(hash(corner))
			var one: Array = looks[luck % looks.size()][0]
			var at := Transform3D(Basis(Vector3.UP, (luck / 7 % 4) * PI * 0.5), Vector3(corner.x * Deck.CELL, 0.0, corner.y * Deck.CELL))
			_posts[corner] = crowd.put(one[0], one[1], at * (one[2] as Transform3D), Color.WHITE * (0.88 + 0.03 * (luck / 31 % 5)))


## A post where walls meet or end. It hides the joins, and it is as tall as the tallest of them.
func _make_joints() -> void:
	var want := {}
	for slot in parts:
		if slot.z == Place.BOW_EDGE or slot.z == Place.LEFT_EDGE:
			var tall := 0 if TALL.has(parts[slot].kind) else 1
			for corner: Vector2i in [Vector2i(slot.x, slot.y), Vector2i(slot.x, slot.y) + (Vector2i(1, 0) if slot.z == Place.BOW_EDGE else Vector2i(0, 1))]:
				if not parts.has(Vector4i(corner.x, corner.y, Place.CORNER, slot.w)):
					var at := Vector4i(corner.x, corner.y, slot.w, 0)
					want[at] = maxi(want.get(at, 0), tall)
	for key: Vector4i in _joints.keys():
		if want.get(Vector4i(key.x, key.y, key.z, 0), -1) != key.w:
			crowd.take(_joints[key])
			_joints.erase(key)
	for at: Vector4i in want:
		var key := Vector4i(at.x, at.y, at.z, want[at])
		if not _joints.has(key):
			var one: Array = Crowd.looks_of(&"joint" if key.w else &"joint_low")[0][0]
			var luck := absi(hash(key))
			_joints[key] = crowd.put(one[0], one[1], Transform3D(Basis(Vector3.UP, (luck % 4) * PI * 0.5), Vector3(at.x * Deck.CELL, at.z * Deck.STOREY, at.y * Deck.CELL)), Color.WHITE * (0.88 + 0.03 * (luck / 31 % 5)))


# ---------------------------------------------------------------- dropping into place

## A new part comes down from a little above and rattles as it lands.
func arrive(p: Part, from := 0.26) -> void:
	_coming.append([p, 0.0, from])
	set_process(true)


## Everything in this part rattles.
func jolt(p: Part) -> void:
	_coming.append([p, 0.15, 0.0])
	set_process(true)


func _process(delta: float) -> void:
	for one: Array in _coming.duplicate():
		var p: Part = one[0]
		one[1] += delta
		var t: float = one[1]
		if parts.get(p.slot) != p or t > 0.65:
			_coming.erase(one)
			if parts.get(p.slot) == p:
				_shift(p, Transform3D.IDENTITY)
			continue
		var off := Transform3D.IDENTITY
		if t < 0.15:
			off.origin.y = (one[2] as float) * (1.0 - (t / 0.15) * (t / 0.15))
		else:
			var left := (0.65 - t) / 0.5
			off.basis = Basis.from_euler(Vector3(sin(t * 61.0), 0.0, sin(t * 47.0 + 1.0)) * 0.018 * left * left)
			off.origin.y = absf(sin((t - 0.15) * 24.0)) * 0.018 * left * left
		_shift(p, off)
	if _coming.is_empty():
		set_process(false)


func _shift(p: Part, off: Transform3D) -> void:
	var here := where(p.slot, p.turn)
	var move := here * off * here.affine_inverse()
	for one: Array in p.copies:
		crowd.move(one[0], move * (one[1] as Transform3D))


# ---------------------------------------------------------------- saving

func pack() -> Array:
	var out := []
	for slot in parts:
		var p := parts[slot]
		var d := {"kind": p.kind, "x": slot.x, "y": slot.y, "place": slot.z, "storey": slot.w, "turn": p.turn}
		if p.node is Door and (p.node as Door).open:
			d["open"] = true
		out.append(d)
	return out


## The parts in this list. They have been checked, see Saves.clean_deck().
func unpack(pieces: Array) -> void:
	for d: Dictionary in pieces:
		if is_part(StringName(d.kind)):
			var p := _put_quietly(StringName(d.kind), Vector4i(int(d.x), int(d.y), int(d.place), int(d.storey)), int(d.turn))
			if p.node is Door and d.get("open", false):
				(p.node as Door).swing(true, true)
