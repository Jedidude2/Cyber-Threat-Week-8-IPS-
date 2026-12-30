class_name Mooring
extends Node3D
## The berths of Container Town, and the two ropes that hold your raft there. Come within a rope's throw of the quay and
## hold the button at the cleat on your raft, or at a bollard ashore: the raft is hauled in and lies there as if at anchor.
##
## A raft may be any shape. It ends up along the quay with its bow towards the open sea, so that nobody has to turn it round to leave.
## Get it from anywhere with  Mooring.of(node)

signal tied_up(where: StringName) ## &"Berth" or &"OwnBerth"
signal cast_off

enum State { FREE, COMING, TIED }

const KEPT_AS := "mooring"
const TAKES := 0.9 ## seconds to make fast, and to let go
const REACHES := 34.0 ## metres of water that the rope is thrown across
const ASIDE := 14.0 ## and how far past either end of a berth the raft may be
const CLOSE := 9.0 ## from here on it needs no throw
const SPARE := 6.0 ## metres more once the rope lies ready, so that a raft that drifts off doesn't lose it at once
const TOO_FAST := 3.4 ## metres a second
const HEAVE := 0.95 ## metres a second that the raft is pulled in with
const HAUL := 1.7 ## and the most when it comes from far out, with somebody ashore helping
const THROW := 0.7 ## seconds that the rope is in the air
const GAP := 0.14 ## metres of water left between the raft and the quay
const TOO_FAR := 4.8 ## metres from you to what you hold, a bit more than you can reach

## For each berth: where its edge runs from and to, in the town's own x, and how far out it is.
@export var names: Array[StringName] = [&"Berth", &"OwnBerth"]
@export var edges: Array[Vector3] = [Vector3(-62, -46, 29.25), Vector3(-34, -20, 27.25)]
@export var bollards: Array[Vector3] = [] ## all of them, in the town's own frame, at the height where a rope goes round

var state := State.FREE
var at: StringName = &"" ## the berth it lies at, or is being pulled into
var how_far := 0.0 ## how long somebody has held the button, 0 to 1

var _who: Player = null
var _held: Node3D = null
var _from := Vector3.ZERO # x, z and which way it pointed when the rope caught
var _to := Vector3.ZERO
var _clock := 0.0
var _lasts := 1.0
var _until_look := 0.0
var _edge := Vector2i.ZERO # the piece of the deck the cleat is on, and which side of it
var _side := 0
var _ends: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # the corners of the raft that the ropes are tied to, on the raft
var _posts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # and the bollards
var _flies := 0.0 # seconds until the thrown ropes have both landed ashore
var _blocked := false # something lies in the water between the raft and the berth
var _probe := PhysicsTestMotionParameters3D.new()
var _knock := PhysicsTestMotionResult3D.new()

@onready var town: Node3D = get_parent()
@onready var cleat: Node3D = $Cleat
@onready var lines: Array[RopeLine] = [$LineOne, $LineTwo]
@onready var world: World = _the_world()


static func of(node: Node) -> Mooring:
	return node.get_tree().get_first_node_in_group(&"mooring") as Mooring


func _the_world() -> World:
	var n: Node = self
	while n and not n is World:
		n = n.get_parent()
	return n as World


func _enter_tree() -> void:
	add_to_group(&"mooring")
	add_to_group(&"kept")


func _ready() -> void:
	process_physics_priority = -95 # after the raft has moved, and before the people
	cleat.top_level = true
	for line in lines:
		line.top_level = true
		line.hide()
	_show_cleat(false)


func is_tied() -> bool:
	return state != State.FREE


## Does it lie at the berth that belongs to the crew? Nobody steals there.
func is_at_home() -> bool:
	return state == State.TIED and at == &"OwnBerth"


# ---------------------------------------------------------------- where the raft is

func _ship() -> Ship:
	return world.ship


## The four corners of the raft and its middle, in the town's frame: x, z of the middle, and half its width and length there.
func _box_at(yaw: float) -> Vector2:
	var turned := absf(cos(yaw - town.global_rotation.y))
	return _ship().deck.half if turned > 0.7 else Vector2(_ship().deck.half.y, _ship().deck.half.x)


func _middle_now() -> Vector3:
	var ship := _ship()
	return town.to_local(ship.to_global(Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y)))


## Which way the raft points at this berth: along the quay to the left, seen from the sea, where the way home is. One that is too
## long for that lies across, with its bow out.
func _points(which: int) -> float:
	var half := _ship().deck.half
	var fits := half.y * 2.0 <= edges[which].y - edges[which].x or half.y <= half.x
	return wrapf(town.global_rotation.y + (PI / 2.0 if fits else PI), -PI, PI)


## Which berth the raft is in front of, near enough to throw a rope, or -1.
func berth_in_reach() -> int:
	var ship := _ship()
	var mid := _middle_now()
	var half := ship.deck.half.length()
	var spare := SPARE if cleat.visible else 0.0
	var best := -1
	var least := INF
	for i in edges.size():
		if names[i] == &"OwnBerth" and not Town.of(self).berth:
			continue
		var e := edges[i]
		var out := mid.z - half - e.z
		if mid.x < e.x - ASIDE - spare or mid.x > e.y + ASIDE + spare or mid.z < e.z - 1.0 or out > REACHES + spare:
			continue
		var past := maxf(maxf(e.x - mid.x, mid.x - e.y), 0.0) # beyond the end of the berth
		if past > 3.0 and out < half * 0.5: # too close in to be hauled along the quay
			continue
		if maxf(out, 0.0) + past < least:
			least = maxf(out, 0.0) + past
			best = i
	return best


## Would the raft run into something on its way in? A boat may lie there, or a buoy.
func _is_blocked(which: int) -> bool:
	var ship := _ship()
	if which < 0 or water_between(which) < CLOSE:
		return false
	var now := Vector3(ship.global_position.x, ship.global_position.z, ship.global_rotation.y)
	var there := _lies_at(which, now)
	var way := Vector3(there.x - now.x, 0.0, there.y - now.y)
	_probe.from = ship.global_transform
	_probe.motion = way.limit_length(maxf(way.length() - 1.5, 0.0))
	return PhysicsServer3D.body_test_motion(ship.get_rid(), _probe, _knock) and _knock.get_collision_normal().y < 0.65


## Metres of water between the raft and the quay.
func water_between(which: int) -> float:
	return maxf(_middle_now().z - _box_at(_ship().global_rotation.y).y - edges[which].z, 0.0)


# ---------------------------------------------------------------- tying up

func prompt(who: Player) -> String:
	if state == State.COMING:
		return ""
	if state == State.TIED:
		return "Hold to cast off"
	var which := berth_in_reach()
	if which < 0:
		return "Bring your raft closer to tie it up"
	if _ship().speed() >= TOO_FAST and who != null:
		return "Too fast to tie up"
	if _blocked:
		return "Something lies in the way. Bring your raft round it"
	return "Hold to tie up" if water_between(which) < CLOSE else "Hold to throw a line ashore"


func usable(_player: Player) -> bool:
	return state != State.COMING


func start(who: Player, by: Node3D) -> void:
	if state == State.COMING:
		return
	if state == State.FREE and (berth_in_reach() < 0 or _blocked or _ship().speed() >= TOO_FAST):
		who.sounds.play("cant", -14.0)
		return
	if state == State.TIED:
		var away := _left_behind(who)
		if away:
			who.say("Player %d is still ashore" % (away.number + 1), 4.0)
			away.say("The raft is about to leave. Get aboard", 4.0)
			return
	_who = who
	_held = by
	how_far = 0.0
	WorldSounds.play_at(&"rope_tie" if state == State.FREE else &"rope_slip", by.global_position, -8.0)


func _left_behind(who: Player) -> Player:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p != who and p.ship != _ship() and p.global_position.distance_to(_ship().global_position) > _ship().deck.half.length() + 6.0:
			return p
	return null


func _hold_on(delta: float) -> void:
	if _who == null:
		return
	if not is_instance_valid(_who) or not _who.controls.held(&"interact") or _who.head.global_position.distance_to(_held.global_position) > TOO_FAR:
		_who = null
		how_far = 0.0
		return
	how_far += delta / TAKES
	if how_far >= 1.0:
		var who := _who
		_who = null
		how_far = 0.0
		Feel.play(who, &"clunk", 0.7)
		if state == State.TIED:
			let_go()
		else:
			tie_up(berth_in_reach())


## Makes the raft fast and starts to pull it in.
func tie_up(which: int) -> void:
	if which < 0:
		return
	var ship := _ship()
	at = names[which]
	state = State.COMING
	_from = ship.place() if not ship.anchored else Vector3(ship.global_position.x, ship.global_position.z, ship.global_rotation.y)
	_to = _lies_at(which, _from)
	var way := Vector2(_to.x - _from.x, _to.y - _from.y).length()
	_lasts = maxf(way / lerpf(HEAVE, HAUL, clampf((way - CLOSE) / 12.0, 0.0, 1.0)), 1.6) + absf(angle_difference(_from.z, _to.z)) * 1.6
	_clock = 0.0
	_flies = THROW * 1.4 if water_between(which) > CLOSE else 0.0
	ship.moored = true
	ship.lie_at(Vector2(_from.x, _from.y), _from.z)
	_anchor_up()
	_choose_ends(which)
	WorldSounds.play_at(&"mooring", cleat.global_position, -6.0)
	if _flies > 0.0:
		WorldSounds.play_at(&"throw", cleat.global_position + Vector3.UP, -8.0)


func _anchor_up() -> void:
	var anchor := _ship().get_node_or_null(^"Anchor") as Anchor
	if anchor:
		anchor.stow()


## Where the mast goes, and which way the raft points: x and z in the world, and its turn.
func _lies_at(which: int, now: Vector3) -> Vector3:
	var ship := _ship()
	var yaw := _points(which)
	var half := _box_at(yaw)
	var e := edges[which]
	var mid := town.to_local(Vector3(now.x, 0.0, now.y) + ship.deck_middle_turned(now.z))
	var room := (e.y - e.x) * 0.5
	var x := (e.x + e.y) * 0.5 if half.x >= room else clampf(mid.x, e.x + half.x, e.y - half.x)
	var centre := town.to_global(Vector3(x, 0.0, e.z + GAP + half.y))
	var mast := centre - ship.deck_middle_turned(yaw)
	return Vector3(mast.x, mast.z, yaw)


## While it is swung round its corners need more room than it does in the end. at: where the mast goes.
func _clear_of_the_quay(mast: Vector2, yaw: float) -> Vector2:
	var ship := _ship()
	var middle := ship.deck_middle_turned(yaw)
	var p := town.to_local(Vector3(mast.x, 0.0, mast.y) + middle)
	var turned := yaw - town.global_rotation.y
	var least := edges[names.find(at)].z + GAP + absf(cos(turned)) * ship.deck.half.y + absf(sin(turned)) * ship.deck.half.x
	if p.z >= least:
		return mast
	var out := town.to_global(Vector3(p.x, 0.0, least)) - middle
	return Vector2(out.x, out.z)


## The two corners at the quay, and a bollard for each.
func _choose_ends(which: int) -> void:
	var ship := _ship()
	var yaw := _to.z
	var half := _box_at(yaw)
	var centre := town.to_local(Vector3(_to.x, 0.0, _to.y) + ship.deck_middle_turned(yaw))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var corner := Vector3(centre.x + s * (half.x - 0.12), 0.0, centre.z - half.y + 0.12)
		var there := Transform3D(Basis(Vector3.UP, yaw), Vector3(_to.x, 0.0, _to.y))
		_ends[i] = there.affine_inverse() * town.to_global(corner) + Vector3(0.0, 0.04, 0.0)
		var best := INF
		for b in bollards:
			if absf(b.z - edges[which].z) > 3.0:
				continue
			var far := absf(b.x - (corner.x + s * 1.2))
			if far < best:
				best = far
				_posts[i] = b


func let_go() -> void:
	var ship := _ship()
	var was := at
	state = State.FREE
	at = &""
	ship.moored = false
	for line in lines:
		line.hide()
	var anchor := ship.get_node_or_null(^"Anchor") as Anchor
	if anchor == null or anchor.state == Anchor.State.UP:
		ship.set_free()
		var out := town.global_basis.z * 0.55 # a shove, so that you don't rub along the quay
		ship.velocity += Vector2(out.x, out.z)
	else:
		var here := ship.global_position
		ship.lie_at(Vector2(here.x, here.z), ship.global_rotation.y)
	WorldSounds.play_at(&"rope_slip", cleat.global_position, -8.0)
	if was != &"":
		cast_off.emit()


# ---------------------------------------------------------------- every step

func _physics_process(delta: float) -> void:
	if world == null or world.ship == null:
		return
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.4
		_look()
	_hold_on(delta)
	if state == State.COMING:
		_clock += delta
		var t := clampf((_clock - _flies) / _lasts, 0.0, 1.0)
		var s := smoothstep(0.0, 1.0, t)
		var yaw := lerp_angle(_from.z, _to.z, s)
		_ship().lie_at(_clear_of_the_quay(Vector2(_from.x, _from.y).lerp(Vector2(_to.x, _to.y), s), yaw), yaw)
		if _clock > _flies + _lasts + 1.2:
			state = State.TIED
			tied_up.emit(at)
			WorldSounds.play_at(&"rope_tie", cleat.global_position, -10.0)
	if cleat.visible:
		cleat.global_transform = _ship().global_transform * _on_the_edge()


func _process(_delta: float) -> void:
	if state == State.FREE:
		return
	var ship := world.ship.get_global_transform_interpolated()
	for i in 2:
		var a := ship * _ends[i]
		var b := town.to_global(_posts[i])
		if state == State.COMING and _clock < _flies: # one after the other, in a high curve
			var way := clampf(_clock / THROW - i * 0.4, 0.0, 1.0)
			b = a.lerp(b, way) + Vector3.UP * (sin(way * PI) * 2.6 + 0.02)
		lines[i].show()
		lines[i].draw(a, b, 0.05 + 0.10 * clampf(1.0 - a.distance_to(b) / 4.0, 0.0, 1.0))


## Is there anything to tie up to, and where on the raft does the rope lie ready?
func _look() -> void:
	var ship := _ship()
	if state == State.FREE and ship.global_position.distance_squared_to(town.global_position) > 160.0 * 160.0:
		_show_cleat(false)
		return
	var which := berth_in_reach() if state == State.FREE else -1
	_blocked = _is_blocked(which)
	var there := state != State.FREE or which >= 0
	if there:
		_find_the_edge()
	_show_cleat(there)
	if which >= 0:
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p.ship == ship and p.goals and not p.goals.has_seen(&"near_the_quay"):
				Goals.tell(p, &"near_the_quay")
				p.say("Near enough to throw a line ashore\nThe rope lies ready at the edge of the deck, on the side of the quay", 7.0)


func _show_cleat(there: bool) -> void:
	cleat.visible = there
	for s in cleat.find_children("*", "CollisionShape3D", true, false):
		(s as CollisionShape3D).disabled = not there


## The open side of the deck that is nearest to the quay, and of those the one nearest to the middle. The rope stays where it lies
## until another place is a good deal better, or it would jump about while you walk up to it.
func _find_the_edge() -> void:
	var ship := _ship()
	var best := INF
	var lay := _edge
	var lay_side := _side
	for cell in ship.deck.floors:
		if not ship.deck.is_solid(cell):
			continue
		for side in 4:
			if ship.deck.floors.has(cell + Deck.SIDES[side]):
				continue
			var there := _edge_of(cell, side).origin
			var p := town.to_local(ship.to_global(there))
			var from := p.z + Vector2(there.x - ship.deck.middle.x, there.z - ship.deck.middle.y).length() * 0.08
			var out := town.global_basis.inverse() * (ship.global_basis * (_edge_of(cell, side).basis * Vector3.FORWARD))
			from -= out.z * -0.4
			if ship.deck.floors[cell].thing: # nobody can get at it behind a still or a locker
				from += 2.5
			if cleat.visible and cell == lay and side == lay_side:
				from -= 0.8
			if from < best:
				best = from
				_edge = cell
				_side = side


func _edge_of(cell: Vector2i, side: int) -> Transform3D:
	var turned := Basis(Vector3.UP, -side * PI / 2.0)
	return Transform3D(turned, Deck.centre_of(cell) + turned * Vector3(-0.35, 0.0, -Deck.CELL * 0.5 + 0.14))


func _on_the_edge() -> Transform3D:
	return _edge_of(_edge, _side)


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"at": String(at)} if state != State.FREE else {}


## The anchor has put the raft where it was by now. Make it fast there again.
func unpack(d: Dictionary) -> void:
	var where := StringName(Saves.word(d, "at"))
	var which := names.find(where)
	if state != State.FREE:
		state = State.FREE
		at = &""
		_ship().moored = false
		for line in lines:
			line.hide()
	if which < 0 or (where == &"OwnBerth" and not Town.of(self).berth):
		return
	var ship := _ship()
	at = where
	var now := Vector3(ship.global_position.x, ship.global_position.z, ship.global_rotation.y)
	_to = _lies_at(which, now)
	ship.moored = true
	ship.anchored = true
	ship.put_at(Vector2(_to.x, _to.y), _to.z)
	_anchor_up()
	_choose_ends(which)
	state = State.TIED
	_find_the_edge()
	_show_cleat(true)
