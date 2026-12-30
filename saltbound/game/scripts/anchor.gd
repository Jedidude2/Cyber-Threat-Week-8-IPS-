class_name Anchor
extends Node3D
## The raft's anchor, and the winch that hauls it up. The winch hangs on the outside of an open side of the raft, so it is
## never in the way of building. It moves along by itself when someone builds there or the piece it hangs on is lost.
##
## It also keeps the raft from ever getting away: with nobody aboard, or with nobody steering close to land, it goes down
## by itself. And it saves where the raft is.

signal lifted
signal dropped

enum State { DOWN, RISING, UP, FALLING }

const KEPT_AS := "raft"
const HAUL := 2.6 ## seconds to haul it up from the surface
const PER_METRE := 0.11 ## and for each metre of water under it
const SPILL := 7.0 ## metres of rope a second when it goes down
const ALONG := 0.42 ## metres from the middle of the side, clear of an edge guard
const ALONE := 3.0 ## seconds with nobody aboard before it goes down by itself
const FORGOTTEN := 40.0 ## seconds without anyone steering, when land is near
const ROLLER := Vector3(0.0, 0.485, -0.318) ## where the rope leaves the winch
const HANGS := 0.24 ## metres of rope that are always out

@export var ship: Ship

var state := State.DOWN

var _cell := Vector2i.ZERO
var _side := 1
var _spot := Vector3.ZERO # where it lies, or where it is on its way
var _from := Vector3.ZERO
var _done := 0.0 # how much of the rope is in, 0 to 1
var _takes := 4.0
var _fall := 0.0
var _hauler: Player = null
var _alone := 0.0
var _turned := 0.0
var _wet := false
var _until_sound := 0.0
var _until_look := 0.0

@onready var winch: Node3D = $Winch
@onready var drum: Node3D = $Winch/Drum
@onready var iron: Node3D = $Iron
@onready var line: RopeLine = $Line


func _ready() -> void:
	add_to_group(&"kept")
	process_priority = 13
	iron.top_level = true
	iron.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	line.top_level = true
	ship.deck.changed.connect(_find_a_side, CONNECT_DEFERRED) # a deck that is being swapped has no pieces for a moment
	ship.moved_far.connect(_lie_here)
	_find_a_side()
	_lie_here.call_deferred() # the land has to be there first


# ---------------------------------------------------------------- where the winch hangs

## Stays where it is if it can. Otherwise the nearest side with water beside it.
func _find_a_side() -> void:
	if _good(_cell, _side):
		_hang()
		return
	var best := INF
	var here := winch.position
	for cell in ship.deck.floors:
		for side in 4:
			if _good(cell, side):
				var far := here.distance_squared_to(_place(cell, side).origin)
				if far < best:
					best = far
					_cell = cell
					_side = side
	_hang()


func _good(cell: Vector2i, side: int) -> bool:
	var deck := ship.deck
	var next := cell + Deck.SIDES[side]
	if not deck.is_solid(cell) or deck.floors.has(next):
		return false
	if deck.open_sides(next).is_empty(): # only a hole in the deck
		return false
	var thing := deck.floors[cell].thing
	return thing == null or thing.kind != &"tiller" or thing.turn != side


func _place(cell: Vector2i, side: int) -> Transform3D:
	var turned := Basis(Vector3.UP, -side * PI / 2.0)
	return Transform3D(turned, Deck.centre_of(cell) + turned * Vector3(ALONG, 0.0, -Deck.CELL * 0.5))


func _hang() -> void:
	winch.transform = _place(_cell, _side)
	winch.reset_physics_interpolation()


## The end of the rope when all of it is in.
func _hanging() -> Vector3:
	return winch.global_transform * (ROLLER + Vector3.DOWN * HANGS)


# ---------------------------------------------------------------- using it

func prompt(who: Player) -> String:
	match state:
		State.DOWN: return "Hold to haul up the anchor" if who.ship == ship else "Climb aboard to haul up the anchor"
		State.UP: return "Let the anchor go"
	return ""


func use(who: Player) -> void:
	if state == State.UP:
		who.sounds.play("tug", -14.0)
		let_go_anchor()
	elif state == State.DOWN:
		var away := _missing(who)
		if away != "":
			who.say(away, 4.0)
			return
		_hauler = who
		state = State.RISING
		_done = 0.0
		_from = _spot
		_takes = HAUL + PER_METRE * maxf(_hanging().y - _spot.y, 0.0)
		_until_sound = 0.0
		_wet = true
		who.take_hold(self)


## Who has to come aboard first, in words. Nothing if everyone is.
func _missing(who: Player) -> String:
	if who.ship != ship:
		return "Climb aboard first"
	var all := get_tree().get_nodes_in_group(&"players")
	for p: Player in all:
		if p.ship != ship:
			p.say("The anchor is about to come up. Get aboard", 4.0)
			return "Player %d is not aboard" % (p.number + 1)
	return ""


## Lets it go. It runs out and the raft stays about here.
func let_go_anchor(words := "") -> void:
	if state == State.DOWN or state == State.FALLING:
		return
	_stop_hauling()
	state = State.FALLING
	_fall = 1.5
	_spot = iron.global_position
	_wet = _spot.y < Sea.height_at(_spot.x, _spot.z)
	WorldSounds.play_at(&"anchor_down", winch.global_position, -7.0)
	if words != "":
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			p.say(words, 6.0)


## It is up and out of the way at once, for a raft that is made fast at a berth. See mooring.gd.
func stow() -> void:
	_stop_hauling()
	state = State.UP
	_alone = 0.0


func _stop_hauling() -> void:
	if is_instance_valid(_hauler): # the second player can leave the game at any moment
		_hauler.let_go()
	_hauler = null


# ---------------------------------------------------------------- what someone who has hold of it does, see Player.take_hold

func walk(_who: Player, _push: Vector2) -> Vector2:
	return Vector2.ZERO


func words(who: Player) -> String:
	return "[%s]  keep hauling" % who.controls.button_name(&"interact")


## The right hand is on the crank and the left on the post.
func pose(who: Player) -> Array[Transform3D]:
	var eyes := who.camera.global_transform.affine_inverse()
	var here := winch.get_global_transform_interpolated()
	var crank := here * drum.transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.385, 0.250, 0.0))
	var post := here * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.235, 0.46, -0.085))
	return [eyes * crank, eyes * post]


func grips() -> Array[StringName]:
	return [&"hold", &"thick"]


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	match state:
		State.RISING: _rise(delta)
		State.FALLING: _run_out(delta)
		State.UP: _watch(delta)


func _rise(delta: float) -> void:
	var fine := is_instance_valid(_hauler) and _hauler.holding_on == self and _hauler.controls.held(&"interact")
	if fine:
		_until_look -= delta
		if _until_look <= 0.0:
			_until_look = 0.25
			var away := _missing(_hauler)
			if away != "":
				_hauler.say(away, 4.0)
				fine = false
	if not fine:
		_stop_hauling()
		state = State.FALLING
		_fall = 2.0
		_spot = iron.global_position
		return
	_done = minf(_done + delta / _takes, 1.0)
	_turned += delta * 5.2
	_until_sound -= delta
	if _until_sound <= 0.0:
		_until_sound = 1.15
		WorldSounds.play_at(&"anchor_up", winch.global_position, -9.0)
		_hauler.controls.rumble(0.15, 0.1, 0.1)
		var at := _where_wet()
		Bits.splash(self, at, 0.25)
	_spot = _on_its_way()
	if _wet and _spot.y > Sea.height_at(_spot.x, _spot.z):
		_wet = false
		Bits.splash(self, _spot, 0.9)
		WorldSounds.play_at(&"splash_small", _spot, -12.0)
	if _done >= 1.0:
		state = State.UP
		_alone = 0.0
		_stop_hauling()
		if not ship.moored:
			ship.set_free()
		lifted.emit()


## Up from the bottom and in under the winch.
func _on_its_way() -> Vector3:
	var to := _hanging()
	var level := smoothstep(0.0, 0.7, _done)
	return Vector3(lerpf(_from.x, to.x, level), lerpf(_from.y, to.y, _done), lerpf(_from.z, to.z, level))


## Where the rope comes out of the water.
func _where_wet() -> Vector3:
	var top := winch.global_transform * ROLLER
	return Vector3(top.x, Sea.height_at(top.x, top.z), top.z)


func _run_out(delta: float) -> void:
	_fall = minf(_fall + 14.0 * delta, SPILL)
	_turned -= _fall * delta * 9.0
	var under := _hanging()
	_spot = Vector3(lerpf(_spot.x, under.x, 4.0 * delta), _spot.y - _fall * delta, lerpf(_spot.z, under.z, 4.0 * delta))
	if not _wet and _spot.y < Sea.height_at(_spot.x, _spot.z):
		_wet = true
		Bits.splash(self, Vector3(_spot.x, Sea.height_at(_spot.x, _spot.z), _spot.z), 1.6)
		WorldSounds.play_at(&"splash_big", _spot, -9.0)
	var bottom := _ground_under(_spot)
	if _spot.y <= bottom:
		_spot.y = bottom
		state = State.DOWN
		if not ship.anchored:
			ship.hold_here()
			dropped.emit()


func _ground_under(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 1.5, at.z), Vector3(at.x, -40.0, at.z), 1 | Player.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit.position.y if not hit.is_empty() else -11.0) + 0.62


## It hangs there. See that the raft can't be lost.
func _watch(delta: float) -> void:
	if ship.moored: # two ropes hold it
		return
	var aboard := false
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		aboard = aboard or p.ship == ship
	_alone = 0.0 if aboard else _alone + delta
	if _alone > ALONE:
		let_go_anchor("Nobody was aboard, so the anchor went down")
	elif ship.since_steered > FORGOTTEN and ship.speed() > 0.05 and ship.aground < 0.3:
		var at := ship.global_position
		if Places.close_to_any(at.x, at.z, ship.deck.half.length() + 10.0):
			let_go_anchor("Land is close and nobody is steering, so the anchor went down")


# ---------------------------------------------------------------- how it looks

func _process(_delta: float) -> void:
	var here := winch.get_global_transform_interpolated()
	drum.rotation.x = _turned
	var top := here * ROLLER
	var at := _spot
	if state == State.UP:
		at = top + Vector3.DOWN * HANGS
	elif state == State.RISING:
		at = _on_its_way()
	var hangs := state == State.UP or state == State.RISING or at.y > -0.4
	var way := here.basis.orthonormalized()
	if not hangs or state == State.DOWN: # lying on its side on the bottom
		way = Basis(Vector3.UP, _spot.x * 0.7) * Basis(Vector3.BACK, 0.9) if state == State.DOWN else way
	iron.global_transform = Transform3D(way, at)
	line.draw(top, at, minf(at.distance_to(top) * 0.02, 0.25))


# ---------------------------------------------------------------- saving. It saves the raft's place as well

## The raft has been put somewhere, so the anchor lies there too.
func _lie_here() -> void:
	if state == State.UP:
		return
	var at := _hanging()
	_spot = Vector3(at.x, _ground_under(at), at.z)


func pack() -> Dictionary:
	var at := ship.place()
	return {"x": snappedf(at.x, 0.01), "z": snappedf(at.y, 0.01), "turn": snappedf(at.z, 0.001), "up": state == State.UP, "cell_x": _cell.x, "cell_y": _cell.y, "side": _side}


## An older save knows nothing about this. That raft is anchored where every raft starts.
func unpack(d: Dictionary) -> void:
	_cell = Vector2i(roundi(Saves.number(d, "cell_x", 0, -20, 20)), roundi(Saves.number(d, "cell_y", 0, -20, 20)))
	_side = posmod(roundi(Saves.number(d, "side", 1, 0, 3)), 4)
	_find_a_side()
	var up := Saves.yes(d, "up")
	_stop_hauling()
	state = State.UP if up else State.DOWN
	ship.anchored = not up
	ship.put_at(Vector2(Saves.number(d, "x", 0.0, -900.0, 900.0), Saves.number(d, "z", 0.0, -900.0, 900.0)), Saves.number(d, "turn", 0.0, -4.0, 4.0))
