class_name AdriftBoat
extends Ship
## A boat with nobody at the wheel: it floats, can be stood on, towed and pumped out. A fishing boat with a dead motor, a skiff, a
## door on two drums, or a big barge.
##
## In its scene the water is at height 0 while it is dry, and the bow points to -z. It is a Ship, so people and loose things go
## along with it, and push() moves it as it moves the raft. Put it somewhere with  put_at(where, facing).
##   anchored       a bucket on a rope holds it about where it is. set_free() before you tow it, hold_here() when you let go
##   water          how full it is, 0 to 1. It lies lower and leans more with it. At 1 it goes down
##   bail(much)     takes some of that out                    tell it  tight = true  for one that never leaks
## Rock and sand stop it, and so does the raft, which it can lie against.

signal low(how: int) ## 1 is half full, 2 is nearly full
signal went_down ## too much water. It is on its way to the bottom
signal has_gone ## and now it is out of sight

const EASY := 1.7 ## metres a second. Any faster and the sea comes in over the bow
const FAST_IN := 0.0125 ## how much comes in each second at one metre a second more than that
const ROUGH_IN := 0.010 ## and in a sea twice as rough as a breeze
const SEEP := 0.00055 ## and all the time, through the seams
const GOES_DOWN := 11.0 ## seconds from the first gurgle until it is gone
const FAR := 260.0 ## metres. Further off than this it hardly has to move

@export var title := "boat"
@export var long := 6.0
@export var wide := 2.2
@export var deck_height := 0.3 ## where you stand, above the water
@export var rim := 0.8 ## how high its sides are
@export var kilos := 800.0
@export var carries := 1100.0 ## kilos of water when it is full
@export var sinks_by := 0.5 ## how much lower it lies then
@export var rest_lean := Vector2.ZERO ## how it lies in still water. x leans the right side up, y leans the stern up
@export var tight := false ## no water gets in
@export var drags := 1.0 ## how hard the water holds it, next to a raft of that size
@export var steady := 1.0 ## how little it leans when somebody walks about on it
@export var inside: Node3D ## the water in it, if you can see that. It rises from "floor_low" to "floor_high"
@export var floor_low := 0.05
@export var floor_high := 0.6
@export var bow := Vector3(0, 0.8, -3.0) ## where a line is made fast

var water := 0.0
var going_down := false
var gone := false

var _said := 0
var _going := 0.0
var _until_splash := 0.0
var _leak: AudioStreamPlayer3D
var _until_gulp := 0.0
var _slow := 0
var _berth := Vector2.INF # where people ashore are pulling it to
var _berth_yaw := 0.0


func _ready() -> void:
	sync_to_physics = false
	process_physics_priority = -100 # after the sea, before the people
	collision_layer = 2
	collision_mask = 1
	_afloat = true
	_lift.resize(9)
	_lift.fill(-99.0)
	_weather = get_node_or_null(^"/root/Weather")
	deck.ship = self
	deck.half = Vector2(wide, long) / 2.0
	(deck as BoatDeck).boat = self
	add_to_group(&"adrift_boats")
	_shape_hull()
	_weigh()
	put_at(Vector2(global_position.x, global_position.z), global_rotation.y)


func _physics_process(delta: float) -> void:
	_slow += 1
	if _slow % 6 and _is_far():
		return
	if _is_far():
		delta *= 6.0
	_before = global_transform
	_clock += delta
	_tick += 1
	if _tick % 30 == 0:
		_weigh()
	if _berth.is_finite() and not going_down:
		_warp_in(delta)
	if going_down:
		_go_down(delta)
	else:
		_go(delta)
		_take_on_water(delta)
	if not gone:
		_float(delta)


## People ashore warp it in to its berth and make it fast there, a little at a time.
func lie_in(at: Vector2, facing: float) -> void:
	_berth = at
	_berth_yaw = facing
	swing = minf(swing, 1.0)
	tight = true # and somebody sees to the leak


func _warp_in(delta: float) -> void:
	var off := _berth - _spot
	lie_at(_spot + off.limit_length(1.5), rotate_toward(_yaw, _berth_yaw, 0.35) if off.length() < 9.0 else _yaw)
	if water > 0.05:
		water = move_toward(water, 0.05, delta * 0.004)


func _is_far() -> bool:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.ship == self or Vector2(who.global_position.x, who.global_position.z).distance_to(_spot) < FAR:
			return false
	return true


# ---------------------------------------------------------------- what a ship has to answer

## Is this spot, measured from the boat, over its deck?
func covers(p: Vector3, spare := 0.0) -> bool:
	return absf(p.x) < wide / 2.0 + spare and absf(p.z) < long / 2.0 + spare and p.y > -1.2 and p.y < deck_height + 6.0


func is_over_deck(point: Vector3) -> bool:
	var p := to_local(point)
	return covers(p, 0.3) and p.y > minf(deck_height, 0.0) - 0.6


func deck_changed() -> void:
	pass


## How far it is from this point to the nearest part of the boat, level.
func distance_to(point: Vector3) -> float:
	var p := to_local(point)
	return Vector2(maxf(absf(p.x) - wide / 2.0, 0.0), maxf(absf(p.z) - long / 2.0, 0.0)).length()


## Who is standing on it.
func aboard() -> Array[Player]:
	var out: Array[Player] = []
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.ship == self:
			out.append(who)
	return out


func _weigh() -> void:
	_hull = kilos + water * carries
	_balance = Vector2.ZERO
	_cargo = Vector3.ZERO


func _shape_hull() -> void:
	super()
	_drag *= drags
	_edge = PackedVector2Array()
	for i in 7: # points round the outside of it, narrower at the bow
		var z := lerpf(-0.48, 0.46, i / 6.0)
		var half := wide * 0.46 * (1.0 if z > -0.1 else sqrt(clampf((z + 0.5) / 0.4, 0.05, 1.0)))
		_edge.append(Vector2(half, z * long))
		_edge.append(Vector2(-half, z * long))
	_bottom.resize(_edge.size())
	_bottom.fill(-99.0)
	_slope.resize(_edge.size())
	_slope.fill(Vector2.ZERO)


# ---------------------------------------------------------------- the water in it

## Takes this much out, or puts it in if it is less than nothing. 1 is all it can hold.
func bail(much: float) -> void:
	water = clampf(water - much, 0.0, 1.0)
	if water < 0.4:
		_said = 0


## How much comes in just now, in a second. The more there is in it, the lower it lies and the quicker it comes.
func comes_in() -> float:
	if tight:
		return 0.0
	var way := (velocity - _stream()).length()
	var rough := maxf((Sea.calm_at(_spot.x, _spot.y) as float) - 0.9, 0.0)
	return (SEEP + maxf(way - EASY, 0.0) * FAST_IN + rough * ROUGH_IN) * (1.0 + water)


func _take_on_water(delta: float) -> void:
	_hear_the_leak(not tight and water > 0.02)
	if tight:
		return
	water = minf(water + comes_in() * delta, 1.0)
	var way := velocity.length()
	_until_splash -= delta
	if way > EASY and _until_splash <= 0.0 and not _is_far():
		_until_splash = randf_range(0.5, 0.9)
		var hard := clampf((way - EASY) / 1.2, 0.15, 1.0)
		var at := to_global(Vector3(bow.x + randf_range(-0.4, 0.4), 0.15, bow.z * 0.9))
		Bits.splash(self, at, hard)
		WorldSounds.play_at(&"splash_small", at, lerpf(-20.0, -9.0, hard), 0.85)
	if water > 0.5 and _said < 1:
		_said = 1
		low.emit(1)
	elif water > 0.78 and _said < 2:
		_said = 2
		low.emit(2)
	if water >= 1.0:
		sink()


## Where it comes in you can hear it run, deeper as the boat fills.
func _hear_the_leak(on: bool) -> void:
	if on and _leak == null:
		_leak = WorldSounds.loop(&"water_in", self, -20.0, 2.0, 26.0)
	elif not on and _leak:
		_leak.queue_free()
		_leak = null
	if _leak:
		_leak.pitch_scale = lerpf(1.1, 0.85, water)


## Down it goes.
func sink() -> void:
	if going_down:
		return
	going_down = true
	went_down.emit()
	WorldSounds.play_at(&"metal_groan", global_position, -8.0, 1.2)


func _go_down(delta: float) -> void:
	_going += delta
	velocity = velocity.move_toward(Vector2.ZERO, delta * 0.5)
	_push = Vector2.ZERO
	_twist = 0.0
	_until_gulp -= delta
	if _until_gulp <= 0.0 and _going < GOES_DOWN * 0.7:
		_until_gulp = randf_range(0.35, 0.8)
		var at := to_global(Vector3(randf_range(-0.5, 0.5) * wide, 0.0, randf_range(-0.5, 0.5) * long))
		at.y = Sea.height_at(at.x, at.z)
		Bits.splash(self, at, 0.7)
		WorldSounds.play_at(&"bubbles", at, -8.0, 0.8)
	if _going > GOES_DOWN:
		gone = true
		has_gone.emit()


# ---------------------------------------------------------------- lying against the raft

func _meet_land(how_heavy: float, turning: float, delta: float) -> void:
	super(how_heavy, turning, delta)
	for other: Node in get_tree().get_nodes_in_group(&"adrift_boats") + [Drift.of(self).ship if Drift.of(self) else null]:
		if other and other != self and (other as Ship)._centre().distance_to(_centre()) < deck.half.length() + (other as Ship).deck.half.length() + 0.6:
			_touch(how_heavy, turning, delta)
			return


## It feels for other hulls with its own solid shapes. Both of them give way, the lighter one more.
func _touch(how_heavy: float, turning: float, delta: float) -> void:
	collision_mask = 2
	_probe.from = global_transform
	_probe.motion = Vector3(velocity.x, 0.0, velocity.y) * delta
	_probe.margin = 0.03
	_probe.max_collisions = 16
	_probe.recovery_as_collision = true
	var hit := PhysicsServer3D.body_test_motion(get_rid(), _probe, _knock)
	collision_mask = 1
	if not hit:
		return
	var best := -1
	var most := -INF
	var deep := 0.0
	var n := Vector2.ZERO
	for i in _knock.get_collision_count():
		var other := instance_from_id(_knock.get_collider_id(i)) as Ship
		if other == null or other is Visitor or other is Plot:
			continue
		var up := _knock.get_collision_normal(i)
		var point := _knock.get_collision_point(i)
		var away := Vector2(up.x, up.z)
		if away.length() < 0.5: # on top of it, or under it
			away = _centre() - other._centre()
		away = away.normalized()
		var going := velocity + _whirl(Vector2(point.x, point.z) - _centre())
		var its := other.travel_at(point)
		var into := -(going - Vector2(its.x, its.z)).dot(away) + _knock.get_collision_depth(i)
		if into > most:
			most = into
			best = i
			n = away
			deep = _knock.get_collision_depth(i)
	if best < 0:
		return
	var ship := instance_from_id(_knock.get_collider_id(best)) as Ship
	var at := _knock.get_collision_point(best)
	var r := Vector2(at.x, at.z) - _centre()
	var its_weight := ship.weight() * WET
	var theirs := ship.travel_at(at)
	var closing := -(velocity + _whirl(r) - Vector2(theirs.x, theirs.z)).dot(n)
	var give := 1.0 / how_heavy + pow(_torque(r, n), 2.0) / turning + 1.0 / its_weight
	var knock := n * (maxf(closing, 0.0) * 1.15 + minf(deep, 0.4) * 1.6) / give
	velocity += knock / how_heavy
	spin += _torque(r, knock) / turning
	ship.push(Vector3(at.x, _water, at.z), Vector3(-knock.x, 0.0, -knock.y) / delta)
	var share := its_weight / (its_weight + how_heavy)
	_spot += n * minf(deep * share, 0.8 * delta)
	if closing > 0.45 and _bump_wait <= 0.0:
		_bump_wait = 0.6
		WorldSounds.play_at(&"boat_bump" if WorldSounds.versions(&"boat_bump") > 0 else &"knock", at, lerpf(-20.0, -8.0, clampf(closing / 2.0, 0.0, 1.0)), 0.7)
		bumped.emit(at, closing)


# ---------------------------------------------------------------- up and down, and leaning

func _float(delta: float) -> void:
	var turn := Basis(Vector3.UP, _yaw)
	var out := deck.half * 0.8
	var mean := 0.0
	var sea := 0.0
	var lean := Vector2.ZERO
	var i := 0
	for iz: int in [-1, 0, 1]:
		for ix: int in [-1, 0, 1]:
			var p := turn * Vector3(ix * out.x, 0.0, iz * out.y)
			var h: float = Sea.height_at(_spot.x + p.x, _spot.y + p.z)
			sea += h / 9.0
			h = maxf(h, minf(_lift[i] + DRAFT, h + 0.5)) # it lies on the sand where that is higher
			mean += h / 9.0
			lean += Vector2(ix * h, iz * h)
			i += 1
	lean /= out * 6.0
	_water = sea
	var area := wide * long
	var all := _load
	_aboard = _load.y
	_load = Vector3.ZERO
	_list = (Vector2(all.x, all.z) / (Vector2(maxf(wide / 3.0, 1.0), maxf(long / 3.0, 1.0)) * area * 380.0 * steady)).limit_length(LEAN_MOST)
	var full := smoothstep(0.0, 1.0, water)
	var want_height := mean - water * sinks_by - minf(all.y / (area * 420.0), 0.16)
	var want_tilt := lean + rest_lean * (1.0 + 1.6 * full) - _list
	if going_down: # the stern goes first
		var t := _going / GOES_DOWN
		want_height -= 0.5 * smoothstep(0.0, 0.35, t) + 9.0 * smoothstep(0.25, 1.0, t)
		want_tilt += Vector2(0.25, -0.55) * smoothstep(0.05, 0.6, t)
	var slack := bounce / (1.0 + full * 0.5) # it wallows
	if delta <= 0.0:
		_height = want_height
		_tilt = want_tilt
	else:
		delta = minf(delta, 0.05)
		# On a big swell it goes along with the water, like the raft, or the sea would come up through the deck.
		var heed := smoothstep(0.05, 0.5, Sea.swell) if _last_want.is_finite() and not going_down else 0.0
		var rises := clampf((want_height - _last_want.x) / delta, -6.0, 6.0) * heed if heed > 0.0 else 0.0
		var tips := (Vector2(want_tilt.x - _last_want.y, want_tilt.y - _last_want.z) / delta).limit_length(1.2) * heed if heed > 0.0 else Vector2.ZERO
		_height_speed += ((want_height - _height) * slack * slack - (_height_speed - rises) * slack * 1.7) * delta
		_height += _height_speed * delta
		_tilt_speed += ((want_tilt - _tilt) * slack * slack - (_tilt_speed - tips) * slack * 1.7) * delta
		_tilt += _tilt_speed * delta
	_last_want = Vector3(want_height, want_tilt.x, want_tilt.y)
	var stance := turn * Basis(Vector3.RIGHT, -atan(_tilt.y)) * Basis(Vector3.BACK, atan(_tilt.x))
	global_transform = Transform3D(stance, Vector3(_spot.x, _height, _spot.y))
	if inside:
		inside.visible = water > 0.03
		inside.position.y = lerpf(floor_low, floor_high, water)
		inside.rotation = Vector3(atan(_tilt.y), 0.0, -atan(_tilt.x)) * 0.85 # it stays nearly level while the boat leans


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var p := place()
	return {"x": snappedf(p.x, 0.01), "z": snappedf(p.y, 0.01), "yaw": snappedf(p.z, 0.001), "water": snappedf(water, 0.001), "held": anchored}


func unpack(d: Dictionary) -> void:
	water = Saves.number(d, "water", water, 0.0, 0.95)
	anchored = d.get("held", true) == true
	var here := place()
	put_at(Vector2(Saves.number(d, "x", here.x, -900, 900), Saves.number(d, "z", here.y, -900, 900)), Saves.number(d, "yaw", here.z, -TAU, TAU))
	_weigh()
