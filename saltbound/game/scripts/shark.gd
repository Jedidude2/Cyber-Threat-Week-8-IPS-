class_name Shark
extends Node3D
## The raft's own shark: an oceanic whitetip. Sailors called them sea dogs, because one would follow a ship for days.
## It turns up now and then, circles with its fin showing, then goes for the raft or for someone in the water.
##
## It remembers. Throw it a fish and it takes that instead of a bite. Feed it well and often and it stops biting, follows you and
## drives other hunters off. Hurt it and it forgets all that. What it thinks of you is kept in dangers.gd.
##
## It is not moved by the physics engine. Each step it turns towards where it wants to be and swims along its own nose.
## How often it comes and how much harm it does is all in the numbers below. Metres and seconds, the same as everything else.

signal seen ## its fin has come up
signal bit(cell: Vector2i) ## it took a bite out of this piece of the raft
signal tore_off(cell: Vector2i) ## and this one is gone
signal driven_off(by: Player) ## it has been hit often enough and wants no more
signal fed(by: Player) ## it has eaten a fish that somebody threw

enum State { AWAY, CIRCLE, LINE_UP, CHARGE, BITE, STALK, STRIKE, BACK_OFF, FEED, FOLLOW }

@export var ship: Ship

@export_group("How often it comes")
@export var first_seen := 60.0 ## how long into a new game its fin first shows
@export var first_bite := 240.0 ## and how long before it goes for the raft
@export var away_for := Vector2(100.0, 160.0) ## how long it stays away between visits, least and most
@export var scared_for := Vector2(170.0, 250.0) ## the same, after it has been driven off
@export var circles_for := Vector2(22.0, 34.0) ## how long it circles before it makes up its mind
@export var stays_for := 100.0 ## the longest it hangs about in one visit
@export var calm_raft := 12 ## with more floor pieces than this it comes more often

@export_group("How it goes for the raft")
@export var charge_speed := 4.0
@export var bite_gap := 2.6 ## between one bite and the next. FloorPiece.BITES of them bring a piece down
@export var hits_to_scare := 3 ## hits with a spear that drive it off

@export_group("How it goes for people")
@export var shows_for := 7.0 ## how long its fin has to have been up before it may bite anyone
@export var stalks_for := Vector2(5.0, 8.0) ## how long it follows a swimmer before it strikes
@export var strike_speed := 5.6
@export var bite_harm := 30.0 ## health lost to one bite, out of 100
@export var bite_rest := Vector2(8.0, 12.0) ## how long it backs off after biting someone

const FIN_TOP := 0.745 ## height of the tip of its fin above the middle of its body
const FIN_OUT := 0.35 ## how much of the fin stands out of the water when it is up
const FIN_UP := FIN_TOP - FIN_OUT ## how deep its middle is then
const MOUTH := Vector3(0.0, -0.07, -1.24) ## the middle of its bite, measured from the middle of its body
const NOSE := -1.45 ## the two ends of its spine, for touching it
const TAIL := 1.35
const REAR_UP := 0.42 ## how steeply it holds its head up to bite the raft
const DEEP_ENOUGH := 3.4 ## it keeps out of water shallower than this
const UNDER_RAFT := 2.1 ## how far down its middle has to be to pass below the raft
const OUT_OF_SIGHT := 44.0 ## it comes from this far off, and goes this far before it is gone
const RUN_UP := 10.5 ## how much open water it wants in front of it before it charges. This is the warning you get
const FULL_FOR := 75.0 ## seconds that one good fish keeps it from biting anything
const WARNING := "Something is chewing the raft. Hit it with a spear."

var state := State.AWAY
var clock := 0.0 ## seconds since this game began. A saved game puts its own number here
var hits := 0 ## times it has been speared in this visit

var _until := 0.0 # counts down to the next change of mind
var _visit := 0.0 # how long it has been here
var _shown := 0.0 # how long its fin has been up in this visit
var _said := 0 # how many times it has been explained
var _leaving := false
var _next_away := 0.0
var _circle_time := 30.0

var _at := Vector3.ZERO # where the middle of its body is
var _yaw := 0.0
var _pitch := 0.0
var _speed := 0.0
var _turn := 0.0 # radians a second
var _below := 4.0 # how far its middle is under the surface
var _sink := 0.0 # and how fast it is going down
var _way := 1.0 # which way round it circles
var _dip := 8.0 # until it next slips under for a moment
var _ground := -11.0 # height of the sea bed just ahead of it
var _out_to_sea := Vector3.FORWARD # where the water gets deep, once it has come in too far

var _prey: Player = null
var _cell := Vector2i.ZERO # the floor piece it is after
var _side := Vector2i.ZERO # and the side it will come from
var _from := Transform3D.IDENTITY
var _hold := 0.0 # 0 as it grabs hold, 1 once it has
var _reel := 0.0 # it hangs there stunned for a moment after a hit
var _fear := Vector3.ZERO # what it swims away from
var _fled := 0.0 # for how long it has been doing that

var _bait: Node3D = null
var _round_it := 0.0 # seconds that it has swum rings round a bait
var _past := 0.0 # seconds that it still goes straight on, to come at it again
var _full_until := 0.0 # by its clock
var _last_meal := -999.0
var _friendly := false
var _rival: Predator = null
var _hunch := 0.0
var _bend := 0.0

var _until_look := 0.0
var _until_splash := 0.0
var _until_sound := 0.0
var _beat := 0.0
var _gape := 0.0
var _want_gape := 0.0
var _sting := 0.0
var _jerk := 0.0
var _churn := 0.0 # how white the water round it is
var _time := 0.0

const PILOTS: Array[Vector3] = [Vector3(-0.22, -0.40, -1.10), Vector3(0.24, -0.46, -0.72), Vector3(0.05, -0.52, -0.25)]

@onready var _pilots: Array[Node] = find_children("Pilot*", "MeshInstance3D", false, false)
@onready var _body: MeshInstance3D = $Body
@onready var _wake: MeshInstance3D = $Wake
@onready var _skin := _body.material_override as ShaderMaterial
@onready var _foam := _wake.material_override as ShaderMaterial


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"sharks")


func _ready() -> void:
	process_physics_priority = 20 # after the ship and the people have moved
	hide()
	_until = first_seen - 8.0 # it takes a few seconds to swim up


# ---------------------------------------------------------------- what others can do to it

## Would something moving from one point to the other, this thick, hit it?
func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if state == State.AWAY:
		return false
	var here := global_transform
	var close := Geometry3D.get_closest_points_between_segments(from, to, here * Vector3(0, 0, NOSE), here * Vector3(0, 0, TAIL))
	var along := (here.affine_inverse() * close[1]).z
	var thick := lerpf(0.31, 0.10, clampf(absf(along + 0.3) / 1.6, 0.0, 1.0)) # thickest just behind its head
	if close[0].distance_to(close[1]) < radius + thick:
		return true
	close = Geometry3D.get_closest_points_between_segments(from, to, here * Vector3(0, 0.30, -0.15), here * Vector3(0, FIN_TOP, 0.1))
	return close[0].distance_to(close[1]) < radius + 0.05


## A spear has gone in.
func hurt(who: Player) -> void:
	if state == State.AWAY:
		return
	hits += 1
	_visit = minf(_visit, stays_for - 50.0) # now it is cross, so it will have another go
	_sting = 1.0
	_jerk = 1.0
	_full_until = 0.0
	_friendly = false
	var all := Dangers.of(self)
	if all:
		all.forget()
		all.let_go(self, _prey, false)
	Wits.cloud(self, global_transform * Vector3(0, 0.1, -0.4), true, 0.8)
	WorldSounds.play_at(&"stab_hit", global_position, -11.0)
	Bits.splash(self, _surface_point(), 1.0)
	who.struck.emit(self)
	if _leaving and state == State.BACK_OFF:
		return # it is on its way already
	if hits >= hits_to_scare:
		_back_off(who.global_position, 5.0, true, randf_range(scared_for.x, scared_for.y))
		driven_off.emit(who)
	else:
		_back_off(who.global_position, randf_range(5.0, 7.0))


## Something hit it on the nose, or gave it a fright. It lets go for now, but it will be back.
func startle() -> void:
	if state == State.AWAY or (state == State.BACK_OFF and _until > 1.0):
		return
	_sting = 0.35
	_jerk = 0.6
	_back_off(ship.global_position, 4.0)


## Bare hands on its nose. It shies off, and it does not hold that against you.
func pushed(who: Player) -> void:
	if state in [State.AWAY, State.BITE, State.FEED]:
		return
	_sting = 0.2
	_jerk = 0.5
	var all := Dangers.of(self)
	if all:
		all.let_go(self, _prey, false)
	_back_off(who.global_position, randf_range(7.0, 10.0))


## Blood in the water brings it sooner.
func smell(where: Vector3, strength: float) -> void:
	if state == State.AWAY and clock > first_seen and where.distance_to(ship.global_position) < Dangers.SMELLS_FROM:
		_until = minf(_until, lerpf(45.0, 7.0, strength))


## Sends it off at once and keeps it away this long. For when someone rests or passes out.
func leave(seconds: float) -> void:
	_go(seconds)


func pack() -> Dictionary:
	return {"clock": snappedf(clock, 0.1), "said": _said}


func unpack(d: Dictionary) -> void:
	clock = maxf(float(d.get("clock", 0.0)), 0.0)
	_said = int(d.get("said", 0))


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	clock += delta
	_until -= delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.2
		_look_about()
	if state == State.AWAY:
		if _prey and clock > first_seen:
			_until -= delta * 2.0 # splashing about in deep water brings it sooner
		if _until <= 0.0 and clock >= first_seen - 8.0:
			_arrive()
		return
	_visit += delta
	_time += delta
	_jerk = move_toward(_jerk, 0.0, delta * 3.0)
	_until_splash -= delta
	_until_sound -= delta
	_want_gape = 0.0
	if is_instance_valid(_bait) and state != State.FEED and not _leaving:
		_reel = 0.0
		state = State.FEED
	match state:
		State.FEED: _feed(delta)
		State.FOLLOW: _follow(delta)
		State.CIRCLE: _circle(delta)
		State.LINE_UP: _line_up(delta)
		State.CHARGE: _charge(delta)
		State.BITE: _bite(delta)
		State.STALK: _stalk(delta)
		State.STRIKE: _strike(delta)
		State.BACK_OFF: _swim_off(delta)
	if state != State.AWAY and _below < 0.7:
		_shown += delta
		if _shown >= 0.5 and _shown - delta < 0.5:
			seen.emit()


func _go(seconds: float) -> void:
	state = State.AWAY
	hits = 0
	_until = seconds
	_shown = 0.0
	hide()


## Comes up out of the deep, some way off, on a side where the water is deep all the way in.
func _arrive() -> void:
	var centre := _prey.global_position if _prey else _raft_middle()
	var a := randf() * TAU
	var deepest := 1e6
	for i in 16:
		var out := Vector3(cos(a), 0.0, sin(a))
		var shallow := -99.0
		for part: float in [1.0, 0.65, 0.3]:
			shallow = maxf(shallow, _ground_at(centre + out * OUT_OF_SIGHT * part))
		if shallow < deepest - 0.5:
			deepest = shallow
			_at = centre + out * OUT_OF_SIGHT
		if shallow < -6.0:
			break
		a += TAU / 16.0
	_below = 5.0
	_yaw = atan2(_at.x - centre.x, _at.z - centre.z)
	_pitch = 0.0
	_speed = 3.0
	_turn = 0.0
	_sink = 0.0
	_way = [-1.0, 1.0].pick_random()
	_visit = 0.0
	_shown = 0.0
	_leaving = false
	_start_circling(randf_range(circles_for.x, circles_for.y))
	_place()
	show()
	reset_physics_interpolation()


# ---------------------------------------------------------------- making up its mind

func _start_circling(seconds: float) -> void:
	state = State.CIRCLE
	_until = seconds
	_circle_time = maxf(seconds, 1.0)
	_dip = randf_range(9.0, 14.0)


func _circle(delta: float) -> void:
	var tight := 1.0 - clampf(_until / _circle_time, 0.0, 1.0)
	var centre := _prey.global_position if _prey else _raft_middle()
	_dip -= delta
	if _dip < -2.5:
		_dip = randf_range(9.0, 14.0)
	_go_round(centre, _ring(tight) if _prey == null else 9.0, 2.5, FIN_UP if _dip > 0.0 else 3.0, delta)
	if _friendly and _anyone_within(60.0, _at):
		state = State.FOLLOW
	elif _visit > stays_for:
		_leave_quietly()
	elif clock < _full_until:
		_until = maxf(_until, 2.0) # it has just eaten, and only looks
	elif _prey and _may_bite_people():
		state = State.STALK
		_until = randf_range(stalks_for.x, stalks_for.y)
	elif _until <= 0.0:
		if clock < first_bite:
			if first_bite - clock > 25.0:
				_leave_quietly()
		elif not _choose_piece():
			_leave_quietly()


## Swims round something, keeping to a ring. "deep" is how far under the surface.
func _go_round(centre: Vector3, ring: float, fast: float, deep: float, delta: float) -> void:
	var out := Vector2(_at.x - centre.x, _at.z - centre.z)
	var a := out.angle() + _way * 3.6 / ring
	var far := out.length()
	var near_enough := far < ring + 6.0
	_swim(centre + Vector3(cos(a), 0.0, sin(a)) * ring, fast if near_enough else 3.8, deep if near_enough else 3.0, delta)
	if _below < 0.6 and _until_sound <= 0.0:
		_until_sound = randf_range(4.0, 6.5)
		WorldSounds.play_at(&"fin", _surface_point(), -13.0)


## How wide it circles the raft. It closes in as it makes up its mind, but a big raft keeps it further out.
func _ring(tight: float) -> float:
	return maxf(lerpf(14.0, 9.0, tight), ship.deck.half.length() + 5.0)


func _leave_quietly() -> void:
	var rest := randf_range(away_for.x, away_for.y)
	if clock < first_bite: # be back, fin up, in time for the first bite
		rest = maxf(first_bite - clock - 40.0, 20.0)
	_back_off(_raft_middle(), 7.0, true, rest * _hurry())
	_speed = minf(_speed, 3.0)


## A bigger raft brings it back sooner.
func _hurry() -> float:
	return clampf(1.0 - (ship.deck.floors.size() - calm_raft) * 0.012, 0.6, 1.0)


func _may_bite_people() -> bool:
	var all := Dangers.of(self)
	return clock > first_seen and _shown > shows_for and (all == null or all.may_attack(self, _prey))


## Looks for people in deep water, and at the bottom just ahead.
func _look_about() -> void:
	_prey = null
	var nearest := 42.0
	var from := ship.global_position if state == State.AWAY else _at
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var far := p.global_position.distance_to(from)
		if p.mode == Player.Mode.SWIM and far < nearest and _ground_at(p.global_position) < -DEEP_ENOUGH and not Dangers.is_town_water(p.global_position):
			nearest = far
			_prey = p
	if _is_off_limits():
		if state == State.AWAY:
			_until = maxf(_until, 12.0)
		elif not _leaving:
			_leave_quietly()
	if state != State.AWAY:
		_bait = Bait.nearest(self, 48.0)
		var all := Dangers.of(self)
		_friendly = all != null and all.is_friend()
		_rival = null
		if _friendly:
			for h: Node in get_tree().get_nodes_in_group(&"hunters"):
				if h is Predator and (h as Predator).visible and not (h as Predator).is_leaving() and (h as Predator).global_position.distance_to(_at) < 34.0:
					_rival = h
	if state != State.AWAY: # the faster it goes, the further ahead it has to look
		_ground = _ground_at(_at)
		for part: float in [0.5, 1.0]:
			_ground = maxf(_ground, _ground_at(_at + _ahead() * (4.0 + _speed * 0.6) * part))
		if _ground > -DEEP_ENOUGH:
			_out_to_sea = _way_out()


## It does not follow the raft into the calm water of Container Town, and it gives way to an animal that has a name.
func _is_off_limits() -> bool:
	var all := Dangers.of(self)
	return Dangers.is_town_water(ship.global_position) or (all != null and is_instance_valid(all.kept_for))


## Which way the water gets deep, for when it has come in too far. It would sooner not turn right round.
func _way_out() -> Vector3:
	var best := -_ahead()
	var least := 1e6
	for i in 10:
		var a := _yaw + TAU * i / 10.0
		var out := Vector3(-sin(a), 0.0, -cos(a))
		var high := maxf(_ground_at(_at + out * 4.0), _ground_at(_at + out * 9.0)) + mini(i, 10 - i) * 0.12
		if high < least:
			least = high
			best = out
	return best


func _ground_at(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 20.0, p.z), Vector3(p.x, -12.0, p.z), Player.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return -11.0 if hit.is_empty() else (hit.position as Vector3).y


# ---------------------------------------------------------------- the raft

## Picks a floor piece and the side to come from. It likes empty ones, ones it has already chewed, and ones that are on its way.
func _choose_piece() -> bool:
	if not _anyone_within(ship.deck.half.length() + 30.0, _raft_middle()):
		return false # a raft with nobody about is left alone
	var deck := ship.deck
	var middle := _raft_middle()
	var ring := _run_up_ring()
	var best := 1e6
	for cell in deck.bitable():
		var piece := deck.floors[cell]
		var cost := (1.6 if piece.thing else 0.0) - 0.4 * piece.bites + randf() * 0.5
		for side in deck.open_sides(cell):
			var tight_squeeze := _way_in(cell, side)
			if tight_squeeze < 0:
				continue
			var a := _run_in(cell, side, middle, ring)
			var here := Vector2(_at.x - middle.x, _at.z - middle.z).angle()
			var ahead := fposmod((a - here) * _way - 0.5, TAU) # it needs a moment to swing out first
			var total := cost + ahead * ring * 0.028 + tight_squeeze * 0.8
			if total < best:
				best = total
				_cell = cell
				_side = side
	if best > 1e5:
		return false
	state = State.LINE_UP
	_until = 8.0 + ring * TAU / 3.4 # long enough to get all the way round
	return true


func _anyone_within(far: float, of: Vector3) -> bool:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(of) < far:
			return true
	return false


## Can it swim straight in to this side? -1 is no. Otherwise how many neighbours are in the way of its side fins.
func _way_in(cell: Vector2i, side: Vector2i) -> int:
	var floors := ship.deck.floors
	for i in range(1, 7):
		if floors.has(cell + side * i):
			return -1
	var across := Vector2i(side.y, side.x)
	return int(floors.has(cell + side + across)) + int(floors.has(cell + side - across))


## Where on its ring the straight run at that side begins, as an angle.
func _run_in(cell: Vector2i, side: Vector2i, middle: Vector3, ring: float) -> float:
	var edge := _edge(cell, side) - middle
	var out := _out(side)
	var e := Vector2(edge.x, edge.z)
	var o := Vector2(out.x, out.z)
	var along := e.dot(o)
	return (e + o * (-along + sqrt(maxf(along * along - e.length_squared() + ring * ring, 0.0)))).angle()


func _edge(cell: Vector2i, side: Vector2i) -> Vector3:
	return ship.global_transform * (Deck.centre_of(cell) + Vector3(side.x, 0, side.y) * Deck.CELL * 0.5)


## The ring its run at the raft starts from, further out than the one it circles on.
func _run_up_ring() -> float:
	return ship.deck.half.length() + RUN_UP


## Straight out from that side, level.
func _out(side: Vector2i) -> Vector3:
	var o := ship.global_basis * Vector3(side.x, 0, side.y)
	return Vector3(o.x, 0.0, o.z).normalized()


## Still there, and still something it can bite? A new edge guard, a bunk or another piece in the way puts it off.
func _still_wanted() -> bool:
	var floors := ship.deck.floors
	return floors.has(_cell) and not floors[_cell].guarded and not (floors[_cell].thing is Bunk) and not floors.has(_cell + _side)


## Goes round until it is straight out from the piece it wants.
func _line_up(delta: float) -> void:
	if not _still_wanted() or _until <= 0.0:
		_start_circling(5.0)
		return
	var middle := _raft_middle()
	var ring := _run_up_ring()
	_go_round(middle, ring, 3.4, FIN_UP, delta)
	var here := Vector2(_at.x - middle.x, _at.z - middle.z)
	var gap := fposmod((_run_in(_cell, _side, middle, ring) - here.angle()) * _way, TAU)
	if here.length() > ring - 2.5 and (gap * ring < 3.0 or gap > TAU - 0.25):
		state = State.CHARGE
		_until = 9.0
		_until_splash = 0.0
		_until_sound = 0.0


## Comes straight in with its fin up and the water flying. This is the warning.
func _charge(delta: float) -> void:
	if not _still_wanted() or _until <= 0.0:
		_back_off(_raft_middle(), 4.0)
		return
	var edge := _edge(_cell, _side)
	var out := _out(_side)
	var off := _at - edge
	off.y = 0.0
	var along := off.dot(out)
	var aside := (off - out * along).length()
	# Follow the line that runs straight out from the piece, looking a little way ahead along it.
	_swim(edge + out * maxf(along - 3.5, 0.0), charge_speed, FIN_UP - 0.10, delta, 2.2)
	if along < 3.4:
		_want_gape = 1.0
	if _until_splash <= 0.0:
		_until_splash = 0.20
		Bits.splash(self, _surface_point() + _ahead() * 0.5, 0.55)
	if _until_sound <= 0.0:
		_until_sound = 0.8
		WorldSounds.play_at(&"fin", _surface_point(), -9.0, 1.1)
	if along < 2.1:
		if aside < 1.3:
			_grab()
		else:
			_back_off(_raft_middle(), 3.0)


func _grab() -> void:
	state = State.BITE
	_from = global_transform
	_hold = 0.0
	_until = 0.75
	WorldSounds.play_at(&"splash_big", _surface_point(), -8.0)
	Bits.splash(self, _surface_point(), 1.6)
	_jolt_the_raft(0.3)


## Where its body is while it has hold of the piece: head up over the edge, tail down in the water, shaking.
func _bite_pose() -> Transform3D:
	var t := _time
	var shake := 0.55 + 0.9 * _jerk
	var turned := Vector3(REAR_UP + sin(t * 11.0) * 0.05 * shake, atan2(_side.x, _side.y) + sin(t * 8.3) * 0.13 * shake, sin(t * 6.7 + 1.0) * 0.20 * shake)
	var b := Basis.from_euler(turned)
	var chewed := ship.deck.floors[_cell].bites if ship.deck.floors.has(_cell) else 0
	var mouth := Deck.centre_of(_cell) + Vector3(_side.x, 0, _side.y) * (Deck.CELL * 0.5 - 0.02 - 0.12 * chewed) + Vector3(0, -0.03, 0)
	return ship.global_transform * Transform3D(b, mouth - b * MOUTH)


func _bite(delta: float) -> void:
	if not _still_wanted():
		_back_off(_raft_middle(), 4.0)
		return
	_hold = minf(_hold + delta / 0.35, 1.0)
	global_transform = _from.interpolate_with(_bite_pose(), smoothstep(0.0, 1.0, _hold))
	_remember_where()
	_speed = 3.2 # the tail keeps driving
	_want_gape = 1.0 if _until < 0.32 else 0.30
	if _until_splash <= 0.0:
		_until_splash = randf_range(0.25, 0.5)
		Bits.splash(self, _surface_point() + global_basis.z * randf_range(0.2, 1.2), 0.7)
	if _until <= 0.0:
		_until = bite_gap
		_gape = 0.1
		_jerk = 1.0
		_chomp()


func _chomp() -> void:
	var deck := ship.deck
	var piece := deck.floors[_cell]
	var edge := _edge(_cell, _side)
	if _said < 2 and piece.bites == 0:
		_said += 1
		for p in _aboard():
			p.say(WARNING, 5.0)
	WorldSounds.play_at(&"bite", edge, -7.0)
	Bits.splinters(self, edge + Vector3.UP * 0.1)
	_jolt_the_raft(0.55)
	if piece.bites + 1 < FloorPiece.BITES:
		piece.bitten(_side)
		bit.emit(_cell)
	elif deck.holds_without(_cell):
		_tear_off(piece)
	else:
		_back_off(_raft_middle(), 4.0) # someone has built on past it


## The piece goes. What stood on it is lost, but two planks float free, and whatever was in a locker waits in a bag.
func _tear_off(piece: FloorPiece) -> void:
	var drift := Drift.of(self)
	var at := piece.global_position
	if drift:
		for i in 2:
			drift.drop(&"plank", at + _out(_side) * (0.5 + 0.8 * i) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), {&"timber": 1})
		if piece.thing and not _nothing_in(piece.thing.contents()):
			drift.drop_bag(at + _out(_side) * 0.4, piece.thing.contents().duplicate())
			for p in _aboard():
				p.say("The locker is gone, but what was in it is in a bag beside the raft", 6.0)
	WorldSounds.play_at(&"break", at, -5.0)
	Bits.splinters(self, at + Vector3.UP * 0.2, 2.2)
	Bits.splash(self, _surface_point(), 2.0)
	_jolt_the_raft(1.0)
	ship.deck.remove_floor(_cell)
	tore_off.emit(_cell)
	_back_off(_raft_middle(), 6.0, true, randf_range(away_for.x, away_for.y) * _hurry())


func _nothing_in(goods: Dictionary) -> bool:
	for kind: StringName in goods:
		if goods[kind] > 0:
			return false
	return true


## The whole raft feels it, and so does everyone standing on it.
func _jolt_the_raft(strength: float) -> void:
	ship.thump(_edge(_cell, _side), 9.0 * strength)
	if ship.deck.floors.has(_cell):
		ship.deck.floors[_cell].jolt(strength)
	for p in _aboard():
		p.shake(0.6 * strength)
		p.controls.rumble(0.4 * strength, 0.9 * strength, 0.25)


func _aboard() -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.ship == ship:
			out.append(p)
	return out


# ---------------------------------------------------------------- fish that people throw to it

## Goes for a fish in the water, whatever it was about to do.
func _feed(delta: float) -> void:
	if not is_instance_valid(_bait):
		_bait = null
		_start_circling(randf_range(12.0, 18.0))
		return
	var goal := _bait.global_position
	var gap := (global_transform * MOUTH).distance_to(goal)
	var aside := absf(wrapf(atan2(_at.x - goal.x, _at.z - goal.z) - _yaw, -PI, PI)) # slower while it still has to turn, or it would swim rings round it
	_round_it = _round_it + delta if gap < 2.2 and aside > 0.7 else maxf(_round_it - delta * 0.3, 0.0)
	if _round_it > 1.2: # and if it does, it goes on past and comes at it straight
		_past = 1.3
		_round_it = 0.0
	if _past > 0.0:
		_past -= delta
		_swim(_at + _ahead() * 8.0, 4.4, maxf(Sea.height_at(goal.x, goal.z) - goal.y, 0.30), delta, 0.6)
		return
	_swim(goal, lerpf(3.2, 5.6, 1.0 - smoothstep(2.0, 7.0, gap)) * clampf(1.2 - aside * 0.7, 0.25, 1.0), maxf(Sea.height_at(goal.x, goal.z) - goal.y, 0.30), delta, 2.8)
	_want_gape = 1.0 - smoothstep(1.2, 3.2, gap)
	if gap > 0.95:
		return
	var meal := Bait.swallow(_bait, self)
	var by: Player = meal[0]
	var food: float = meal[1]
	_bait = null
	_gape = 0.1
	_jerk = 0.6
	if _below < 1.2:
		Bits.splash(self, _surface_point(), 1.0)
	var all := Dangers.of(self)
	if all:
		all.fed(by, food, clock - _last_meal < Dangers.MEALS_APART)
		_friendly = all.is_friend()
	_last_meal = clock
	_visit = minf(_visit, stays_for - 70.0) # it stays for more
	_full_until = clock + FULL_FOR * food
	fed.emit(by)
	_start_circling(randf_range(14.0, 20.0))


## It likes you now. It swims beside you, goes down with you, and puts itself between you and anything else that hunts.
func _follow(delta: float) -> void:
	if not _friendly or not _anyone_within(70.0, _at) or _visit > stays_for * 3.0:
		_leave_quietly()
		return
	if is_instance_valid(_rival):
		_swim(_rival.global_position, 6.0, maxf(-_rival.global_position.y, 0.4), delta, 2.6)
		_want_gape = 0.5
		if _rival.global_position.distance_to(_at) < 4.5:
			_jerk = 0.6
			_rival.driven_away(self)
			_rival = null
		return
	_dip -= delta
	if _dip < -3.0:
		_dip = randf_range(9.0, 14.0)
	if _prey:
		var chest := _chest(_prey)
		var under := Sea.height_at(chest.x, chest.z) - chest.y
		_go_round(chest, 5.5, 2.6, under + 0.4 if under > 1.3 else FIN_UP, delta)
	else:
		_go_round(_raft_middle(), _ring(0.6), 2.4, FIN_UP if _dip > 0.0 else 2.6, delta)


# ---------------------------------------------------------------- people

func _stalk(delta: float) -> void:
	if _prey == null:
		_start_circling(randf_range(8.0, 14.0))
		return
	var chest := _chest(_prey)
	var under := Sea.height_at(chest.x, chest.z) - chest.y
	if Vector2(_at.x - chest.x, _at.z - chest.z).length() > 11.0:
		_until = maxf(_until, stalks_for.x) # it has to come close first, where they can see it
	_go_round(chest, 6.5, 3.0, under if under > 1.3 else FIN_UP, delta) # if they dive it goes down after them
	var all := Dangers.of(self)
	if clock < _full_until or _friendly:
		_start_circling(12.0)
	elif _until <= 0.0 and _clear_run(chest) and (all == null or all.claim(self, _prey, 6.0)):
		state = State.STRIKE
		_until = 3.2
		WorldSounds.play_at(&"fin", _at, -8.0, 1.2)


## Straight at them, mouth open.
func _strike(delta: float) -> void:
	if _prey == null or _until <= 0.0:
		_back_off(_at - _ahead(), 4.0)
		return
	var chest := _chest(_prey)
	var mouth := global_transform * MOUTH
	var gap := mouth.distance_to(chest)
	var room := clampf((-_ground - DEEP_ENOUGH) / 1.5, 0.0, 1.0) # no last burst towards the shallows
	_swim(chest + _prey.velocity * 0.15, strike_speed + 1.6 * room * (1.0 - smoothstep(1.4, 4.0, gap)), maxf(Sea.height_at(chest.x, chest.z) - chest.y, 0.30), delta, 2.4)
	_want_gape = 1.0 if gap < 4.0 else 0.2
	if _below < 0.8 and _until_splash <= 0.0:
		_until_splash = 0.16
		Bits.splash(self, _surface_point(), 0.6)
	if gap < 0.85:
		_gape = 0.1
		_jerk = 1.0
		WorldSounds.play_at(&"splash_big", mouth, -8.0)
		Bits.splash(self, Vector3(mouth.x, maxf(mouth.y, _surface_point().y), mouth.z), 1.6)
		if not Dangers.takes_a_fish(_prey, mouth):
			var wits := Wits.of(_prey)
			if wits:
				wits.bitten(self, bite_harm, _ahead(), mouth)
			else:
				_prey.needs.harm(bite_harm, &"bite")
		var all := Dangers.of(self)
		if all:
			all.let_go(self, _prey)
		_back_off(chest, randf_range(bite_rest.x, bite_rest.y))
	elif (chest - _at).dot(_ahead()) < 0.0 and gap < 2.5: # went past
		_back_off(chest, 4.0)


func _chest(p: Player) -> Vector3:
	return p.global_position + Vector3.UP * 1.05


## Nothing of the raft between it and them?
func _clear_run(to: Vector3) -> bool:
	for i in 8:
		var p := ship.to_local(_at.lerp(to, i / 8.0))
		if p.y > -1.4 and ship.deck.covers(p, 0.5):
			return false
	return true


# ---------------------------------------------------------------- getting away

## Swims away from a point for a while. "leaving" means for good this time: it will be gone for that long.
func _back_off(from: Vector3, seconds: float, leaving := false, gone_for := 0.0) -> void:
	_reel = 0.75 if state == State.BITE else 0.0
	state = State.BACK_OFF
	_until = seconds
	_fear = from
	_fled = 0.0
	_leaving = leaving
	_next_away = gone_for
	if _reel > 0.0 or _sting > 0.5:
		WorldSounds.play_at(&"splash_big", _surface_point(), -8.0)
		Bits.splash(self, _surface_point(), 1.4)


func _swim_off(delta: float) -> void:
	var away := Vector3(_at.x - _fear.x, 0.0, _at.z - _fear.z).normalized()
	if away == Vector3.ZERO:
		away = _ahead()
	if _reel > 0.0: # slides back off the edge, dazed, and turns as it goes
		_reel -= delta
		_want_gape = 0.7
		var want := atan2(-away.x, -away.z)
		_yaw += clampf(wrapf(want - _yaw, -PI, PI), -2.6 * delta, 2.6 * delta)
		_at += _out(_side) * 1.3 * delta
		_below = move_toward(_below, 0.9, delta * 1.5)
		_pitch = lerpf(_pitch, 0.0, 1.0 - exp(-5.0 * delta))
		_speed = 2.0
		_turn = 0.0
		_place()
		return
	_fled += delta
	_swim(_at + away * 10.0, 5.0 if _leaving or _fled < 3.0 else 2.4, 7.0 if _leaving else 2.2, delta, 2.0)
	if _until > 0.0:
		return
	if _leaving:
		if _fled > 14.0 or not _anyone_within(OUT_OF_SIGHT, _at):
			_go(_next_away)
	else:
		_start_circling(randf_range(5.0, 9.0))


# ---------------------------------------------------------------- swimming

func _raft_middle() -> Vector3:
	return ship.global_transform * Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y)


## The way its nose points, level.
func _ahead() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


## Where its fin meets the surface.
func _surface_point() -> Vector3:
	return Vector3(_at.x, Sea.height_at(_at.x, _at.z), _at.z)


## One step towards a goal. "deep" is how far below the surface to swim, "nimble" how sharply it may turn.
func _swim(goal: Vector3, fast: float, deep: float, delta: float, nimble := 1.0) -> void:
	var ahead := _ahead()
	if ship.speed() > 0.3 and (state in [State.LINE_UP, State.CHARGE] or (state == State.CIRCLE and _prey == null)):
		# The raft is on its way somewhere, so it swims that much faster to keep up, and aims off as much as it has to.
		var way := (Vector3(goal.x - _at.x, 0.0, goal.z - _at.z).normalized() * fast
			+ (ship.travel_at(_edge(_cell, _side)) if state == State.CHARGE else Vector3(ship.velocity.x, 0.0, ship.velocity.y)))
		goal = _at + way.normalized() * 8.0
		fast = maxf(way.length(), 0.8)
		nimble = maxf(nimble, 1.6)
	if _ground > -DEEP_ENOUGH: # shallow water ahead, so slow down and turn back out to sea
		goal = _at + _out_to_sea * 10.0
		nimble = maxf(nimble, 2.6)
		fast = minf(fast, 3.0)
	deep = clampf(deep, 0.2, maxf(-_ground - 0.8, 0.8))
	# Whatever is in front decides how deep it has to be. Look far enough on to be down there in time.
	var under := false
	if state != State.CHARGE:
		for i in 4:
			if ship.deck.covers(ship.to_local(_at + ahead * (0.5 + (1.0 + _speed * 0.5) * i)), 0.7):
				under = deep < UNDER_RAFT
				deep = maxf(deep, UNDER_RAFT)
				break
	var want := atan2(_at.x - goal.x, _at.z - goal.z)
	var most := 1.05 * nimble
	_turn = move_toward(_turn, clampf(wrapf(want - _yaw, -PI, PI) * 2.6, -most, most), 5.0 * nimble * delta)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_speed = move_toward(_speed, fast, (3.4 if _speed < fast else (10.0 if _ground > -DEEP_ENOUGH else 6.0)) * delta)
	_sink = move_toward(_sink, clampf((deep - _below) * 2.4, -2.0, 2.6), (12.0 if under else 5.0) * delta)
	_below += _sink * delta
	_pitch = lerpf(_pitch, clampf(atan2(-_sink, maxf(_speed, 0.8)), -0.7, 0.7), 1.0 - exp(-6.0 * delta))
	_at += _ahead() * _speed * delta
	_stay_out_of_the_raft(delta)
	_place()


## A last check: its nose, back and tail are never inside the raft. It is pushed down until it is clear.
func _stay_out_of_the_raft(delta: float) -> void:
	if state == State.CHARGE:
		return
	for along: float in [1.4, 0.4, -0.6, -1.5]:
		var p := ship.to_local(_at + _ahead() * along)
		if p.y > -1.5 and ship.deck.covers(p, 0.3):
			_below += minf(p.y + 1.5, 3.5 * delta)
			return


func _place() -> void:
	# Near the surface it rides the waves. Further down it hardly feels them.
	_at.y = Sea.height_at(_at.x, _at.z) * clampf(1.4 - _below * 0.4, 0.0, 1.0) - _below
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, clampf(-_turn * 0.28, -0.5, 0.5))), _at)


## Takes up swimming again from wherever its body is.
func _remember_where() -> void:
	_at = global_position
	var back := global_basis.z
	_yaw = atan2(back.x, back.z)
	_pitch = asin(clampf(-back.y, -1.0, 1.0))
	_below = Sea.height_at(_at.x, _at.z) - _at.y
	_turn = 0.0
	_sink = 0.0


# ---------------------------------------------------------------- how it looks

func _process(delta: float) -> void:
	if not visible:
		return
	var step := minf(delta, 0.1)
	var busy := 1.0 if state == State.BITE else 0.0
	_beat = fmod(_beat + TAU * (0.45 + _speed * 0.26 + busy * 0.6) * step, TAU * 100.0)
	_gape = lerpf(_gape, _want_gape, 1.0 - exp(-11.0 * step))
	_sting = move_toward(_sting, 0.0, step * 2.4)
	_skin.set_shader_parameter(&"swim", _beat)
	_skin.set_shader_parameter(&"effort", clampf(0.45 + _speed * 0.13 + absf(_turn) * 0.15 + busy * 0.4, 0.4, 1.35))
	_skin.set_shader_parameter(&"gape", _gape)
	_skin.set_shader_parameter(&"sting", _sting)
	_bend = lerpf(_bend, clampf(_turn * 0.36, -0.7, 0.7) if state != State.BITE else 0.0, 1.0 - exp(-5.0 * step))
	_skin.set_shader_parameter(&"bend", _bend)
	_hunch = lerpf(_hunch, 1.0 if state == State.STALK and _until < 2.5 else 0.0, 1.0 - exp(-3.0 * step)) # it means it
	_skin.set_shader_parameter(&"hunch", _hunch)
	for i in _pilots.size(): # the striped fish that swim under its chin
		var f := _pilots[i]
		f.position = PILOTS[i] + Vector3(0.05 * sin(_beat * 0.31 + i * 2.1), 0.04 * sin(_beat * 0.23 + i * 1.3), 0.09 * sin(_beat * 0.17 + i))
		f.set_instance_shader_parameter(&"motion", Vector4(_beat * 1.7 + i, 0.8, _bend * 0.6, 0.0))
	var white := smoothstep(0.02, 0.22, FIN_TOP - _below) * smoothstep(0.8, 2.2, _speed) if state != State.BITE and _reel <= 0.0 else 0.0
	# The water boils where it is about to bite, while it bites, and when it has been hit.
	var wild := 1.0 if state == State.BITE else 0.0
	if state in [State.CHARGE, State.STRIKE] and _below < 0.8:
		wild = 0.75
	_churn = lerpf(_churn, maxf(wild, _jerk if _below < 1.6 else 0.0), 1.0 - exp(-6.0 * step))
	_wake.visible = white > 0.01 or _churn > 0.02
	_foam.set_shader_parameter(&"amount", white)
	_foam.set_shader_parameter(&"churn", _churn)
