class_name Drift
extends Node3D
## The current. It brings things past the ship for as long as you play, and now and then a whole patch of them at once.
## They come from up current while the ship is at anchor, and from ahead when it travels. The current goes round the land.

@export var ship: Ship
@export var way := Vector2(0.94, -0.34) ## which way it flows, x and z
@export var speed := 1.1 ## metres a second
@export var every := 4.6 ## seconds between one thing and the next
@export var reach := 15.0 ## how far to either side of the ship things pass
@export var upstream := 68.0 ## how far off they appear, too far to notice
@export var patch_every := 150.0 ## seconds between patches

## How likely each kind is. Bigger is more often. The names are files in scenes/adrift.
const LUCK: Dictionary[StringName, int] = {
	&"plank": 30, &"can": 14, &"box": 14, &"rope": 17, &"barrel": 10, &"pallet": 6, &"lifebuoy": 5, &"crate": 4,
	&"map_bottle": 0, # never by luck. See treasure_hunt.gd
	&"tyre": 5, &"net_ball": 6, &"drum": 5, &"coconuts": 5, &"cooler": 3, &"glass_float": 3,
}

const IDLE := 45 ## seconds that something can sit still beside the ship before it sinks
const BEND := 9.0 ## from this many metres off the land the current starts to turn away from it

var flow := Vector2.ZERO
var all: Array[Flotsam] = []

var _until_next := 0.0
var _until_patch := 0.0
var _patch_left := 0
var _patch_side := 0.0
var _until_tidy := 0.0


static func of(node: Node) -> Drift:
	return node.get_tree().get_first_node_in_group(&"drift") as Drift


func _enter_tree() -> void:
	add_to_group(&"drift")
	flow = way.normalized() * speed


func _ready() -> void:
	_until_patch = patch_every * 0.6
	_begin()
	ship.moved_far.connect(func() -> void: # the raft is back where it was saved, so what drifted by has to be there too
		all = all.filter(func(f: Flotsam) -> bool: return is_instance_valid(f))
		for f in all:
			if f.state == Flotsam.State.ADRIFT and not f.is_bag(): # what lies in a net came along
				f.queue_free()
		all = all.filter(func(f: Flotsam) -> bool: return not f.is_queued_for_deletion())
		_begin())


func _begin() -> void:
	# The first throw should be an easy one, so start with a few things close by and more on the way.
	for spot: Array in [[&"plank", -5.0, 5.5], [&"can", -8.5, 4.2], [&"rope", -13.0, 6.5], [&"box", -11.0, -6.0], [&"plank", -17.0, 3.0], [&"barrel", -24.0, 5.0]]:
		_put(make(spot[0]), spot[1], spot[2])
	var along := -30.0
	while along > -upstream:
		_put(make(), along, randf_range(-reach, reach))
		along -= every * speed * randf_range(0.6, 1.4)


## Which way the current runs at one spot, in metres a second. Close to land it runs along it.
func flow_at(at: Vector2) -> Vector2:
	var out := flow
	for id in Places.ALL:
		var place: Dictionary = Places.ALL[id]
		var from := at - (place.at as Vector2)
		var far := from.length()
		var wide: float = place.wide
		if far > wide + BEND or far < 0.1:
			continue
		var away := from / far
		var near := 1.0 - smoothstep(wide + 1.0, wide + BEND, far)
		out -= (away * 2.0 * flow.dot(away) - flow) * near
		if out.length() < speed * 0.5: # dead ahead of the land and right behind it there would be no current at all
			var along := Vector2(-away.y, away.x)
			out = flow * 0.5 if flow.dot(away) > 0.0 else along * speed * (0.5 if along.dot(flow) >= 0.0 else -0.5)
		if far < wide:
			out += away * minf((wide - far) * 0.2, 0.8)
	return out


## The same as seen from the ship, which may be on the move itself.
func passing() -> Vector2:
	return flow_at(Vector2(ship.global_position.x, ship.global_position.z)) - ship.velocity


func _physics_process(delta: float) -> void:
	# What counts is how much water goes by. A ship that travels meets more, but not so many that they get in each other's way.
	_until_next -= delta * clampf(passing().length() / speed, 0.35, 2.0)
	_until_patch -= delta
	if _until_patch <= 0.0:
		_until_patch = patch_every * randf_range(0.8, 1.2)
		_patch_left = randi_range(9, 13)
		_patch_side = randf_range(-6.0, 6.0)
		_until_next = 0.0
	if _until_next <= 0.0:
		if _patch_left > 0:
			_patch_left -= 1
			_until_next = randf_range(0.7, 1.5)
			_send(make(), _patch_side + randf_range(-5.0, 5.0))
		else:
			_until_next = every * randf_range(0.5, 1.5)
			_send(make(), randf_range(-reach, reach))
	_until_tidy -= delta
	if _until_tidy <= 0.0:
		_until_tidy = 1.0
		_tidy()


## Whatever is far behind goes, and so does what is stuck.
func _tidy() -> void:
	var on := passing().normalized()
	var here: Array[Flotsam] = []
	for f in all:
		if not is_instance_valid(f) or f.is_queued_for_deletion():
			continue
		if f.state == Flotsam.State.ADRIFT and not f.is_bag():
			var off := Vector2(f.global_position.x - ship.global_position.x, f.global_position.z - ship.global_position.z)
			if off.dot(on) > upstream or off.length() > upstream + 10.0:
				f.queue_free()
				continue
			if f.idle_for() > IDLE: # caught in a corner of the ship. It fills with water in the end, or they would pile up
				f.sink()
		here.append(f)
	all = here


## A new thing, not yet anywhere in particular. No name means pick one by luck.
func make(kind := &"") -> Flotsam:
	if kind == &"":
		var n: int = randi() % LUCK.values().reduce(func(a: int, c: int) -> int: return a + c)
		for k in LUCK:
			n -= LUCK[k]
			if n < 0:
				kind = k
				break
	var f: Flotsam = (load("res://scenes/adrift/%s.tscn" % kind) as PackedScene).instantiate()
	f.drift = self
	f.fill()
	add_child(f)
	all.append(f)
	return f


## One that was saved.
func make_from(d: Dictionary) -> Flotsam:
	var kind := StringName(d.get("kind", ""))
	if not LUCK.has(kind) and kind != &"bag":
		return null
	var f := make(kind)
	f.loot = {}
	for good: String in d.get("loot", {}):
		f.loot[StringName(good)] = d.loot[good] if good == "tools" else int(d.loot[good])
	f.global_position = Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	f.settle()
	return f


## Something that comes off the ship and floats away.
func drop(kind: StringName, at: Vector3, holding := {}) -> Flotsam:
	var f := make(kind)
	if not holding.is_empty():
		f.loot = holding
	f.global_position = at
	f.settle()
	f.let_go() # from the height it was dropped at
	return f


## A bag with someone's things in it. It ends up right where they were, unless that is on the ship or under it.
func drop_bag(at: Vector3, holding: Dictionary) -> Flotsam:
	return drop(&"bag", clear_of_ship(at), holding)


## This spot, or the nearest open water beside the ship if it is on the ship or under it.
func clear_of_ship(at: Vector3) -> Vector3:
	var p := ship.to_local(at)
	if not ship.deck.covers(p, 0.5):
		return at
	var spot := p
	var nearest := INF
	for cell in ship.deck.free_cells():
		var c := Deck.centre_of(cell)
		var far := Vector2(c.x - p.x, c.z - p.z).length()
		if far < nearest and not ship.deck.open_sides(cell).is_empty(): # not a hole in the middle of the deck
			nearest = far
			spot = c
	var out := ship.to_global(spot)
	return Vector3(out.x, Sea.height_at(out.x, out.z), out.z)


## Everything adrift within this distance of a point, measured flat.
func near(point: Vector3, radius: float) -> Array[Flotsam]:
	var out: Array[Flotsam] = []
	for f in all:
		if is_instance_valid(f) and f.state == Flotsam.State.ADRIFT:
			var d := f.global_position - point
			if d.x * d.x + d.z * d.z < radius * radius:
				out.append(f)
	return out


func bags() -> Array[Flotsam]:
	var out: Array[Flotsam] = []
	for f in all:
		if is_instance_valid(f) and f.is_bag() and f.state != Flotsam.State.TAKEN:
			out.append(f)
	return out


## Keeps a floating thing from drifting through the ship. It stops at the side, then slides along it and round the corner.
func keep_off(at: Vector3, wide: float, delta: float) -> Vector3:
	var deck := ship.deck
	var p := ship.global_transform.affine_inverse() * at
	if absf(p.x - deck.middle.x) > deck.half.x + 1.0 or absf(p.z - deck.middle.y) > deck.half.y + 1.0:
		return at
	var cell := Deck.cell_at(p)
	var reach := Deck.CELL * 0.5 + wide
	var going := ship.velocity_at(at)
	var most := (2.0 + Vector2(going.x, going.z).length() * 1.5) * delta
	var push := Vector2.ZERO # out of the way of each piece it touches, by whichever side is nearest
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			var c := cell + Vector2i(x, y)
			if not deck.is_solid(c):
				continue
			var from := Vector2(p.x, p.z) - (Vector2(c) + Vector2(0.5, 0.5)) * Deck.CELL
			var over := Vector2(reach - absf(from.x), reach - absf(from.y))
			if over.x <= 0.0 or over.y <= 0.0:
				continue
			var way := Vector2i(1 if from.x > 0.0 else -1, 1 if from.y > 0.0 else -1)
			var open_x := not deck.is_solid(c + Vector2i(way.x, 0))
			var open_y := not deck.is_solid(c + Vector2i(0, way.y))
			if open_x and (over.x <= over.y or not open_y):
				push.x = clampf(over.x * way.x, -most, most)
			elif open_y:
				push.y = clampf(over.y * way.y, -most, most)
	var flow_here := ship.global_basis.inverse() * Vector3(flow.x - going.x, 0.0, flow.y - going.z)
	if push == Vector2.ZERO:
		if not deck.is_solid(cell):
			return at
		p += flow_here.normalized() * most # right underneath a big ship, so on with it until it comes out the other side
	else:
		p.x += push.x
		p.z += push.y
		# In a corner it stays. Along a side it slides, and if it faces the current square on it makes for the nearer end.
		if push.x == 0.0:
			p.x += (flow_here.x if absf(flow_here.x) > 0.25 else signf(p.x - deck.middle.x + 0.001) * 0.35) * delta
		elif push.y == 0.0:
			p.z += (flow_here.z if absf(flow_here.z) > 0.25 else signf(p.z - deck.middle.y + 0.001) * 0.35) * delta
	var back := ship.global_transform * p
	return Vector3(back.x, at.y, back.z)


## Puts something so far along the current from the ship (minus is upstream) and so far to the side.
func _put(f: Flotsam, along: float, side: float) -> void:
	var d := way.normalized()
	_lay(f, Vector2(ship.global_position.x, ship.global_position.z) + d * along + Vector2(-d.y, d.x) * side)


## Puts something far off, where the water that will come past the ship is now. "side" is by how much it will miss the ship.
func _send(f: Flotsam, side: float) -> void:
	var here := Vector2(ship.global_position.x, ship.global_position.z)
	var on := passing()
	if ship.velocity.length() > 0.7:
		on = on.normalized() if on.length() > 0.1 else way.normalized()
		_lay(f, here - on * upstream + Vector2(-on.y, on.x) * side)
		return
	on = on.normalized()
	var at := here + Vector2(-on.y, on.x) * side
	for i in 34: # back along the current, and round the land if there is any
		at -= flow_at(at).normalized() * upstream / 34.0
	_lay(f, at)


func _lay(f: Flotsam, at: Vector2) -> void:
	for id in Places.ALL: # never on land
		var from := at - (Places.ALL[id].at as Vector2)
		if from.length() < float(Places.ALL[id].wide) + 2.0:
			at = Places.ALL[id].at + from.normalized() * (float(Places.ALL[id].wide) + 2.0)
	f.global_position = Vector3(at.x, 0.0, at.y)
	f.settle()


func pack() -> Array:
	var out := []
	for f in all:
		if is_instance_valid(f) and f.is_bag() and not f.is_queued_for_deletion(): # one on its way into your hands counts too
			out.append(f.pack())
	return out
