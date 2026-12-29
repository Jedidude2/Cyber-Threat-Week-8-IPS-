class_name LiveFish
extends Node3D
## One fish that moves by itself, the way that kind really does. Make one, add it to something, and tell it where it lives:
##
##   var f := LiveFish.make(&"clownfish", 0.05)        the kind, and what it weighs in kilos
##   tank.add_child(f)
##   f.live_in(AABB(...))                              the water in a tank, measured from the tank
##   f.live_in_pond(centre, radius, bottom, surface)   round water, measured from its parent
##   f.live_in_sea(spot, radius)                       open water round a spot in the world. It asks the sea how high it is
##
## Then it needs nothing more. It keeps clear of the walls and of its neighbours. To make it do things:
##   stay_near(spot, metres)   flee(from)   come_to(point) to look at a lure or food   strike(at) a dash with the mouth open
##   held(who) in two hands   lie() out of the water on a deck   led(mouth, fight) on a line   hit_by(point, from) a spear   die()
##   driven(speed, turn, fright) while somebody else moves it: it only looks as if it swims
## All points are places in the world, apart from the water it lives in.
##
## It swims along its own nose, always. Nothing here pushes it sideways.

signal snapped_at(where: Vector3) ## its jaws have shut at the end of a strike
signal lost_interest ## it came to look at something and has had enough
signal died

enum State { SWIM, HELD, LYING, LED, DEAD, DRIVEN }

## How each kind goes about. Speeds are in lengths of itself a second.
##   pace      slow and quick everyday swimming        dash   flat out
##   nimble    how fast it can turn, radians a second  steep  how far it tips its nose up or down
##   rests     seconds it hangs still between swims, least and most
##   roams     how far off the next place it swims to is, in lengths, least and most
##   depth     where it likes to be, 0 the bottom and 1 the surface
##   wag       how hard its body works even when it goes slowly
##   fans      how far its side fins stand out
##   pairs     goes about with another of its kind
const USUAL := {
	"pace": Vector2(0.4, 0.9), "dash": 5.0, "nimble": 2.0, "steep": 0.35, "rests": Vector2(0.5, 3.0), "roams": Vector2(2.0, 7.0),
	"depth": Vector2(0.15, 0.85), "wag": 0.30, "fans": 1.0, "pairs": false,
}
const WAYS: Dictionary[StringName, Dictionary] = {
	&"clownfish": {"pace": Vector2(0.7, 1.5), "dash": 6.0, "nimble": 4.5, "steep": 0.5, "rests": Vector2(0.4, 2.2), "roams": Vector2(0.8, 2.6), "depth": Vector2(0.10, 0.60), "wag": 0.85},
	&"blue_tang": {"pace": Vector2(0.8, 1.6), "dash": 6.0, "nimble": 3.4, "steep": 0.45, "rests": Vector2(0.0, 0.8), "roams": Vector2(2.0, 6.0), "depth": Vector2(0.25, 0.90), "wag": 0.35},
	&"butterflyfish": {"pace": Vector2(0.5, 1.3), "dash": 6.0, "nimble": 3.8, "steep": 0.7, "rests": Vector2(0.6, 2.4), "roams": Vector2(1.0, 4.0), "depth": Vector2(0.10, 0.75), "wag": 0.30, "pairs": true},
	&"moorish_idol": {"pace": Vector2(0.5, 1.0), "dash": 5.0, "nimble": 2.6, "steep": 0.45, "rests": Vector2(0.2, 1.4), "roams": Vector2(1.5, 5.0), "depth": Vector2(0.20, 0.80), "wag": 0.25, "pairs": true},
	&"lionfish": {"pace": Vector2(0.12, 0.30), "dash": 3.0, "nimble": 0.9, "steep": 0.35, "rests": Vector2(3.0, 9.0), "roams": Vector2(0.6, 2.5), "depth": Vector2(0.15, 0.55), "wag": 0.25},
	&"mandarinfish": {"pace": Vector2(0.9, 1.8), "dash": 5.0, "nimble": 4.0, "steep": 0.3, "rests": Vector2(1.0, 4.0), "roams": Vector2(0.6, 2.0), "depth": Vector2(0.0, 0.10), "wag": 0.25},
	&"coral_trout": {"pace": Vector2(0.25, 0.6), "dash": 5.0, "nimble": 1.6, "steep": 0.3, "rests": Vector2(2.0, 7.0), "roams": Vector2(1.5, 5.0), "depth": Vector2(0.05, 0.35), "wag": 0.25},
	&"red_emperor": {"pace": Vector2(0.35, 0.7), "dash": 4.0, "nimble": 1.5, "steep": 0.3, "rests": Vector2(0.5, 3.0), "roams": Vector2(2.0, 7.0), "depth": Vector2(0.10, 0.50), "wag": 0.30},
	&"trevally": {"pace": Vector2(0.8, 1.4), "dash": 7.0, "nimble": 1.7, "steep": 0.3, "rests": Vector2(0.0, 0.0), "roams": Vector2(4.0, 9.0), "depth": Vector2(0.30, 0.80), "wag": 0.45},
	&"barracuda": {"pace": Vector2(0.10, 0.25), "dash": 7.0, "nimble": 1.5, "steep": 0.2, "rests": Vector2(4.0, 10.0), "roams": Vector2(1.0, 3.5), "depth": Vector2(0.50, 0.85), "wag": 0.15},
	&"mahi_mahi": {"pace": Vector2(1.2, 2.2), "dash": 8.0, "nimble": 2.1, "steep": 0.3, "rests": Vector2(0.0, 0.0), "roams": Vector2(4.0, 10.0), "depth": Vector2(0.55, 0.95), "wag": 0.55, "pairs": true},
	&"maori_wrasse": {"pace": Vector2(0.18, 0.35), "dash": 2.5, "nimble": 0.8, "steep": 0.22, "rests": Vector2(0.0, 2.0), "roams": Vector2(3.0, 8.0), "depth": Vector2(0.20, 0.65), "wag": 0.12},
}
const BLOOD := Color(0.50, 0.03, 0.03)
const DECIDE := 0.12 ## seconds between looks at what is round it

var kind := &""
var kilos := 0.0
var metres := 0.3 ## from nose to tail
var state := State.SWIM
var ground := Callable() ## func(x, z) -> float, if the bottom is not flat. Measured like the water it lives in
var life := 1.0 ## how lively it is out of the water. Set it lower as it runs out of air
var gape := 0.0 ## holds the mouth open this far, 0 to 1
var wild := false: ## true puts it with the creatures that a spear can find
	set(yes):
		wild = yes
		if yes:
			add_to_group(&"creatures")
		elif is_in_group(&"creatures"):
			remove_from_group(&"creatures")

var _way: Dictionary = USUAL
var _body: MeshInstance3D
var _dice := RandomNumberGenerator.new()

# the water it lives in, measured from its parent and drawn in by its own size
var _round := false
var _low := Vector3(-0.5, -0.5, -0.5)
var _high := Vector3(0.5, 0.5, 0.5)
var _centre := Vector3.ZERO
var _radius := 1.0
var _in_sea := false
var _spot := Vector3.INF # where it likes to be
var _spot_wide := 1.0

# swimming
var _yaw := 0.0
var _pitch := 0.0
var _turn := 0.0 # radians a second
var _wound := 0.0 # how far round it has gone lately, one way. It picks places that unwind it
var _long_way := 0.0 # goes the other way round to get to where it is facing next: 1 left, -1 right
var _speed := 0.0 # metres a second
var _goal := Vector3.ZERO
var _pace := 0.5
var _until := 0.0 # seconds left of this swim, or of hanging still
var _resting := false
var _look := 0.0 # the way it faces while it hangs still
var _scared := 0.0 # seconds left of running away
var _asked := 0.0 # seconds left of looking at something it was shown
var _striking := 0.0
var _prey := Vector3.ZERO
var _others: Array[LiveFish] = []
var _mate: LiveFish = null
var _until_decide := 0.0
var _until_look := 0.0
var _shy := 0.0 # turns it aside for a neighbour
var _slow := 1.0 # and slows it down

# how it looks
var _beat := 0.0
var _effort := 0.3
var _bend := 0.0
var _thrash := 0.0
var _open := 0.0
var _fans := 1.0
var _limp := 0.0
var _sting := 0.0
var _roll := 0.0
var _clock := 0.0
var _flop := 0.0 # what is left of a burst of flopping
var _until_flop := 1.0
var _holder: Player = null
var _by := State.SWIM # who moves it: itself, or HELD, LYING, LED or DRIVEN. A dead one keeps this, so it stays in the hand or on the line
var _fright := 0.0
var _mouth_at := Vector3.ZERO
var _fight := 0.0
var _around := 0.0 # bends it round the shaft of a spear
var _bleeds := 0.0
var _blood: CPUParticles3D = null


## A fish of this kind and weight. With no weight it is the size it was drawn.
static func make(what: StringName, weighs := 0.0) -> LiveFish:
	var f := LiveFish.new()
	f.name = String(what).to_pascal_case()
	f.kind = what
	var scene := load("res://scenes/catch/fish_%s.tscn" % what) as PackedScene
	var drawn := scene.instantiate()
	f._body = drawn.get_node("Body")
	drawn.remove_child(f._body)
	drawn.free()
	f._body.owner = null
	f.add_child(f._body)
	f._way = USUAL.merged(WAYS.get(what, {}), true)
	f._dice.randomize()
	f._clock = f._dice.randf() * 50.0
	f._beat = f._dice.randf() * TAU
	f._until_decide = f._dice.randf() * DECIDE
	f.metres = (f._body.material_override as ShaderMaterial).get_shader_parameter(&"metres")
	f.weigh(weighs)
	return f


## Sets its size from its weight.
func weigh(new_kilos: float) -> void:
	var drawn: float = (_body.material_override as ShaderMaterial).get_shader_parameter(&"metres")
	kilos = new_kilos
	if Species.ALL.has(kind):
		var usual: float = (Species.ALL[kind].kilos as Vector3).y
		kilos = new_kilos if new_kilos > 0.0 else usual
		metres = drawn * pow(kilos / usual, 1.0 / 3.0)
	_body.scale = Vector3.ONE * metres / drawn


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"live_fish")
	_show(0.0)


# ---------------------------------------------------------------- where it lives

## The water in a tank, measured from its parent.
func live_in(box: AABB) -> void:
	_round = false
	_in_sea = false
	var room := Vector3(metres * 0.52, _tall() * 0.5, metres * 0.52)
	_low = box.position + room.min(box.size * 0.45)
	_high = box.end - room.min(box.size * 0.45)
	_settle()


## Round water with a flat bottom, measured from its parent. "bottom" and "surface" are heights.
func live_in_pond(centre: Vector3, radius: float, bottom: float, surface: float) -> void:
	_round = true
	_in_sea = false
	_centre = centre
	_radius = maxf(radius - metres * 0.52, 0.05)
	_low.y = minf(bottom + _tall() * 0.5, (bottom + surface) * 0.5)
	_high.y = maxf(surface - _tall() * 0.6, (bottom + surface) * 0.5)
	_settle()


## Open water round a spot in the world. The bottom is the sea bed, or whatever "ground" says.
func live_in_sea(spot: Vector3, radius: float, bottom := -10.6) -> void:
	live_in_pond(spot, radius, bottom, -0.25)
	_in_sea = true


## Keeps it within some metres of a place in the world, inside the water it lives in. Vector3.INF lets it roam again.
func stay_near(spot: Vector3, wide := 0.6) -> void:
	_spot = _home_space(spot) if spot.is_finite() else spot
	_spot_wide = wide
	_until = 0.0


## Puts it somewhere in its water and lets it start.
func _settle() -> void:
	state = State.SWIM if state != State.DEAD else state
	position = _inside(position if _was_placed() else _somewhere())
	_yaw = _dice.randf_range(-PI, PI)
	_look = _yaw
	_goal = position
	_until = 0.0
	_place()


func _was_placed() -> bool:
	return position != Vector3.ZERO and _inside(position).distance_to(position) < metres


## How tall the fish is, near enough.
func _tall() -> float:
	return minf(_body.mesh.get_aabb().size.y * _body.scale.y, metres * 0.7)


func _home_space(p: Vector3) -> Vector3:
	var home := get_parent() as Node3D
	return home.to_local(p) if home else p


func _world_space(p: Vector3) -> Vector3:
	var home := get_parent() as Node3D
	return home.to_global(p) if home else p


func _bottom_at(p: Vector3) -> float:
	if ground.is_valid():
		return maxf(float(ground.call(p.x, p.z)) + _tall() * 0.55, _low.y)
	return _low.y


func _surface_at(p: Vector3) -> float:
	if _in_sea: # it feels the waves near the top
		return _high.y + Sea.height_at(p.x, p.z)
	return _high.y


func _inside(p: Vector3) -> Vector3:
	if _round:
		var out := Vector2(p.x - _centre.x, p.z - _centre.z).limit_length(_radius)
		p.x = _centre.x + out.x
		p.z = _centre.z + out.y
	else:
		p.x = clampf(p.x, _low.x, _high.x)
		p.z = clampf(p.z, _low.z, _high.z)
	var top := _surface_at(p) if _in_sea and p.y > -1.6 else _high.y
	p.y = clampf(p.y, minf(_bottom_at(p), top), top)
	return p


## How far it can go this way before it has to stop.
func _room(way: Vector3) -> float:
	var far := 1e6
	if _round:
		var from := Vector2(position.x - _centre.x, position.z - _centre.z)
		var flat := Vector2(way.x, way.z)
		var a := flat.length_squared()
		if a > 0.0001:
			var b := from.dot(flat)
			far = (-b + sqrt(maxf(b * b - a * (from.length_squared() - _radius * _radius), 0.0))) / a
	else:
		if absf(way.x) > 0.001:
			far = ((_high.x if way.x > 0.0 else _low.x) - position.x) / way.x
		if absf(way.z) > 0.001:
			far = minf(far, ((_high.z if way.z > 0.0 else _low.z) - position.z) / way.z)
	return maxf(far, 0.0)


## A place it would like to be: at the depth it likes, and near its spot if it has one.
func _somewhere() -> Vector3:
	var p := Vector3.ZERO
	if _round:
		var out := Vector2.from_angle(_dice.randf() * TAU) * _radius * sqrt(_dice.randf()) * 0.96
		p = Vector3(_centre.x + out.x, 0.0, _centre.z + out.y)
	else:
		p = Vector3(_dice.randf_range(_low.x, _high.x), 0.0, _dice.randf_range(_low.z, _high.z))
	if _spot.is_finite():
		var off := Vector2.from_angle(_dice.randf() * TAU) * _spot_wide * sqrt(_dice.randf())
		p = Vector3(_spot.x + off.x, 0.0, _spot.z + off.y)
	var likes: Vector2 = _way.depth
	var bottom := _bottom_at(p)
	p.y = lerpf(bottom, maxf(_high.y, bottom), _dice.randf_range(likes.x, likes.y))
	return _inside(p)


# ---------------------------------------------------------------- telling it what to do

## Runs from a place in the world.
func flee(from: Vector3, seconds := 1.6) -> void:
	if state != State.SWIM:
		return
	if _scared <= 0.0:
		_bend = signf(_dice.randf() - 0.5) * 1.1 # the kick that starts it off
	_scared = seconds * _dice.randf_range(0.8, 1.2)
	_asked = 0.0
	_striking = 0.0
	_resting = false
	var away := position - _home_space(from)
	away.y *= 0.3
	if away.length_squared() < 0.0001:
		away = _ahead()
	_goal = _way_out(away.normalized())
	_until = _scared


## The way with the most room in it, out of the ones that lead away.
func _way_out(away: Vector3) -> Vector3:
	var best := position
	var most := -1.0
	var far: float = _way.dash * metres * 1.4
	for turned: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var way := away.rotated(Vector3.UP, turned)
		var room := minf(_room(way), far) * (1.0 - absf(turned) * 0.28)
		if room > most:
			most = room
			best = position + way * minf(_room(way), far)
	return _inside(best)


## Comes to look at something: a lure, a bit of food, a hand. Call it again as the thing moves. It stops just short, facing it.
func come_to(point: Vector3, seconds := 5.0) -> void:
	if state != State.SWIM or _scared > 0.0 or _striking > 0.0:
		return
	_asked = seconds
	_prey = _home_space(point)
	_resting = false


## Keeps it in one spot, facing this way. For a big one that has hardly room to turn. Measured like the water it lives in.
func hang(facing: float) -> void:
	_resting = true
	_until = INF
	_look = facing
	_yaw = facing


## Forgets what it was looking at.
func forget() -> void:
	_asked = 0.0
	_until = 0.0


## A sudden dash at a place in the world with the mouth wide open. snapped_at says when the jaws shut.
func strike(at: Vector3) -> void:
	if state != State.SWIM:
		return
	_prey = _home_space(at)
	var off := _prey - position
	_striking = 0.6 + off.length() / (float(_way.dash) * metres) * 1.6 + absf(wrapf(atan2(-off.x, -off.z) - _yaw, -PI, PI)) / float(_way.nimble)
	_resting = false
	_scared = 0.0
	_asked = 0.0
	_bend = signf(_dice.randf() - 0.5) * 0.8


## In somebody's two hands. Whoever holds it moves this node, with its nose along -z. It flops now and then.
func held(who: Player) -> void:
	_holder = who
	_taken(State.HELD)
	_until_flop = _dice.randf_range(0.6, 1.6)
	_roll = 0.0
	var paint := "res://materials/fish_%s%s.tres" % [kind, "_held" if who else ""]
	_body.material_override = load(paint)
	_body.layers = who.own_layer if who else 1
	_body.lod_bias = 100.0 if who else 1.0 # this near, it needs all its triangles
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if who else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Out of the water on a deck or on sand. Put this node where the deck is. The fish lies on its side there and flops.
func lie() -> void:
	held(null)
	_taken(State.LYING)


## Back into the water, wherever this node is. Give it somewhere to live as well.
func let_go() -> void:
	held(null)
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_taken(State.SWIM)
	_yaw = rotation.y
	_pitch = 0.0
	_look = _yaw
	_until = 0.0


## On a line. Call this every step with where the hook is. Its body trails behind its mouth, and "fight" from 0 to 1 is how hard it struggles.
func led(mouth: Vector3, fight := 0.5) -> void:
	if _by != State.LED:
		_taken(State.LED)
		_roll = 0.0
	_mouth_at = mouth
	_fight = fight if state != State.DEAD else 0.0


## Somebody else moves and turns this node. Every step they say how fast it goes, in metres a second, and how fast it turns,
## in radians a second with left as plus. It only does the showing: tail, bend, fins and mouth. fright from 0 to 1 makes it beat wildly.
func driven(speed: float, turn: float, fright := 0.0) -> void:
	if _by != State.DRIVEN:
		_taken(State.DRIVEN)
	_speed = speed
	_turn = turn
	_fright = clampf(fright, 0.0, 1.0)


## Who moves it from now on. A dead one stays dead whoever has it.
func _taken(by: State) -> void:
	_by = by
	if state != State.DEAD:
		state = by


## A spear has gone in at this point, coming from that one. It jerks, bends round the shaft and bleeds for a few seconds.
func hit_by(spear_point: Vector3, from: Vector3) -> void:
	_sting = 1.0
	var way := (spear_point - from).normalized()
	_around = 1.5 * (1.0 if way.dot(global_basis.x) < 0.0 else -1.0)
	_thrash = 1.0
	_open = 0.8
	_bleeds = _dice.randf_range(3.0, 4.5)
	_bleed_at(spear_point)
	WorldSounds.play_at(&"spear_hit_fish", spear_point, -8.0)
	if state == State.SWIM:
		flee(from, 2.5)


## No more swimming. In the water it turns belly up and drifts to the top.
func die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	_scared = 0.0
	_asked = 0.0
	_striking = 0.0
	died.emit()


func is_dead() -> bool:
	return state == State.DEAD


## The tip of its nose, in the world.
func nose() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, -metres * 0.5)


## Would something moving from one point to the other, this thick, hit it?
func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	var close := Geometry3D.get_closest_points_between_segments(from, to, global_transform * Vector3(0, 0, -metres * 0.44), global_transform * Vector3(0, 0, metres * 0.36))
	return close[0].distance_to(close[1]) < radius + maxf(_tall() * 0.30, 0.03)


## The same words the other creatures know.
func hurt(who: Player) -> void:
	hit_by(global_position, who.camera.global_position)
	who.struck.emit(self)


func startle() -> void:
	flee(global_position - global_basis.z)


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_clock += delta
	match state:
		State.SWIM: _swim(delta)
		State.LED: _follow_line(delta)
		State.HELD, State.LYING: _flop_about(delta)
		State.DEAD:
			match _by:
				State.SWIM: _drift(delta)
				State.LED: _follow_line(delta)
				State.HELD, State.LYING: _lie_still(delta)
	_show(delta)


func _swim(delta: float) -> void:
	_until_decide -= delta
	if _until_decide <= 0.0:
		_until_decide += DECIDE
		_look_about()
	_until -= delta
	_scared = maxf(_scared - delta, 0.0)
	var dash: float = _way.dash * metres
	var fast := _pace * metres * _slow
	var goal := _goal
	var hurry := 1.0
	var stop := metres * 0.12
	if _striking > 0.0:
		_striking -= delta
		goal = _prey
		fast = dash
		hurry = 2.2
		stop = 0.0
		var gap := (position + _ahead() * metres * 0.5).distance_to(_prey)
		if gap < metres * 0.16 or _striking <= 0.0:
			_striking = 0.0
			_open = 0.0
			snapped_at.emit(nose())
			_until = 0.6 # it goes on through
			_goal = _inside(position + _ahead() * metres * 2.5)
	elif _scared > 0.0:
		fast = dash * clampf(_scared * 1.2, 0.25, 1.0)
		hurry = 2.0
	elif _asked > 0.0:
		_asked -= delta
		goal = _prey
		stop = metres * 0.72 # nose nearly on it
		fast = metres * maxf(lerpf(_way.pace.x, _way.pace.y, 0.8), 0.6)
		if _asked <= 0.0:
			lost_interest.emit()
			_until = 0.0
	elif _until <= 0.0:
		_next_move()
		goal = _goal

	var to := goal - position
	var flat := Vector2(to.x, to.z).length()
	var far := to.length()
	var there := far < stop or (_resting and _scared <= 0.0 and _asked <= 0.0 and _striking <= 0.0)
	var want := atan2(-to.x, -to.z) if flat > metres * 0.10 and not _resting else _look
	if there and _asked > 0.0:
		want = atan2(-to.x, -to.z)
	elif there and not _resting and _scared <= 0.0 and _striking <= 0.0:
		_arrive()
	var most: float = _way.nimble * hurry * (2.0 if _striking > 0.0 else 1.0)
	var miss := wrapf(want - _yaw, -PI, PI)
	if _long_way != 0.0:
		if absf(miss) < 1.4 or hurry > 1.0:
			_long_way = 0.0
		elif signf(miss) != _long_way:
			miss += TAU * _long_way
	var steer := clampf(miss * 3.2 + _shy, -most, most)
	if steer * _wound > 0.0 and hurry <= 1.0: # never round and round the same way
		steer *= 1.0 - smoothstep(TAU * 0.75, TAU, absf(_wound))
	_turn = move_toward(_turn, steer, most * 5.0 * delta)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_wound = _wound * exp(-delta / 6.0) + _turn * delta
	var tips: float = _way.steep
	var rise := clampf(atan2(to.y, maxf(flat, metres * 0.3)), -tips, tips) if not there else 0.0
	_pitch = lerpf(_pitch, rise, 1.0 - exp(-3.0 * hurry * delta))

	# It only goes fast when it points the right way, and slows down before it runs out of water.
	var ahead := _ahead()
	if there:
		fast = 0.0
	elif _striking > 0.0: # it takes aim first
		fast *= lerpf(0.03, 1.0, smoothstep(0.45, 0.06, absf(miss)))
	else:
		fast *= lerpf(0.10, 1.0, smoothstep(1.5, 0.35, absf(miss)))
		if _striking <= 0.0:
			fast = minf(fast, (far - stop * 0.5) * 2.2 + metres * 0.05)
	fast = minf(fast, _room(ahead) * 2.4)
	_speed = move_toward(_speed, fast, dash * (3.0 if hurry > 1.0 else 0.55) * delta) if fast > _speed else lerpf(_speed, fast, 1.0 - exp(-(3.5 if hurry > 1.0 else 2.4) * delta))
	position = _inside(position + ahead * minf(_speed, _room(ahead) * 6.0) * delta)


func _ahead() -> Vector3:
	return Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))


## It has got where it was going: hang there a while, or set off again.
func _arrive() -> void:
	var rests: Vector2 = _way.rests
	var wait := _dice.randf_range(rests.x, rests.y)
	if wait > 0.05:
		_resting = true
		_until = wait
		_look = _yaw + _dice.randf_range(-0.7, 0.7)
	else:
		_next_move()


## Picks the next place to go. Out of a few, the one with the fewest neighbours.
func _next_move() -> void:
	_resting = false
	var pace: Vector2 = _way.pace
	_pace = _dice.randf_range(pace.x, pace.y)
	var roams: Vector2 = _way.roams * metres
	if kind == &"barracuda" and _dice.randf() < 0.45: # now and then it is simply somewhere else
		_pace = _dice.randf_range(3.0, 5.0)
		roams *= 1.6
	if is_instance_valid(_mate) and _mate.state == State.SWIM: # the younger one keeps up with the older
		var side := 1.0 if get_instance_id() % 2 else -1.0
		_goal = _inside(_mate._goal + Vector3(side * metres * 0.9, -metres * 0.1, metres * 0.7).rotated(Vector3.UP, _mate._yaw))
		_pace = maxf(_mate._pace * 1.06, pace.x)
		_until = 1.0
		return
	var best := -1e6
	for i in 5:
		var p := _somewhere()
		var off := p - position
		var far := off.length()
		if far > roams.y:
			p = _inside(position + off * (_dice.randf_range(roams.x, roams.y) / far))
			far = p.distance_to(position)
		var score := minf(far, roams.x) * 0.8 + _dice.randf() * metres
		var round_to := wrapf(atan2(-off.x, -off.z) - _yaw, -PI, PI)
		var long_way := 0.0
		if round_to * _wound > 0.0 and absf(round_to + _wound) > TAU * 0.8: # it has gone round that way enough, so it goes back the other way
			round_to -= TAU * signf(round_to)
			long_way = signf(round_to)
		score -= absf(round_to) * 0.6 * metres # turning right round takes some doing
		for f in _others:
			if is_instance_valid(f):
				score -= maxf(metres * 1.2 - f.position.distance_to(p), 0.0)
		if score > best:
			best = score
			_goal = p
			_long_way = long_way
	_until = clampf(position.distance_to(_goal) / maxf(_pace * metres, 0.01) * 1.6 + 1.0, 1.0, 25.0)


## Who is near, and are they in the way?
func _look_about() -> void:
	_until_look -= DECIDE
	if _until_look <= 0.0:
		_until_look = _dice.randf_range(0.6, 1.0)
		_others.clear()
		_mate = null
		for f: LiveFish in get_tree().get_nodes_in_group(&"live_fish"):
			if f != self and f.get_parent() == get_parent() and f.state == State.SWIM:
				_others.append(f)
				if _way.pairs and f.kind == kind and f.get_instance_id() < get_instance_id() and (_mate == null or f.get_instance_id() < _mate.get_instance_id()):
					_mate = f
	_shy = 0.0
	_slow = 1.0
	var ahead := _ahead()
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	for f in _others:
		if not is_instance_valid(f):
			continue
		var off := f.position - position
		var close := (metres + f.metres) * 0.55
		var far := off.length()
		if far > close or absf(off.y) > (metres + f.metres) * 0.28:
			continue
		var in_front := off.dot(ahead) / maxf(far, 0.001)
		if in_front < -0.2:
			continue
		var near := 1.0 - far / close
		var side := off.dot(right)
		_shy += (1.0 if side > 0.0 else -1.0) * near * 2.2 # left if it is on the right
		if f.metres > metres * 0.6 or f.metres * 1.5 > metres:
			_slow = minf(_slow, 1.0 - 0.7 * near * clampf(in_front, 0.0, 1.0))


# ---------------------------------------------------------------- on a line, in the hand, on the deck, dead

## The mouth is where the hook is. The body comes along behind it like a trailer, and shakes its head.
func _follow_line(delta: float) -> void:
	var half := metres * 0.5
	var middle := global_position
	var pull := _mouth_at - middle
	if pull.length() < 0.001:
		pull = -global_basis.z
	var ahead := pull.normalized()
	var up := Vector3.UP if absf(ahead.y) < 0.95 else global_basis.y
	var was := middle
	global_transform = Transform3D(Basis.looking_at(ahead, up), _mouth_at - ahead * half)
	_speed = lerpf(_speed, was.distance_to(global_position) / maxf(delta, 0.001), 1.0 - exp(-6.0 * delta))
	_turn = lerpf(_turn, sin(_clock * 7.0) * 2.4 * _fight, 1.0 - exp(-8.0 * delta))
	_yaw = rotation.y
	_pitch = 0.0


## Bursts of flapping, with a rest between them that gets longer as it tires.
func _flop_about(delta: float) -> void:
	_until_flop -= delta
	if _until_flop <= 0.0:
		_flop = _dice.randf_range(0.5, 1.1) * lerpf(0.35, 1.0, life)
		_until_flop = _flop + _dice.randf_range(1.2, 3.4) * lerpf(2.6, 1.0, life)
		if is_instance_valid(_holder):
			_holder.sounds.play(&"fish_flop", -12.0)
			_holder.controls.rumble(0.25 * _flop, 0.4 * _flop, 0.3)
		else:
			WorldSounds.play_at(&"fish_flop", global_position, -12.0)
	_flop = maxf(_flop - delta, 0.0)
	_lie_still(delta)
	_body.position.y += absf(sin(_beat)) * _thrash * metres * (0.030 if _by == State.LYING else 0.004)


## Across two hands the right way up, or on its side on a deck.
func _lie_still(delta: float) -> void:
	_speed = 0.0
	_turn = 0.0
	var on_deck := _by == State.LYING
	var soon := 1.0 - exp(-10.0 * delta)
	_body.rotation.z = lerp_angle(_body.rotation.z, (PI * 0.5 if on_deck else 0.0) + sin(_clock * 19.0) * 0.12 * _thrash, soon)
	_body.position.y = lerpf(_body.position.y, metres * 0.06 if on_deck else 0.0, soon) # half as thick as it is


## Belly up, and slowly to the top.
func _drift(delta: float) -> void:
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-1.4 * delta))
	_turn = 0.0
	_roll = lerpf(_roll, PI * 0.96, 1.0 - exp(-0.9 * delta))
	_pitch = lerpf(_pitch, sin(_clock * 0.6) * 0.10, 1.0 - exp(-0.8 * delta))
	var p := position + _ahead() * _speed * delta
	p.y += metres * 0.16 * smoothstep(0.5, PI, _roll) * delta
	position = _inside(p)


# ---------------------------------------------------------------- how it looks

func _place() -> void:
	rotation = Vector3(_pitch, _yaw, _roll)


func _show(delta: float) -> void:
	var lengths := _speed / maxf(metres, 0.01) # how fast it goes for its size
	var out := state in [State.HELD, State.LYING]
	var swims := state in [State.SWIM, State.DRIVEN]
	var wild_now := _fright if state == State.DRIVEN else 0.0
	var dead := state == State.DEAD
	# A real fish moves about two thirds of its length for each beat of its tail.
	var effort: float = 0.0 if dead else maxf(_way.wag * (0.5 if _resting else 1.0), 0.18 + 0.42 * lengths)
	if _scared > 0.0 or _striking > 0.0 or state == State.LED:
		effort = maxf(effort, 0.9 + 0.3 * (_fight if state == State.LED else 1.0))
	var rate := 0.55 + 1.35 * minf(lengths, 5.0) + 0.5 * absf(_turn) + 1.2 * float(_way.wag)
	if out:
		effort = 0.12 + 0.6 * _thrash
		rate = 0.5 + 5.0 * _thrash
	elif state == State.LED:
		rate += 2.0 + 3.0 * _fight
	effort = lerpf(effort, maxf(effort, 1.35), wild_now)
	rate += 3.5 * wild_now
	_beat = fmod(_beat + TAU * rate * delta * (0.0 if dead else 1.0), TAU * 64.0)
	_effort = lerpf(_effort, minf(effort, 1.45), 1.0 - exp(-6.0 * delta))
	_around = lerpf(_around, 0.0, 1.0 - exp(-1.1 * delta))
	_bend = lerpf(_bend, clampf(_turn * 0.42, -1.3, 1.3), 1.0 - exp(-9.0 * delta))
	var wants_thrash := clampf(_flop * 2.5, 0.0, 1.0) * lerpf(0.4, 1.0, life) if out else (0.35 * _fight if state == State.LED else 0.30 * wild_now)
	_thrash = lerpf(_thrash, 0.0 if dead else wants_thrash, 1.0 - exp(-5.0 * delta))
	var open := gape
	if _striking > 0.0:
		open = 1.0
	elif dead:
		open = 0.30
	elif out:
		open = 0.18 + 0.22 * maxf(sin(_clock * 3.1), 0.0) # gasping
	elif state == State.LED:
		open = 0.35
	elif swims:
		open = maxf(open, 0.05 + 0.05 * sin(_clock * 2.3) + 0.35 * wild_now)
	_open = lerpf(_open, open, 1.0 - exp(-(22.0 if _striking > 0.0 or open < _open else 7.0) * delta))
	var fans: float = _way.fans * (1.0 - 0.85 * smoothstep(1.6, 3.5, lengths))
	_fans = lerpf(_fans, 0.45 if dead or out else fans, 1.0 - exp(-4.0 * delta))
	_limp = lerpf(_limp, 1.0 if dead else 0.0, 1.0 - exp(-1.8 * delta))
	_sting = move_toward(_sting, 0.0, delta * 2.4)
	if state == State.SWIM:
		_roll = lerpf(_roll, clampf(-_turn * lengths * 0.10, -0.45, 0.45), 1.0 - exp(-4.0 * delta)) # leans into a turn
	if _by == State.SWIM:
		_place()
	_body.set_instance_shader_parameter(&"motion", Vector4(_beat, _effort, _bend + _around, _thrash))
	_body.set_instance_shader_parameter(&"dials", Vector4(_open, _fans, _limp, _sting))
	if _bleeds > 0.0:
		_bleeds -= delta
		if _bleeds <= 0.0 and is_instance_valid(_blood):
			_blood.emitting = false


## A little cloud that hangs in the water behind it.
func _bleed_at(where: Vector3) -> void:
	if is_instance_valid(_blood):
		_blood.queue_free()
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = metres * 0.03
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.12
	p.damping_min = 0.2
	p.damping_max = 0.4
	p.angle_max = 360.0
	p.scale_amount_min = clampf(metres * 0.10, 0.02, 0.07)
	p.scale_amount_max = clampf(metres * 0.22, 0.04, 0.16)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.45, 1.0))
	grow.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = grow
	p.mesh = load("res://scenes/bits/blood.res")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = where
	p.finished.connect(p.queue_free)
	_blood = p
