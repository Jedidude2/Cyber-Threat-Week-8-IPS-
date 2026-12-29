class_name Land
extends Node3D
## Everything built on land. It starts new buildings (see plot.gd), knows how high the ground is and what is in the way,
## keeps the grass from growing up through the floors, and saves it all.

signal changed

const KEPT_AS := "land"
const GROUND := 16 ## the layer for land and sea bed, without rocks or trees
const WORLD := 1
const SHIPS := 2
const UP := 0.40 ## how high a first floor sits over the highest ground under it
const DRY := 0.62 ## and at least this high over the sea
const LEAST := 0.10 ## the least room there may be between the ground and the boards
const POSTS := 1.6 ## how far down the posts reach on land
const WADE := 1.0 ## the deepest water you can start in
const JETTY := 3.0 ## the deepest water a building can grow out into
const NOWHERE := -99.0

var plots: Array[Plot] = []

var _plants: Dictionary[Vector2i, Array] = {} # what grows in each cell of the world: [crowd, which one, where it was]
var _plants_known := false
var _hidden: Dictionary[int, Array] = {} # the plants under each floor piece


## The one in the world this node is in.
static func of(near: Node) -> Land:
	return near.get_tree().get_first_node_in_group(&"land") as Land


## The deck of the raft, and of every building on land.
static func decks(near: Node) -> Array[Deck]:
	var out: Array[Deck] = []
	for d: Deck in near.get_tree().get_nodes_in_group(&"decks"):
		if not d.floors.is_empty() and not d.is_queued_for_deletion():
			out.append(d)
	return out


## Everything that stands on the raft and on every building.
static func all_things(near: Node) -> Array[Thing]:
	var out: Array[Thing] = []
	for d in decks(near):
		out.append_array(d.things())
	return out


func _ready() -> void:
	add_to_group(&"land")
	add_to_group(&"kept")


# ---------------------------------------------------------------- buildings

## Starts a building here. It has no floor yet.
func new_plot(at: Transform3D) -> Plot:
	var p := Plot.new()
	p.collision_layer = SHIPS
	p.collision_mask = 0
	p.deck = Deck.new()
	p.deck.name = "Deck"
	p.add_child(p.deck)
	p.transform = at
	add_child(p)
	plots.append(p)
	p.deck.changed.connect(_on_changed)
	return p


## The building with a floor nearest to this point, if that is no further than "within" metres.
func near(at: Vector3, within: float) -> Plot:
	var best: Plot = null
	for p in plots:
		for cell in p.deck.floors:
			var out := p.to_global(Deck.centre_of(cell)) - at
			var far := Vector2(out.x, out.z).length()
			if far < within and absf(out.y) < 5.0:
				within = far
				best = p
	return best


func _on_changed() -> void:
	_look_after_plants()
	changed.emit()
	if get_parent() is World:
		(get_parent() as World).saves.soon()


# ---------------------------------------------------------------- the ground

## How high the ground is here. NOWHERE if there is none.
func ground_at(at: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 40.0, at.z), Vector3(at.x, -14.0, at.z), GROUND))
	return (hit.position as Vector3).y if not hit.is_empty() else NOWHERE


## The lowest and the highest ground under a floor piece with its middle here.
func ground_under(at: Transform3D) -> Vector2:
	var low := 1e6
	var high := -1e6
	for x: float in [-0.7, 0.0, 0.7]:
		for z: float in [-0.7, 0.0, 0.7]:
			var h := ground_at(at * Vector3(x, 0.0, z))
			low = minf(low, h)
			high = maxf(high, h)
	return Vector2(low, high)


## The height for the first floor of a building.
static func level_for(ground: Vector2) -> float:
	return maxf(ground.y + UP, DRY)


## Why a floor piece can't go here, in plain words. Nothing means it can. "at" is the middle of its boards.
func trouble_at(at: Transform3D, first: bool, building: Plot = null) -> String:
	var ground := ground_under(at)
	if ground.x < -JETTY or (first and ground.x < -WADE):
		return "The water is too deep to start in" if first else "The water is too deep for posts"
	if ground.y > at.origin.y - LEAST:
		return "The ground is too high there"
	if at.origin.y - ground.x > POSTS and ground.x > 0.0:
		return "The ground is too steep there" if first else "The ground falls away too far there"
	return in_the_way(at, Vector3(1.36, 2.1, 1.36), Vector3(0.0, 0.97, 0.0), building)


## What stands in a box here, in plain words. "middle" is measured from "at".
func in_the_way(at: Transform3D, size: Vector3, middle: Vector3, building: Ship = null) -> String:
	var box := BoxShape3D.new()
	box.size = size
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = at * Transform3D(Basis.IDENTITY, middle)
	ask.collision_mask = WORLD | SHIPS
	if building:
		ask.exclude = [building.get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(ask, 8):
		var what := hit.collider as CollisionObject3D
		if what == null or what.collision_layer & GROUND or (what is Palm and (what as Palm).state == Palm.State.STUMP):
			continue
		if what is Plot:
			return "Another building is in the way"
		if what is Ship:
			return "The raft is in the way"
		var up: Node = what
		while up and up != self:
			var called := String(up.name).to_lower()
			for word: String in ["tree", "palm"]:
				if called.contains(word):
					return "A tree is in the way. Fell it first"
			for word: String in ["rock", "boulder", "stone"]:
				if called.contains(word):
					return "A rock is in the way"
			up = up.get_parent()
		return "Something is in the way"
	return ""


# ---------------------------------------------------------------- grass and ferns

## Nothing may grow up through a floor, so whatever is under one is hidden, and comes back when the floor goes.
func _look_after_plants() -> void:
	var have := {}
	for p in plots:
		for cell in p.deck.floors:
			var id := p.deck.floors[cell].get_instance_id()
			have[id] = true
			if not _hidden.has(id):
				_hidden[id] = _hide_plants(p.global_transform * Transform3D(Basis.IDENTITY, Deck.centre_of(cell)))
	for id: int in _hidden.keys():
		if not have.has(id):
			for one: Array in _hidden[id]:
				if is_instance_valid(one[0]):
					(one[0] as MultiMeshInstance3D).multimesh.set_instance_transform(one[1], one[2])
			_hidden.erase(id)
	_bury_stumps()


## The same for the stumps of felled palms, and for the flax, stones and sticks you could have picked up there.
func _bury_stumps() -> void:
	for one: Forage in get_tree().get_nodes_in_group(&"forage"):
		one.bury(plots.any(func(p: Plot) -> bool:
			var spot := p.to_local(one.global_position)
			return p.deck.covers(Vector3(spot.x, 0.0, spot.z), 0.3)))
	for palm: Palm in get_tree().get_nodes_in_group(&"palms"):
		if palm.state != Palm.State.STUMP and not palm.buried:
			continue
		var under := false
		for p in plots:
			var spot := p.to_local(palm.global_position)
			under = under or (palm.state == Palm.State.STUMP and p.deck.covers(Vector3(spot.x, 0.0, spot.z), 0.35))
		palm.bury(under)


func _hide_plants(at: Transform3D) -> Array:
	if not _plants_known:
		_find_plants()
	var out := []
	var cell := _plant_cell(at.origin)
	var to_floor := at.affine_inverse()
	for x in range(-1, 2):
		for y in range(-1, 2):
			for one: Array in _plants.get(cell + Vector2i(x, y), []):
				var crowd := one[0] as MultiMeshInstance3D
				if not is_instance_valid(crowd):
					continue
				var spot := to_floor * (crowd.global_transform * (one[2] as Transform3D).origin)
				if absf(spot.x) < 0.95 and absf(spot.z) < 0.95 and absf(spot.y) < 3.0:
					crowd.multimesh.set_instance_transform(one[1], Transform3D((one[2] as Transform3D).basis.scaled(Vector3.ONE * 0.0001), (one[2] as Transform3D).origin + Vector3.DOWN * 3.0))
					out.append(one)
	return out


## Goes through every crowd of plants once, so that a floor can find what is under it at once.
func _find_plants() -> void:
	_plants_known = true
	if DisplayServer.get_name() == "headless": # nothing is drawn, so nobody knows where the plants are
		return
	for crowd: MultiMeshInstance3D in get_parent().find_children("*", "MultiMeshInstance3D", true, false):
		if crowd.multimesh == null or not String(crowd.get_parent().name).begins_with("Plants"):
			continue
		crowd.multimesh = crowd.multimesh.duplicate() # or the plants would still be gone in the next game
		for i in crowd.multimesh.instance_count:
			var at := crowd.multimesh.get_instance_transform(i)
			var cell := _plant_cell(crowd.global_transform * at.origin)
			if not _plants.has(cell):
				_plants[cell] = []
			_plants[cell].append([crowd, i, at])


static func _plant_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / 2.0), floori(at.z / 2.0))


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var out := []
	for p in plots:
		if not p.deck.floors.is_empty():
			var at := p.global_position
			out.append({"x": snappedf(at.x, 0.001), "y": snappedf(at.y, 0.001), "z": snappedf(at.z, 0.001), "yaw": snappedf(p.global_rotation.y, 0.0001), "deck": p.deck.pack()})
	return {"plots": out}


func unpack(d: Dictionary) -> void:
	for p in plots:
		for who: Player in get_tree().get_nodes_in_group(&"players"):
			if who.ship == p:
				who.go_home(who.global_transform)
		p.queue_free()
	plots.clear()
	for one: Variant in Saves.list(d, "plots").slice(0, 60):
		if not one is Dictionary:
			continue
		var pieces := Saves.clean_deck(Saves.list(one, "deck"), true)
		if pieces.is_empty():
			continue
		var at := Vector3(Saves.number(one, "x", 0, -2000, 2000), Saves.number(one, "y", 0, -5, 200), Saves.number(one, "z", 0, -2000, 2000))
		var p := new_plot(Transform3D(Basis(Vector3.UP, Saves.number(one, "yaw", 0, -7, 7)), at))
		p.deck.unpack(pieces)
		if p.deck.floors.is_empty():
			plots.erase(p)
			p.queue_free()
	_look_after_plants()
