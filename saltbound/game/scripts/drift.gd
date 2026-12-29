class_name Drift
extends Node3D
## The current. It brings things past the ship for as long as you play, and now and then a whole patch of them at once.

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
}

const IDLE := 45 ## seconds that something can sit still beside the ship before it sinks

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
	# The first throw should be an easy one, so start with a few things close by and more on the way.
	for spot: Array in [[&"plank", -5.0, 5.5], [&"can", -8.5, 4.2], [&"rope", -13.0, 6.5], [&"box", -11.0, -6.0], [&"plank", -17.0, 3.0], [&"barrel", -24.0, 5.0]]:
		_put(make(spot[0]), spot[1], spot[2])
	var along := -30.0
	while along > -upstream:
		_put(make(), along, randf_range(-reach, reach))
		along -= every * speed * randf_range(0.6, 1.4)


func _physics_process(delta: float) -> void:
	_until_next -= delta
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
			_put(make(), -upstream, _patch_side + randf_range(-5.0, 5.0))
		else:
			_until_next = every * randf_range(0.5, 1.5)
			_put(make(), -upstream, randf_range(-reach, reach))
	_until_tidy -= delta
	if _until_tidy <= 0.0:
		_until_tidy = 1.0
		var here: Array[Flotsam] = []
		for f in all:
			if not is_instance_valid(f) or f.is_queued_for_deletion():
				continue
			if f.state == Flotsam.State.ADRIFT and not f.is_bag():
				if _along(f.global_position) > upstream:
					f.queue_free()
					continue
				if f.idle_for() > IDLE: # caught in a corner of the ship. It fills with water in the end, or they would pile up
					f.sink()
			here.append(f)
		all = here


## A new thing, not yet anywhere in particular. No name means pick one by luck.
func make(kind := &"") -> Flotsam:
	if kind == &"":
		var n := randi() % 100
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
	var most := 2.0 * delta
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
	var flow_here := ship.global_basis.inverse() * Vector3(flow.x, 0.0, flow.y)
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
	var at := Vector2(ship.position.x, ship.position.z) + d * along + Vector2(-d.y, d.x) * side
	f.global_position = Vector3(at.x, 0.0, at.y)
	f.settle()


func _along(at: Vector3) -> float:
	return Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z).dot(way.normalized())


func pack() -> Array:
	var out := []
	for f in all:
		if is_instance_valid(f) and f.is_bag() and not f.is_queued_for_deletion(): # one on its way into your hands counts too
			out.append(f.pack())
	return out
