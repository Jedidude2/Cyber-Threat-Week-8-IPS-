class_name TownPlace
extends Node3D
## Container Town itself: a grounded container ship with a market along its side. What stands where comes from
## tools/make_town.py. This knows the marked spots, the ways people walk, the doors, and what has been added since you came.
##
## Everybody else finds it in the group "town_place".

signal new_here(what: StringName) ## something that was just added is showing for the first time

const DARK := Vector2(18.6, 5.2) ## the hold is open from the first of these hours to the second

@export var way_names: PackedStringArray = PackedStringArray()
@export var way_points: PackedVector3Array = PackedVector3Array()
@export var way_links: PackedInt32Array = PackedInt32Array() ## two numbers for each stretch of the way
@export var floors: Array[Rect2] = [] ## the pontoons of the market, x and z
@export var long := Vector2(-115.0, 122.0) ## the ship, from its stern to its bow
@export var half_wide := 16.0

var _ways := AStar3D.new()
var _until_look := 0.0
var _shown := -1 # which of the things that grow are on show, as one number

@onready var spots: Node3D = $Spots
@onready var grows: Node3D = $Grows
@onready var under: Node3D = $Under ## coral and what lies on the sand


static func of(node: Node) -> TownPlace:
	return node.get_tree().get_first_node_in_group(&"town_place") as TownPlace


func _enter_tree() -> void:
	add_to_group(&"town_place")


func _ready() -> void:
	for i in way_points.size():
		_ways.add_point(i, way_points[i])
	for i in range(0, way_links.size(), 2):
		_ways.connect_points(way_links[i], way_links[i + 1])
	var town := Town.of(self)
	if town:
		town.grew.connect(_on_grew)
	show_what_has_grown.call_deferred()


## Coral and what lies on the sand are drawn while one of you is in the water or out on the reef, and not for people in the market.
func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 0.25
	var town := Town.of(self)
	if town and town.grown.hash() != _shown: # a saved game was put back
		show_what_has_grown()
	under.visible = get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool:
			var eyes := p.camera.global_position
			var far := how_far(eyes)
			return far < 160.0 and (far > 2.5 or eyes.y < Sea.height_at(eyes.x, eyes.z) + 0.5))


## Where a marked spot is, looking along its -z. The middle of the town if there is no such spot.
func spot(title: String) -> Transform3D:
	var m := spots.get_node_or_null(NodePath(title)) as Node3D
	return m.global_transform if m else global_transform


func has_spot(title: String) -> bool:
	return spots.has_node(NodePath(title))


## The marks whose names start with this.
func spots_named(start: String) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for m: Marker3D in spots.get_children():
		if m.name.begins_with(start):
			out.append(m)
	return out


## Aboard the ship, on its pontoons, or within a step of them. Not on a raft that lies at a berth.
func is_in_town(at: Vector3) -> bool:
	var p := to_local(at)
	if p.y < -4.0 or p.x < long.x or p.x > long.y:
		return false
	if absf(p.z) < half_wide:
		return true
	for r in floors:
		if r.grow(0.6).has_point(Vector2(p.x, p.z)):
			return true
	return false


## How far from the ship and its market, in metres, level. Nothing inside it.
func how_far(at: Vector3) -> float:
	var p := to_local(at)
	var least := Vector2(maxf(maxf(long.x - p.x, p.x - long.y), 0.0), maxf(absf(p.z) - half_wide, 0.0)).length()
	for r in floors:
		least = minf(least, Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length())
	return least


## Points to walk along from one place in the town to another. The last is where you want to be.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = []
	if way_points.is_empty():
		return [to]
	var a := to_local(from)
	var b := to_local(to)
	for p in _ways.get_point_path(_nearest(a), _nearest(b)):
		out.append(to_global(p))
	out.append(to)
	return out


## The nearest point on the same floor, or simply the nearest.
func _nearest(at: Vector3) -> int:
	var best := 0
	var least := INF
	for i in way_points.size():
		var d := way_points[i] - at
		var far := d.length() + absf(d.y) * 6.0
		if far < least:
			least = far
			best = i
	return best


func hold_is_open() -> bool:
	return Weather.hour >= DARK.x or Weather.hour < DARK.y


# ---------------------------------------------------------------- what grows

func node_of(what: StringName) -> Node3D:
	return grows.get_node_or_null(NodePath(String(what).to_pascal_case())) as Node3D


func show_what_has_grown() -> void:
	var town := Town.of(self)
	for n: Node3D in grows.get_children():
		_set_there(n, town != null and town.grown.has(StringName(String(n.name).to_snake_case())))
	_shown = town.grown.hash() if town else -1


func _set_there(n: Node3D, there: bool) -> void:
	n.visible = there
	n.process_mode = Node.PROCESS_MODE_INHERIT if there else Node.PROCESS_MODE_DISABLED
	for body in n.find_children("*", "CollisionObject3D", true, false):
		for s in body.find_children("*", "CollisionShape3D", true, false):
			(s as CollisionShape3D).set_deferred(&"disabled", not there)


func _on_grew(what: StringName) -> void:
	var n := node_of(what)
	_shown = Town.of(self).grown.hash()
	if n:
		_set_there(n, true)
		new_here.emit(what)
