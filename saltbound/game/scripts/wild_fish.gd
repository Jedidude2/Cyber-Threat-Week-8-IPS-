class_name WildFish
extends Node3D
## One wild fish that people can hunt. It lives the way its kind does, keeps an eye on whoever is in the water, and when a
## spear goes in it dies at once, fights, or tears itself off, depending on where. Hunt (hunt.gd) puts them into the sea.
##
## It moves this node by itself. What you see is a LiveFish that is told how fast it goes and how it turns, and does the rest.
##
##   ledge   sits under a ledge, comes out for a look, and slips back in when it doesn't like you
##   pack    rushes past with others of its kind and comes round again
##   hang    hangs dead still and watches you. Come closer and it backs off, then it is gone in a flash
##   cruise  goes round something afloat, close to the surface
##   round   one old giant on its way round the reef
##   deep    a few of them, slow and low down
##   small   flits about one spot, and scatters

signal off_the_line ## it has torn itself loose, or somebody let go
signal over ## caught, eaten or gone

enum Mood { ABOUT, LOOKING, FLEEING, HIDING, ON, DEAD }

## shy: how many metres it wants between you and it, before how you behave is counted. pace and dash in metres a second.
## nimble: radians a second. nosy: how likely it is to come and look at someone who lies still.
const WAYS: Dictionary[StringName, Dictionary] = {
	&"coral_trout": {"does": &"ledge", "shy": 3.2, "pace": 0.50, "dash": 4.8, "nimble": 2.0, "nosy": 0.9},
	&"red_emperor": {"does": &"deep", "shy": 3.8, "pace": 0.60, "dash": 4.4, "nimble": 1.7, "nosy": 0.8},
	&"trevally": {"does": &"pack", "shy": 2.9, "pace": 2.6, "dash": 7.5, "nimble": 2.0, "nosy": 1.2},
	&"barracuda": {"does": &"hang", "shy": 3.3, "pace": 0.40, "dash": 9.0, "nimble": 2.4, "nosy": 1.0},
	&"mahi_mahi": {"does": &"cruise", "shy": 2.8, "pace": 1.9, "dash": 8.0, "nimble": 2.4, "nosy": 1.0},
	&"maori_wrasse": {"does": &"round", "shy": 4.6, "pace": 0.75, "dash": 3.6, "nimble": 1.0, "nosy": 0.6},
	&"lionfish": {"does": &"small", "shy": 0.5, "pace": 0.12, "dash": 1.0, "nimble": 1.2, "nosy": 0.0},
	&"mandarinfish": {"does": &"small", "shy": 0.9, "pace": 0.15, "dash": 1.2, "nimble": 4.0, "nosy": 0.2},
}
const SMALL := {"does": &"small", "shy": 1.25, "pace": 0.32, "dash": 2.4, "nimble": 4.2, "nosy": 0.6}

const SEES := 17.0 ## metres. Further off than this it takes no notice of anyone
const HEAD := 0.30 ## the front part of it, from the nose. A point in here and it is dead at once
const TAIL := 0.76 ## and behind this it only tears
const LOOKS := 0.16 ## seconds between looks at what is round it
const TOUGH := 0.035 ## how much harder a spear has to hit for each kilo

var kind := &""
var kilos := 1.0
var metres := 0.5
var way: Dictionary = SMALL
var body: LiveFish

var mood := Mood.ABOUT
var fear := 0.0 ## over 1 it is off
var lives_at := &"" ## a place in places.gd, "lagoon" or "open"
var home := Vector3.ZERO
var hole := Vector3.INF ## deep under its ledge, if it has one
var rounds: Array[Vector3] = [] ## the places a pack or an old giant goes round by
var pack: Array[WildFish] = [] ## the others it goes about with, itself as well
var about: Node3D = null ## the floating thing it keeps to
var leaving := false ## it is off for good, and Hunt takes it away once nobody can see it
var fight: SpearFight = null ## while there is a spear in it
var bleeding := 0.0

var _now := Transform3D.IDENTITY # this step and the one before
var _then := Transform3D.IDENTITY
var _at := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _speed := 0.0
var _turn := 0.0
var _fright := 0.0
var _half := Vector2(0.05, 0.1) # half as thick and half as tall as it is at its middle, without fins
var _goal := Vector3.ZERO
var _until := 0.0
var _next := 0 # which of its rounds comes next
var _slot := Vector3.ZERO # where it goes in the pack
var _side := 1.0
var _rush := 0.0
var _who: Player = null # whoever worries it most, or whoever it came to look at
var _worry := 0.0 # and how close they are, for how close it lets them. Over 1 is too close
var _until_look := 0.0
var _until_nosy := 0.0
var _round_it := Vector3.ZERO # a way round something
var _round_for := 0.0
var _by_rock := false
var _floor := -11.0
var _until_drop := 0.0
var _clock := 0.0


static func make(what: StringName, weighs := 0.0) -> WildFish:
	var f := WildFish.new()
	f.name = "Wild" + String(what).to_pascal_case()
	f.kind = what
	f.way = WAYS.get(what, SMALL)
	f.body = LiveFish.make(what, weighs)
	f.kilos = f.body.kilos
	f.metres = f.body.metres
	f.body.driven(0.0, 0.0)
	f.body.top_level = true
	f.add_child(f.body)
	var skin := f.body.get_node(^"Body") as MeshInstance3D
	skin.extra_cull_margin = 2.8 # from over the water it is drawn higher than it is
	var tall := skin.mesh.get_aabb().size.y * skin.scale.y
	f._half = Vector2(f.metres * 0.075, minf(tall * 0.36, f.metres * 0.24))
	f._clock = randf() * 40.0
	f._until_look = randf() * LOOKS
	f._until_nosy = randf_range(1.0, 4.0)
	f._side = 1.0 if randf() < 0.5 else -1.0
	return f


func _enter_tree() -> void:
	add_to_group(&"hunted")
	add_to_group(&"creatures")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = 4 # after the people, before their spears


## Puts it somewhere, facing any way.
func settle(where: Vector3, facing := INF) -> void:
	_at = where
	home = where if home == Vector3.ZERO else home
	_yaw = facing if is_finite(facing) else randf_range(-PI, PI)
	_goal = where
	_place()
	_then = _now
	global_transform = _now
	body.global_transform = _now


## Where it really is.
func place() -> Transform3D:
	return _now


## Where it is in this picture.
func seen() -> Transform3D:
	return _then.interpolate_with(_now, Engine.get_physics_interpolation_fraction())


func ahead() -> Vector3:
	return -_now.basis.z


func speed() -> float:
	return _speed


## Where it is in a beat of its tail, in radians, for keeping time with it.
func beat() -> float:
	return body._beat


func is_dead() -> bool:
	return mood == Mood.DEAD


func is_on() -> bool:
	return fight != null and not fight.lines.is_empty()


## Is there a tight line on it?
func is_pulling() -> bool:
	return fight != null and fight.is_tight()


# ---------------------------------------------------------------- the words the other creatures know

func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	return not where_hit(from, to, radius).is_empty()


## Something sharp that isn't a spear on a line: it gets away, bleeding.
func hurt(who: Player) -> void:
	if mood != Mood.DEAD and not is_on():
		_bleed(_at, who.camera.global_position, 0.5)
		frighten(who.global_position, 1.0)
	who.struck.emit(self)


func startle() -> void:
	frighten(_at + ahead(), 1.0)


## Something bigger has eaten it.
func taken(by: Node3D) -> void:
	SpearBits.blood(self, _at, clampf(metres, 0.3, 1.4))
	SpearBits.scales(self, _at, _at - by.global_position, 0.7)
	end()


## It is gone.
func end() -> void:
	if fight:
		fight.let_go_all()
	over.emit()
	queue_free()


# ---------------------------------------------------------------- spears

## Where something going from one point to the other, this thick, goes into it. Nothing if it misses. Otherwise
## at: the point in the world. far: metres on the way there. along: 0 at the nose to 1 at the tail. part: head body or tail (which is any fin as well).
func where_hit(from: Vector3, to: Vector3, radius: float) -> Dictionary:
	var long := from.distance_to(to)
	var near := Geometry3D.get_closest_point_to_segment(_at, from, to)
	if near.distance_to(_at) > metres * 0.56 + radius:
		return {}
	var back := _now.affine_inverse()
	var a := back * from
	var b := back * to
	var steps := maxi(ceili(long / 0.025), 1)
	for i in steps + 1:
		var k := float(i) / steps
		var p := a.lerp(b, k)
		var t := p.z / metres + 0.5
		if t < -0.01 or t > 1.02:
			continue
		var fat := _shape(t)
		var wide := _half.x * fat.x + radius * 0.7
		var high := _half.y * fat.y + radius
		if absf(p.x) > wide or absf(p.y) > high * 1.35:
			continue
		var part := &"head" if t < HEAD else (&"tail" if t > TAIL else &"body")
		if absf(p.y) > _half.y * fat.y * 1.02 + radius * 0.35:
			if absf(p.y) > high * (1.35 if t > 0.25 and t < 0.80 else 1.0): # over its back there is nothing but fins, and further on nothing at all
				continue
			part = &"tail"
		return {"at": from.lerp(to, k), "far": long * k, "along": clampf(t, 0.0, 1.0), "part": part}
	return {}


## How thick and how tall it is along its length, out of 1.
func _shape(t: float) -> Vector2:
	if t < 0.34:
		var k := sqrt(clampf(t / 0.34, 0.0, 1.0))
		return Vector2(k, lerpf(0.30, 1.0, k))
	if t < 0.58:
		return Vector2.ONE
	if t < 0.84:
		var k := (t - 0.58) / 0.26
		return Vector2(lerpf(1.0, 0.25, k), lerpf(1.0, 0.26, k))
	return Vector2(0.15, lerpf(0.45, 1.0, (t - 0.84) / 0.16)) # the tail stands up


## How hard a spear has to hit to go in, where 1 is a pole spear at full draw, straight out of the hand.
func toughness() -> float:
	var need := 0.10 + TOUGH * minf(kilos, 25.0) + 0.011 * maxf(kilos - 25.0, 0.0)
	return need


## A spear has got to it. Gives back  clean  dead at once,  on  it fights,  tore  it is off again and bleeds,  glance  it bounced.
func speared(shaft: SpearShaft, where: Dictionary, power: float) -> StringName:
	var who := shaft.player
	var from := who.camera.global_position
	var part: StringName = where.part
	var hunt := Hunt.of(self)
	if hunt:
		hunt.spook(lives_at, 0.12)
	if mood == Mood.DEAD:
		_take_line(shaft, 1.0)
		return &"clean"
	if kilos < 1.0: # small ones are done for wherever you hit them
		part = &"head"
	var need := toughness() * (0.75 if part == &"head" else 1.0)
	if power < need and part != &"tail":
		SpearBits.scales(self, where.at, -ahead(), 0.8)
		WorldSounds.play_at(&"spear_hit_fish", where.at, -14.0, 1.35)
		_call_the_others(from)
		frighten(from, 1.0)
		body.set(&"_sting", 0.6)
		return &"glance"
	SpearBits.scales(self, where.at, (where.at as Vector3) - from, clampf(metres, 0.3, 1.4))
	_call_the_others(from)
	if part == &"tail":
		_bleed(where.at, from, 0.7)
		if hunt:
			hunt.smell(where.at, 0.2)
		frighten(from, 1.6)
		return &"tore"
	if part == &"head":
		WorldSounds.play_at(&"spear_hit_fish", where.at, -8.0, 0.9)
		body.set(&"_sting", 0.7)
		_die()
		_take_line(shaft, 1.0)
		return &"clean"
	_bleed(where.at, from, 1.0)
	if hunt:
		hunt.smell(where.at, 0.5)
	_take_line(shaft, lerpf(1.0, 0.62, smoothstep(0.45, TAIL, where.along))) # the further back, the weaker the hold
	return &"on"


func _take_line(shaft: SpearShaft, holds: float) -> void:
	if fight == null:
		fight = SpearFight.new(self)
	if mood != Mood.DEAD:
		mood = Mood.ON
	fight.add(shaft, holds)
	shaft.lodge(self)


## This line has come out of it.
func lose(shaft: SpearShaft, torn: bool) -> void:
	if fight:
		fight.drop(shaft)
	shaft.shake_off()
	if torn:
		_bleed(shaft.point(), shaft.player.camera.global_position, 0.9)
		SpearBits.scales(self, shaft.point(), ahead(), 0.6)
		var hunt := Hunt.of(self)
		if hunt:
			hunt.smell(_at, 0.4)
	if fight and fight.lines.is_empty():
		fight = null
		off_the_line.emit()
		if mood != Mood.DEAD:
			mood = Mood.ABOUT
			fear = 0.0
			frighten(shaft.player.global_position, 1.8)


func _die() -> void:
	mood = Mood.DEAD
	body.die()
	_speed *= 0.4
	_turn = 0.0
	fear = 0.0


func _bleed(where: Vector3, from: Vector3, how_much: float) -> void:
	body.hit_by(where, from)
	SpearBits.blood(self, where, clampf(metres, 0.3, 1.5) * how_much)
	bleeding = maxf(bleeding, 9.0 * how_much)


func _call_the_others(from: Vector3) -> void:
	for f in pack:
		if is_instance_valid(f) and f != self:
			f.frighten(from, 1.0)


# ---------------------------------------------------------------- being afraid

## Sends it off, away from there.
func frighten(from: Vector3, how_much := 1.0) -> void:
	if mood in [Mood.ON, Mood.DEAD]:
		return
	fear = maxf(fear, how_much)
	var off := _at - from
	off.y *= 0.35
	if off.length() < 0.05:
		off = -ahead()
	off = off.normalized()
	mood = Mood.FLEEING
	_round_for = 0.0
	_side = 1.0 if randf() < 0.5 else -1.0
	var far := 7.0
	match way.does as StringName:
		&"ledge":
			_until = 5.0
			if hole.is_finite():
				_goal = hole
				return
			far = 9.0
		&"pack":
			far = 24.0
			_until = randf_range(4.5, 7.0)
		&"hang":
			far = randf_range(9.0, 13.0)
			_until = 2.2
		&"cruise":
			far = 15.0
			_until = randf_range(3.5, 5.0)
		&"round":
			far = 13.0
			_until = randf_range(5.0, 7.0)
		&"deep":
			far = 9.0
			_until = 3.5
		_:
			far = randf_range(1.6, 3.6)
			_until = randf_range(1.2, 2.2)
	_goal = _way_out(off, far)


## The way with the most room, out of those that lead off.
func _way_out(off: Vector3, far: float) -> Vector3:
	var best := _at + off * far
	var most := -1.0
	for turned: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var to := off.rotated(Vector3.UP, turned)
		var room := _room(to, far) * (1.0 - absf(turned) * 0.25)
		if room > most:
			most = room
			best = _at + to * maxf(room - metres * 0.7, 0.3)
	return best


func _room(to: Vector3, far: float) -> float:
	var hit := _ray(_at, _at + to * far)
	return far if hit.is_empty() else _at.distance_to(hit.position)


## A noise, close by or not so close. loud from 0 to 1.
func heard(where: Vector3, loud: float) -> void:
	if mood in [Mood.ON, Mood.DEAD]:
		return
	var far := _at.distance_to(where)
	var reach := 3.0 + 13.0 * loud
	if far > reach:
		return
	fear += loud * (1.0 - far / reach) * 2.2 * clampf(float(way.shy) / 3.0, 0.3, 1.4)
	if fear > 1.0 and mood != Mood.FLEEING and mood != Mood.HIDING:
		frighten(where)


## Who is about, how close, and how they go about it.
func _mind_the_people() -> void:
	_who = null if mood != Mood.LOOKING else _who
	_worry = 0.0
	var hunt := Hunt.of(self)
	var been := hunt.spooked(lives_at) if hunt else 0.0
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var eyes := p.camera.global_position
		var off := _at - eyes
		var far := off.length()
		if far > SEES:
			continue
		var limit := comfort(p, off / maxf(far, 0.01), been)
		var close := limit / maxf(far, 0.1)
		if close > _worry:
			_worry = close
			if mood != Mood.LOOKING:
				_who = p
	if _worry > 1.0:
		fear += LOOKS * (0.9 + 4.5 * (_worry - 1.0))
		if _worry > 1.5:
			fear = maxf(fear, 1.01)
	else:
		fear = maxf(fear - LOOKS * 0.16, 0.0)
	if fear > 1.0 and mood in [Mood.ABOUT, Mood.LOOKING] and _who:
		frighten(_who.camera.global_position)


## How close it lets this person come before it minds. "to_it" is the way from them to the fish.
func comfort(p: Player, to_it: Vector3, been := 0.0) -> float:
	var nerves := Nerves.of(p)
	var moves := p.velocity
	var far := float(way.shy)
	if p.mode != Player.Mode.SWIM: # somebody on a deck or on a rock is only a shape over the water
		return far * 0.55 * (0.7 + 0.12 * minf(moves.length(), 5.0))
	var k := 0.42 + 0.11 * minf(moves.length(), 5.0) + 0.19 * maxf(moves.dot(to_it), 0.0) + 0.45 * nerves.loud + 0.5 * been
	if nerves.still > 2.0:
		k *= 0.55
	return far * clampf(k, 0.2, 2.8)


## Someone lies on the bottom and doesn't move. What is that?
func _wonder(delta: float) -> void:
	_until_nosy -= delta
	if _until_nosy > 0.0 or mood != Mood.ABOUT or fear > 0.3 or leaving:
		return
	_until_nosy = 1.0
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var nerves := Nerves.of(p)
		var far := _at.distance_to(p.camera.global_position)
		if not nerves.lying or nerves.still < 3.0 or far > 20.0:
			continue
		if randf() < 0.13 * float(way.nosy) * (1.0 + minf(nerves.still / 12.0, 1.5)):
			mood = Mood.LOOKING
			_who = p
			_until = randf_range(9.0, 14.0)
			_side = 1.0 if randf() < 0.5 else -1.0
			for f in pack: # a pack comes together
				if is_instance_valid(f) and f != self and f.mood == Mood.ABOUT:
					f.mood = Mood.LOOKING
					f._who = p
					f._until = _until + randf()
					f._side = _side
			return


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	_then = _now
	_clock += delta
	_until -= delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look += LOOKS
		_look_about()
	if bleeding > 0.0 and mood != Mood.DEAD:
		bleeding -= delta
		_until_drop -= delta
		if _until_drop <= 0.0:
			_until_drop = randf_range(0.7, 1.2)
			SpearBits.blood(self, _at, 0.35 * clampf(metres, 0.3, 1.2))
	match mood:
		Mood.ON:
			fight.step(delta)
		Mood.DEAD:
			if is_on():
				fight.step(delta)
			else:
				_float_up(delta)
		Mood.FLEEING: _flee(delta)
		Mood.HIDING: _hide_away(delta)
		Mood.LOOKING: _look_at_them(delta)
		_: _go_about(delta)
	_place()
	global_transform = _now
	body.driven(_speed, _turn, _fright)


func _process(_delta: float) -> void:
	body.global_transform = seen()


func _place() -> void:
	_now = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, _roll)), _at)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 16))


## What is under it, and is there something in its way?
func _look_about() -> void:
	if mood in [Mood.ABOUT, Mood.LOOKING, Mood.HIDING]:
		_mind_the_people()
	_wonder(LOOKS)
	var down := _ray(_at + Vector3.UP * 0.2, _at + Vector3.DOWN * 7.0)
	_floor = (down.position as Vector3).y if not down.is_empty() else -11.0
	if mood == Mood.DEAD or _speed < 0.05:
		return
	var nose := ahead()
	var far := metres * 0.6 + _speed * 0.75
	var hit := _ray(_at, _at + nose * far)
	_by_rock = not hit.is_empty() or _at.y - _floor < metres
	if hit.is_empty() or _at.distance_to(_goal) < _at.distance_to(hit.position):
		return
	var best := Vector3.UP
	var most := -1.0
	var wants := (_goal - _at).normalized()
	var right := nose.cross(Vector3.UP).normalized()
	for to: Vector3 in [nose.rotated(Vector3.UP, 0.7), nose.rotated(Vector3.UP, -0.7), right, -right, (nose + Vector3.UP).normalized(), (nose + Vector3.DOWN).normalized(), Vector3.UP]:
		var room := _room(to, far * 1.6) / (far * 1.6) + 0.45 * to.dot(wants)
		if room > most:
			most = room
			best = to
	_round_it = best
	_round_for = clampf(far * 0.8 / maxf(_speed, 0.4), 0.25, 1.2)


## One step towards a goal, along its own nose. Gives back how far off it still is.
func _swim(goal: Vector3, fast: float, hurry: float, delta: float) -> float:
	var to := goal - _at
	var far := to.length()
	_round_for = maxf(_round_for - delta, 0.0)
	var toward := _round_it if _round_for > 0.0 else to / maxf(far, 0.001)
	turn_to(toward, hurry, delta)
	var miss := ahead().angle_to(toward)
	var pace := fast * lerpf(0.22, 1.0, smoothstep(1.7, 0.4, miss))
	if _round_for <= 0.0:
		pace = minf(pace, far * 1.8 + 0.01)
	var dash := float(way.dash)
	_speed = move_toward(_speed, pace, (dash * 3.0 if hurry > 1.0 else maxf(dash * 0.30, 0.6)) * delta) if pace > _speed else lerpf(_speed, pace, 1.0 - exp(-(3.0 if hurry > 1.0 else 1.8) * delta))
	go(ahead() * _speed * delta)
	return far


## Turns it towards that way.
func turn_to(toward: Vector3, hurry: float, delta: float) -> void:
	var flat := Vector2(toward.x, toward.z).length()
	var most := float(way.nimble) * hurry
	var miss := wrapf(atan2(-toward.x, -toward.z) - _yaw, -PI, PI) if flat > 0.05 else 0.0
	_turn = move_toward(_turn, clampf(miss * 3.2, -most, most), most * 6.0 * delta)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_pitch = lerpf(_pitch, clampf(atan2(toward.y, maxf(flat, 0.05)), -0.75, 0.75), 1.0 - exp(-3.5 * hurry * delta))
	_roll = lerpf(_roll, clampf(-_turn * _speed * 0.05, -0.5, 0.5), 1.0 - exp(-5.0 * delta))
	_place()


## Moves it, but not through rock, sand, a hull or the surface.
func go(step: Vector3) -> void:
	var long := step.length()
	if long > 0.0001 and (_by_rock or long > 0.04):
		var hit := _ray(_at, _at + step + step / long * metres * 0.30)
		if not hit.is_empty():
			step = step.slide(hit.normal) * 0.7 + (hit.normal as Vector3) * 0.006
			if not _ray(_at, _at + step * 1.5).is_empty():
				step = (hit.normal as Vector3) * 0.006
	_at += step
	keep_in_the_water()


func keep_in_the_water() -> void:
	var tall := _half.y * 1.3
	_at.y = maxf(_at.y, _floor + tall)
	_at.y = minf(_at.y, Sea.height_at(_at.x, _at.z) - tall - 0.08)


func shift(by: Vector3) -> void:
	_at += by
	keep_in_the_water()


## Dead and loose: belly up, and slowly to the top.
func _float_up(delta: float) -> void:
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-1.5 * delta))
	_turn = 0.0
	_roll = lerpf(_roll, PI * 0.92 * _side, 1.0 - exp(-0.7 * delta))
	_pitch = lerpf(_pitch, sin(_clock * 0.6) * 0.1, 1.0 - exp(-0.8 * delta))
	_at += ahead() * _speed * delta + Vector3.UP * 0.12 * delta
	var drift := Drift.of(self)
	if drift:
		_at += Vector3(drift.flow.x, 0.0, drift.flow.y) * 0.3 * delta
	keep_in_the_water()


# ---------------------------------------------------------------- frightened

func _flee(delta: float) -> void:
	_fright = lerpf(_fright, 0.55, 1.0 - exp(-8.0 * delta))
	var far := _swim(_goal, float(way.dash), 2.6, delta)
	if (way.does as StringName) == &"ledge" and hole.is_finite() and far < metres * 0.6:
		mood = Mood.HIDING
		var hunt := Hunt.of(self)
		_until = randf_range(9.0, 16.0) * (1.0 + (hunt.spooked(lives_at) if hunt else 0.0))
		return
	if _until <= 0.0 or far < metres * 0.8:
		fear = 0.45
		mood = Mood.ABOUT
		_until = randf_range(1.0, 3.0)
		match way.does as StringName:
			&"hang", &"deep": # it lives here now, unless that takes it too far from where its kind belongs
				home = home.lerp(_at, 0.75)
			&"pack", &"round": # on with the round, from the far side
				_next = _nearest_round(_at)
			&"small":
				_goal = home


## At the back of its hole, until things have been quiet for a while.
func _hide_away(delta: float) -> void:
	_fright = lerpf(_fright, 0.0, 1.0 - exp(-2.0 * delta))
	_swim(hole, 0.5, 1.0, delta)
	if _worry > 0.75:
		_until = maxf(_until, 4.0)
	if _until <= 0.0:
		mood = Mood.ABOUT
		_until = randf_range(3.0, 6.0)
		_goal = home


# ---------------------------------------------------------------- when nobody bothers it

func _go_about(delta: float) -> void:
	_fright = lerpf(_fright, 0.0, 1.0 - exp(-1.5 * delta))
	if leaving:
		_swim(_goal, maxf(float(way.pace) * 1.5, 1.4), 1.0, delta)
		return
	match way.does as StringName:
		&"ledge": _sit(delta)
		&"pack": _rush_past(delta)
		&"hang": _hang(delta)
		&"cruise": _cruise(delta)
		&"round": _go_round(delta)
		&"deep": _keep_low(delta)
		_: _flit(delta)


## Under its ledge, looking out. Now and then it comes out a little way, and goes in again backwards if it can.
func _sit(delta: float) -> void:
	if _until <= 0.0:
		if _goal.distance_to(home) < 0.2 and fear < 0.2:
			_goal = home + _out_of_the_hole() * randf_range(1.0, 2.3) + Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.4), randf_range(-0.5, 0.5))
			_until = randf_range(3.5, 7.0)
		else:
			_goal = home
			_until = randf_range(5.0, 12.0)
	if fear > 0.45 and _goal != home: # it has seen you, and edges back
		_goal = home
		_until = randf_range(4.0, 7.0)
	var far := _at.distance_to(_goal)
	if far > metres * 0.35:
		_swim(_goal, float(way.pace), 1.0, delta)
	else:
		_hover(_facing_out(), delta)


func _out_of_the_hole() -> Vector3:
	if hole.is_finite() and hole.distance_to(home) > 0.2:
		return Vector3(home.x - hole.x, 0.0, home.z - hole.z).normalized()
	return Vector3(sin(_clock * 0.05), 0.0, cos(_clock * 0.05))


func _facing_out() -> Vector3:
	if _who and _worry > 0.35:
		return _who.camera.global_position - _at
	return _out_of_the_hole()


## Hangs on one spot and turns slowly to face that way. "drift" is a slow push, for going backwards.
func _hover(toward: Vector3, delta: float, drift := Vector3.ZERO) -> void:
	_speed = lerpf(_speed, drift.length(), 1.0 - exp(-2.0 * delta))
	toward.y *= 0.4
	turn_to(toward.normalized() if toward.length() > 0.05 else ahead(), 0.45, delta)
	go((drift + Vector3(sin(_clock * 0.7), sin(_clock * 0.9 + 1.0), cos(_clock * 0.6)) * 0.03) * delta)


## A pack goes by in a rush, one in front and the others in a loose wedge behind, and comes round again.
func _rush_past(delta: float) -> void:
	var first := _leader()
	if first == self or first == null:
		if rounds.is_empty():
			rounds = [home]
		_goal = rounds[_next % rounds.size()]
		_rush = maxf(_rush - delta, 0.0)
		if _until <= 0.0:
			_until = randf_range(9.0, 15.0)
			_rush = 3.2
		var fast := float(way.pace) * (1.9 if _rush > 0.0 else 1.0)
		if _swim(_goal, fast + 1.0, 1.0, delta) < 3.0:
			_next = (_next + 1) % rounds.size()
		return
	if _slot == Vector3.ZERO:
		var n := maxi(pack.find(self), 1)
		_slot = Vector3((n % 2 * 2 - 1) * (0.55 + 0.35 * n), randf_range(-0.6, 0.6), 0.75 * n) * metres * 1.15
	var there := first._now * (_slot + Vector3(sin(_clock * 0.8), sin(_clock * 0.55) * 0.6, cos(_clock * 0.7)) * metres * 0.25)
	var gap := _at.distance_to(there)
	_swim(there + first.ahead() * 2.0, clampf(first._speed + (gap - 0.3) * 0.9, 0.6, float(way.dash) * 0.8), 1.4, delta)


## The first of the pack that is still free.
func _leader() -> WildFish:
	for f in pack:
		if is_instance_valid(f) and f.mood == Mood.ABOUT:
			return f
	return null


## Dead still, side on or nose on, with an eye on you. It keeps the same water between you and it.
func _hang(delta: float) -> void:
	var drift := Vector3.ZERO
	var toward := Vector3(sin(_clock * 0.04 + _side), 0.0, cos(_clock * 0.04 + _side))
	if _who and _worry > 0.4:
		var off := _at - _who.camera.global_position
		toward = -off
		if _worry > 0.85:
			off.y *= 0.2
			drift = off.normalized() * clampf((_worry - 0.75) * 1.6, 0.1, 0.9)
	elif _at.distance_to(home) > 1.5:
		_swim(home, float(way.pace), 1.0, delta)
		return
	_hover(toward, delta, drift)


## Round and round something that floats, a little way under it.
func _cruise(delta: float) -> void:
	if not is_instance_valid(about):
		leaving = true
		_goal = _at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 70.0 + Vector3.DOWN * 3.0
		return
	var middle := about.global_position
	var out := _at - middle
	var ring := 2.6 + 1.7 * (0.5 + 0.5 * sin(_clock * 0.11 + home.x)) + (3.0 if about is Ship else 0.0)
	var a := atan2(out.z, out.x) + _side * clampf(2.6 / ring, 0.3, 0.9)
	_goal = Vector3(middle.x + cos(a) * ring, -1.35 - 0.6 * sin(_clock * 0.23 + home.z), middle.z + sin(a) * ring)
	_swim(_goal, float(way.pace) * (1.0 + 0.35 * sin(_clock * 0.31)) + 1.5, 1.0, delta)


## The old giant. From one corner of the reef to the next, with a stop at each to look things over.
func _go_round(delta: float) -> void:
	if rounds.is_empty():
		rounds = [home]
	_goal = rounds[_next % rounds.size()]
	if _until > 0.0 and _at.distance_to(_goal) < metres * 1.3:
		_hover(ahead() + ahead().cross(Vector3.UP) * _side * 0.4, delta, ahead() * 0.12)
	elif _swim(_goal, float(way.pace), 1.0, delta) < metres * 1.1:
		if _until < -1.0:
			_until = randf_range(3.0, 7.0)
			return
		_next = (_next + 1) % rounds.size()
		_until = -5.0
	if _until <= -1.0 and _until > -4.0:
		_until = -5.0


func _nearest_round(to: Vector3) -> int:
	var best := 0
	for i in rounds.size():
		if rounds[i].distance_to(to) < rounds[best].distance_to(to):
			best = i
	return best


## Low down, slowly, not far from the others.
func _keep_low(delta: float) -> void:
	if _until <= 0.0 or _at.distance_to(_goal) < 0.4:
		_until = randf_range(6.0, 12.0)
		var off := Vector2.from_angle(randf() * TAU) * randf_range(0.8, 3.2)
		_goal = home + Vector3(off.x, randf_range(-0.3, 0.7), off.y)
	if fear > 0.4 and _who:
		var off := _at - _who.camera.global_position
		off.y = -0.3
		_goal = _at + off.normalized() * 2.0
	_swim(_goal, float(way.pace) * (1.8 if fear > 0.4 else 1.0), 1.0, delta)


func _flit(delta: float) -> void:
	if _until <= 0.0:
		_until = randf_range(1.0, 4.5)
		var off := Vector2.from_angle(randf() * TAU) * randf_range(0.1, 1.5)
		_goal = home + Vector3(off.x, randf_range(-0.35, 0.55), off.y)
	if _at.distance_to(_goal) > metres * 0.6:
		_swim(_goal, float(way.pace) * 1.8, 1.0, delta)
	else:
		_hover(ahead() + ahead().cross(Vector3.UP) * sin(_clock * 0.4) * 0.5, delta)


## Comes over to whoever lies there, a bit to one side, and has a good look.
func _look_at_them(delta: float) -> void:
	_fright = lerpf(_fright, 0.0, 1.0 - exp(-1.5 * delta))
	if not is_instance_valid(_who) or _until <= 0.0 or not Nerves.of(_who).lying and Nerves.of(_who).still < 0.5:
		mood = Mood.ABOUT
		fear = maxf(fear, 0.25)
		_until = 1.0
		_until_nosy = randf_range(8.0, 16.0)
		return
	var eyes := _who.camera.global_transform
	var close := 0.9 + metres * 1.25 + (0.4 * maxi(pack.find(self), 0) if not pack.is_empty() else 0.0)
	var sees := Vector3(-eyes.basis.z.x, clampf(-eyes.basis.z.y, -0.15, 0.35), -eyes.basis.z.z).normalized()
	var beside := sees.cross(Vector3.UP).normalized() * _side
	_goal = eyes.origin + sees * close + beside * (0.55 * close * sin(_clock * 0.5))
	_goal.y = maxf(_goal.y, _floor + metres * 0.5)
	if (way.does as StringName) in [&"pack", &"cruise"]: # these can't stop. They sweep by, close
		_goal += beside * sin(_clock * 0.9 + maxi(pack.find(self), 0)) * 3.0
		_swim(_goal, 2.0, 1.6, delta)
	elif _at.distance_to(_goal) > 0.55:
		_swim(_goal, clampf(_at.distance_to(_goal) * 0.6, 0.35, 1.3), 1.0, delta)
	else: # side on, so that it can see you with one eye
		_hover(beside + sees * 0.25, delta)
