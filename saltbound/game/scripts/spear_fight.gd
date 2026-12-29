class_name SpearFight
extends RefCounted
## What goes on between a speared fish and whoever is on the other end of the line. It runs, circles, dives for its hole and
## shakes its head, and in between it has to rest. Haul while it rests and let it have line while it runs, or the point tears
## out. The more it has pulled, the less there is left in it. More than one person can have a line in the same fish.

## power: how hard it pulls. fast: out of its top speed. tires: how much that takes out of it. lasts: seconds, least and most.
const MOVES: Dictionary[StringName, Dictionary] = {
	&"run": {"power": 1.0, "fast": 0.62, "tires": 1.35, "lasts": Vector2(1.4, 2.7)},
	&"dive": {"power": 0.90, "fast": 0.50, "tires": 1.2, "lasts": Vector2(1.4, 2.6)},
	&"circle": {"power": 0.50, "fast": 0.38, "tires": 0.9, "lasts": Vector2(1.8, 3.4)},
	&"shake": {"power": 0.80, "fast": 0.07, "tires": 1.0, "lasts": Vector2(0.5, 1.0)},
	&"rest": {"power": 0.12, "fast": 0.07, "tires": 0.7, "lasts": Vector2(1.5, 2.6)},
}
const HAULS := 1.25 ## metres of line a second, hand over hand, when nothing pulls the other way
const HEAVY := 12.0 ## kilos. One that weighs more than this takes your air
const NEAR := 1.15 ## metres from your hand, and it is yours

var left := 1.0 ## how much fight there is left in it
var move := &"run"
var power := 0.0 ## how hard it pulls just now, about 0 to 1
## One for each spear in it: shaft, who, hand (where the line starts, Vector3), pull (are they hauling?), long (metres of line out),
## most, strain (0 to 1, at 1 it tears), holds (how good the hold is), tight, runs (how fast the line goes out)
var lines: Array[Dictionary] = []

var _fish: WildFish
var _lasts := 20.0 # seconds that one person needs for it, about
var _until := 0.0
var _way := Vector3.FORWARD
var _side := 1.0
var _strong := 0.5


func _init(fish: WildFish) -> void:
	_fish = fish
	var fights: float = Species.ALL[fish.kind].fight if Species.ALL.has(fish.kind) else 0.3
	_lasts = 9.0 + fish.kilos * 1.8 * fights
	_strong = clampf(fights * 0.75 + fish.kilos / 60.0, 0.12, 1.25)
	_side = 1.0 if randf() < 0.5 else -1.0


func add(shaft: SpearShaft, holds: float) -> void:
	var hand := shaft.tail()
	lines.append({"shaft": shaft, "who": shaft.player, "hand": hand, "pull": false, "long": hand.distance_to(_fish.place().origin) + 0.8,
		"most": shaft.line_long + shaft.long * 0.8, "strain": 0.0, "holds": holds * (1.0 if shaft.comes_back else 1.3), "tight": false, "runs": 0.0}) # a gun's shaft has a barb
	if not _fish.is_dead():
		_start(&"run")


func drop(shaft: SpearShaft) -> void:
	lines = lines.filter(func(l: Dictionary) -> bool: return l.shaft != shaft)


func let_go_all() -> void:
	for l in lines.duplicate():
		_fish.lose(l.shaft, false)


func line_of(shaft: SpearShaft) -> Dictionary:
	for l in lines:
		if l.shaft == shaft:
			return l
	return {}


func is_tight() -> bool:
	for l in lines:
		if l.tight:
			return true
	return false


func step(delta: float) -> void:
	var dead := _fish.is_dead()
	if dead:
		left = 0.0
		power = 0.0
		_fish._speed = lerpf(_fish._speed, 0.0, 1.0 - exp(-2.0 * delta))
		_fish._turn = 0.0
		_fish._fright = 0.0
		_fish._roll = lerpf(_fish._roll, PI * 0.5 * _side, 1.0 - exp(-1.2 * delta))
		_fish.shift(Vector3.DOWN * 0.10 * delta)
	else:
		_struggle(delta)
	for l in lines.duplicate():
		if is_instance_valid(l.who):
			_line(l, dead, delta)
	# is it over for one of them?
	for l in lines.duplicate():
		if l.strain >= 1.0:
			_fish.lose(l.shaft, true)
			(l.shaft as SpearShaft).set_meta(&"torn", true)


# ---------------------------------------------------------------- what the fish does

func _struggle(delta: float) -> void:
	var m: Dictionary = MOVES[move]
	_until -= delta
	if _until <= 0.0:
		_choose()
		m = MOVES[move]
	var work := 0.0
	for l in lines:
		work += 0.75 + (0.6 if l.pull else 0.0)
	left = maxf(left - delta * float(m.tires) * work / _lasts, 0.0)
	var life := lerpf(0.28, 1.0, left)
	var beat := 1.0 + 0.16 * sin(_fish.beat())
	power = lerpf(power, float(m.power) * life * _strong * beat, 1.0 - exp(-7.0 * delta))
	var middle := Vector3.ZERO
	for l in lines:
		middle += l.hand
	middle /= maxf(lines.size(), 1.0)
	var here := _fish.place().origin
	var out := here - middle
	var toward := _way
	match move:
		&"circle":
			toward = out.cross(Vector3.UP).normalized() * _side + out.normalized() * 0.25
			toward.y = clampf(sin(_fish._clock * 0.8) * 0.4, -0.3, 0.3)
		&"dive":
			if _fish.hole.is_finite() and here.distance_to(_fish.hole) > 0.4:
				toward = (_fish.hole - here).normalized()
		&"rest":
			toward = _fish.ahead()
			toward.y = 0.0
	if _fish._round_for > 0.0:
		_fish._round_for -= delta
		toward = _fish._round_it
	_fish.turn_to(toward.normalized(), 2.4 if move != &"rest" else 0.7, delta)
	_fish._goal = here + toward * 6.0
	var fast := float(m.fast) * float(_fish.way.dash) * life * (0.72 if is_tight() else 1.0)
	_fish._speed = lerpf(_fish._speed, fast, 1.0 - exp(-4.5 * delta))
	_fish._fright = lerpf(_fish._fright, {&"rest": 0.15, &"shake": 1.0}.get(move, 0.75) * life, 1.0 - exp(-8.0 * delta))
	_fish.go(_fish.ahead() * _fish._speed * delta)


func _start(what: StringName) -> void:
	move = what
	var t: Vector2 = MOVES[what].lasts
	_until = randf_range(t.x, t.y) * (lerpf(1.7, 1.0, left) if what == &"rest" else lerpf(0.7, 1.0, left))
	var middle := Vector3.ZERO
	for l in lines:
		middle += l.hand
	middle /= maxf(lines.size(), 1.0)
	var out := _fish.place().origin - middle
	out.y *= 0.4
	out = out.normalized() if out.length() > 0.05 else _fish.ahead()
	if what == &"run":
		_way = out.rotated(Vector3.UP, randf_range(-0.7, 0.7)) + Vector3.UP * randf_range(-0.25, 0.10)
	elif what == &"dive":
		_way = out * 0.7 + Vector3.DOWN
	elif what == &"circle" and randf() < 0.4:
		_side = -_side
	elif what == &"shake":
		_way = _fish.ahead()


func _choose() -> void:
	if left <= 0.02:
		_start(&"rest")
		return
	var odds := {&"run": 0.08 + 0.34 * left, &"circle": 0.32, &"dive": 0.26 * left, &"shake": 0.20, &"rest": 0.12 + 0.95 * (1.0 - left)}
	odds[move] *= 0.15
	if move == &"rest" and left > 0.25: # rested enough
		odds[&"run"] += 0.35
	var sum := 0.0
	for o: float in odds.values():
		sum += o
	var r := randf() * sum
	for what: StringName in odds:
		r -= odds[what]
		if r <= 0.0:
			_start(what)
			return
	_start(&"circle")


# ---------------------------------------------------------------- one line

func _line(l: Dictionary, dead: bool, delta: float) -> void:
	var who: Player = l.who
	var here := _fish.place().origin
	var gap: Vector3 = here - l.hand
	var far := gap.length()
	var share := power / (1.0 if lines.size() < 2 else 1.6)
	l.runs = 0.0
	if l.pull:
		var ease := clampf(1.0 - share * 1.02, 0.05, 1.0) * (1.7 if dead else (1.25 if left < 0.1 else 1.0)) / (1.0 + _fish.kilos * (0.012 if dead else 0.006))
		l.long = maxf(minf(l.long, far) - HAULS * ease * delta, 0.4)
	elif far > l.long:
		var was: float = l.long
		l.long = minf(far, l.most)
		l.runs = (l.long - was) / delta
	far = maxf(far, 0.001)
	l.tight = far > l.long - 0.05
	if far > l.long:
		_fish.shift(-gap / far * minf(far - l.long, 9.0 * delta))
		if not dead:
			_tow(l, gap / far, share, delta)
	if dead:
		l.strain = 0.0
		return
	var rate := -0.55
	if l.pull and l.tight:
		rate = share * 1.30 - 0.28
	elif l.tight and l.long >= l.most - 0.05:
		rate = share * 0.80 - 0.52
	if move == &"shake" and l.tight:
		rate += 0.10
	l.strain = clampf(l.strain + rate / l.holds * delta, 0.0, 1.0)
	if _fish.kilos > HEAVY and who.needs.under and l.tight: # hanging on to a big one is hard work
		who.needs.give_air(-0.75 * share * delta)
	if l.pull and far < NEAR + _fish.metres * 0.4 and left > 0.32 and _fish.kilos > 2.0 and move == &"rest":
		_start(&"run") # not yet


## The line drags whoever holds it through the water, no faster than the fish goes.
func _tow(l: Dictionary, to: Vector3, share: float, delta: float) -> void:
	var who: Player = l.who
	if who.mode != Player.Mode.SWIM:
		return
	var pulls := minf(share * (2.4 + _fish.kilos * 0.09), 7.0) * (0.55 if l.pull and power < 0.3 else 1.0)
	var fastest := _fish._speed + 0.35
	var now := who.velocity.dot(to)
	if now < fastest:
		who.velocity += to * minf(pulls * (1.0 - maxf(now, 0.0) / fastest) * delta, fastest - now)


## Close enough, and tired enough, to take hold of?
func can_land(l: Dictionary) -> bool:
	var far: float = _fish.place().origin.distance_to(l.hand)
	var reach := NEAR + _fish.metres * 0.4 + (1.1 if (l.who as Player).mode != Player.Mode.SWIM else 0.0)
	return far < reach and (left <= 0.32 or _fish.kilos <= 2.0)
