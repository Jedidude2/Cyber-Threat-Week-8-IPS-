class_name FishFight
extends RefCounted
## One fish against one line. It knows nothing of the sea or the screen: rod_tool.gd says what the person does in each step,
## and moves the fish the way this says.
##
## A fish does one thing after another, and each kind has its own mix. Wind in while it rests, let it go when it runs, hold on
## when it dives, ease off when it jumps, and lean the rod against the way it swims to tire it sooner.

## What a fish can do. pull: how hard, least and most. long: seconds. run: metres a second away from you while you let it.
## side: metres a second across. deep: how far down it goes, 0 the top and 1 the bottom.
const ACTS: Dictionary[StringName, Dictionary] = {
	&"dart": {"pull": Vector2(0.45, 0.80), "long": Vector2(0.5, 1.1), "run": 1.5, "side": 2.4, "deep": 0.25},
	&"run": {"pull": Vector2(0.88, 1.0), "long": Vector2(1.8, 3.2), "run": 5.0, "side": 1.5, "deep": 0.30},
	&"circle": {"pull": Vector2(0.45, 0.62), "long": Vector2(2.2, 4.0), "run": 0.6, "side": 2.8, "deep": 0.35},
	&"dive": {"pull": Vector2(0.60, 0.70), "long": Vector2(2.6, 3.6), "run": 0.5, "side": 0.8, "deep": 1.0},
	&"jump": {"pull": Vector2(0.10, 0.20), "long": Vector2(0.95, 1.25), "run": 0.6, "side": 2.4, "deep": 0.0},
	&"shake": {"pull": Vector2(0.55, 0.70), "long": Vector2(0.9, 1.6), "run": 0.3, "side": 0.9, "deep": 0.15},
	&"plod": {"pull": Vector2(0.72, 0.78), "long": Vector2(4.0, 7.0), "run": 0.9, "side": 0.8, "deep": 0.80},
	&"rest": {"pull": Vector2(0.06, 0.16), "long": Vector2(1.2, 2.4), "run": 0.0, "side": 0.4, "deep": 0.30},
	&"rush": {"pull": Vector2(0.0, 0.04), "long": Vector2(0.9, 1.6), "run": -3.0, "side": 0.8, "deep": 0.25}, # straight at you
}

## tires: seconds of a good fight until it gives up. first: what it does when it feels the hook. acts: what it likes to do, and
## how often. longer: stretches its runs. high: how far it leaps out of the water, in metres. chain: how likely it leaps again at once.
const WAYS: Dictionary[StringName, Dictionary] = {
	&"clownfish": {"tires": 3.0, "first": &"dart", "acts": {&"dart": 4, &"rest": 1}},
	&"mandarinfish": {"tires": 2.6, "first": &"dart", "acts": {&"dart": 3, &"rest": 2}},
	&"butterflyfish": {"tires": 4.0, "first": &"dart", "acts": {&"dart": 4, &"circle": 1, &"rest": 1}},
	&"moorish_idol": {"tires": 5.0, "first": &"dart", "acts": {&"dart": 3, &"circle": 2, &"rest": 1}},
	&"blue_tang": {"tires": 6.0, "first": &"dart", "acts": {&"dart": 5, &"circle": 2, &"rest": 1}},
	&"lionfish": {"tires": 6.0, "first": &"circle", "acts": {&"circle": 3, &"plod": 1, &"rest": 2}},
	&"coral_trout": {"tires": 20.0, "first": &"dive", "acts": {&"dive": 5, &"circle": 2, &"shake": 1, &"rest": 2}},
	&"red_emperor": {"tires": 27.0, "first": &"dive", "acts": {&"dive": 3, &"circle": 3, &"shake": 2, &"rest": 2}},
	&"barracuda": {"tires": 34.0, "first": &"run", "acts": {&"run": 3, &"jump": 3, &"shake": 3, &"circle": 1, &"rest": 1, &"rush": 1}, "high": 0.9, "chain": 0.25},
	&"mahi_mahi": {"tires": 40.0, "first": &"jump", "acts": {&"jump": 4, &"run": 3, &"circle": 2, &"rest": 1, &"rush": 1}, "high": 1.7, "chain": 0.62},
	&"trevally": {"tires": 50.0, "first": &"run", "acts": {&"run": 5, &"circle": 3, &"shake": 1, &"rest": 2}, "longer": 1.55},
	&"maori_wrasse": {"tires": 64.0, "first": &"plod", "acts": {&"plod": 7, &"dive": 1, &"rest": 1}},
}

const SNAPS_AFTER := 0.5 ## seconds too tight
const SLIPS_AFTER := 2.0 ## seconds slack
const SLACK := 0.14 ## below this the line is slack
const REEF_AFTER := 2.3 ## seconds of diving unchecked until it is in the rocks
const THROWN_AFTER := 0.42 ## seconds of holding on hard while it is in the air

var kind := &""
var kilos := 1.0
var force := 0.6 ## how hard it can pull, for its kind and its size
var wind := 2.4 ## metres of line a second that you get back from it when it rests

var act := &"rest"
var spirit := 1.0 ## 1 is fresh and 0 is done
var tight := 0.35 ## the line: 0 is slack, 1 is as much as it can take
var pull := 0.0 ## how hard it pulls just now, 0 to 1
var swims := 0.0 ## across, seen from the person: 1 is hard to the right, -1 to the left
var outward := 0.0 ## metres a second away from the person
var across := 0.0 ## metres a second to the right
var deep := 0.2 ## how far down, 0 to 1
var high := 0.0 ## metres above the water, in a leap
var in_air := false
var over := &"" ## how it got away: snapped, slipped, reef or thrown. Nothing while it is on
var started := false ## it has just begun something new

var _left := 0.0
var _long := 1.0
var _hard := 0.5
var _side := 1.0
var _clock := 0.0
var _strain := 0.0
var _slack := 0.0
var _sunk := 0.0
var _shaken := 0.0
var _way: Dictionary


func _init(what: StringName, weighs: float) -> void:
	kind = what
	kilos = weighs
	_way = WAYS[what]
	var one := Species.ALL[what]
	var big := kilos / (one.kilos as Vector3).y
	force = clampf((0.42 + 0.62 * pow(float(one.fight), 0.6)) * pow(big, 0.10), 0.35, 1.12)
	wind = lerpf(3.0, 1.7, clampf(kilos / 25.0, 0.0, 1.0))
	_side = 1.0 if randf() < 0.5 else -1.0
	_begin(_way.first)


func is_small() -> bool:
	return Species.ALL[kind].home == &"tank"


## Has it given up? Then it only has to be wound in.
func is_done() -> bool:
	return spirit <= (0.45 if is_small() else 0.0)


## One step. hold: the person winds. against: how well they lean the other way, -1 to 1. room: metres of line left on the
## reel. drag: how fast the person moves away from it, in metres a second.
func step(delta: float, hold: bool, against: float, room: float, drag: float) -> void:
	_clock += delta
	started = false
	_left -= delta
	if _left <= 0.0:
		_begin(_next())
	var how := ACTS[act]
	var part := clampf(1.0 - _left / _long, 0.0, 1.0)
	var fresh := lerpf(0.40, 1.0, spirit)
	var shape := smoothstep(0.0, 0.12, part) * (1.0 - 0.35 * smoothstep(0.80, 1.0, part))
	var now := _hard * force * fresh * shape
	if act == &"shake": # it throws its head from side to side
		now *= 0.72 + 0.38 * sin(_clock * 21.0)
	pull = lerpf(pull, now, 1.0 - exp(-9.0 * delta))

	in_air = act == &"jump" and part > 0.08 and part < 0.92
	high = float(_way.get("high", 0.8)) * lerpf(0.6, 1.0, spirit) * 4.0 * part * (1.0 - part) if act == &"jump" else 0.0

	var empty := room < 1.0 and act != &"rush"
	var want := (0.42 + 0.80 * pull) if hold else (0.10 + 0.40 * pull)
	if act == &"rush":
		want = 0.30 if hold else 0.03
	elif in_air:
		want = 0.74 if hold else 0.22
	if empty and not hold and pull > 0.3: # it is at the end of the line
		want += 0.62
	want += clampf(drag * 0.10, -0.15, 0.35)
	tight = maxf(lerpf(tight, want, 1.0 - exp(-(5.5 if want > tight else 4.5) * delta)), 0.0)

	var speed := float(how.run) * (0.55 + 0.45 * spirit)
	outward = speed * (pull if act != &"rush" else 1.0)
	if hold:
		outward = minf(outward, 0.0) - wind * clampf(1.0 - pull / 0.80, -0.35, 1.0)
	elif empty:
		outward = minf(outward, 0.0)
	across = lerpf(across, _side * float(how.side) * lerpf(0.35, 1.0, spirit), 1.0 - exp(-3.5 * delta))
	swims = lerpf(swims, _side * clampf(float(how.side) / 2.0, 0.35, 1.0) * lerpf(0.5, 1.0, spirit), 1.0 - exp(-5.0 * delta))
	deep = lerpf(deep, float(how.deep) * lerpf(0.35, 1.0, spirit), 1.0 - exp(-1.6 * delta))

	var lean := 1.0 + 0.95 * maxf(against, 0.0) + 0.40 * minf(against, 0.0)
	spirit = maxf(spirit - delta / float(_way.tires) * (0.25 + 1.05 * clampf(tight, 0.0, 1.0)) * lean, 0.0)
	_watch(delta, hold, against)


## Does it get away?
func _watch(delta: float, hold: bool, against: float) -> void:
	_strain = _strain + delta if tight >= 1.0 else maxf(_strain - delta * 2.0, 0.0)
	_slack = _slack + delta if tight < SLACK else maxf(_slack - delta * 2.0, 0.0)
	_shaken = _shaken + delta if in_air and hold else maxf(_shaken - delta, 0.0)
	if act == &"dive" and not is_done():
		_sunk += delta / REEF_AFTER * (1.0 if not hold else 0.18 * (1.0 - 0.6 * maxf(against, 0.0)))
	else:
		_sunk = maxf(_sunk - delta * 0.5, 0.0)
	if _strain >= SNAPS_AFTER:
		over = &"snapped"
	elif _slack >= SLIPS_AFTER:
		over = &"slipped"
	elif _shaken >= THROWN_AFTER:
		over = &"thrown"
	elif _sunk >= 1.0:
		over = &"reef"


## How near the line is to parting, 0 to 1.
func strain() -> float:
	return clampf(_strain / SNAPS_AFTER, 0.0, 1.0)


## How near it is to the rocks, 0 to 1.
func sunk() -> float:
	return _sunk


## It has turned at a shore or a hull, and goes the other way.
func turn_back() -> void:
	_side = -_side
	across = _side * absf(across)


## It has seen the raft, or you. Off it goes again with what it has left.
func wake_up(more: float) -> void:
	spirit = minf(spirit + more, 1.0)
	_begin(&"run" if (_way.acts as Dictionary).has(&"run") else _way.first)


func _next() -> StringName:
	if is_done():
		return &"rest"
	if act == &"jump" and randf() < float(_way.get("chain", 0.0)) * spirit:
		return &"jump"
	var acts: Dictionary = _way.acts
	var all := 0.0
	for a: StringName in acts:
		all += _likes(a, acts[a])
	var dice := randf() * all
	for a: StringName in acts:
		dice -= _likes(a, acts[a])
		if dice <= 0.0:
			return a
	return &"rest"


## A tired fish rests more, and none does the same hard thing twice running.
func _likes(a: StringName, usual: float) -> float:
	if a == &"rest":
		return usual * lerpf(3.0, 1.0, spirit) if act != &"rest" else 0.0
	if a == act and a in [&"run", &"dive", &"jump", &"shake", &"rush"]:
		return 0.0
	return usual


func _begin(what: StringName) -> void:
	act = what
	started = true
	var how := ACTS[what]
	var long: Vector2 = how.long
	var hard: Vector2 = how.pull
	_long = randf_range(long.x, long.y) * (float(_way.get("longer", 1.0)) if what == &"run" else 1.0) * lerpf(0.6, 1.0, spirit)
	_left = _long
	_hard = randf_range(hard.x, hard.y)
	if randf() < 0.65:
		_side = -_side
