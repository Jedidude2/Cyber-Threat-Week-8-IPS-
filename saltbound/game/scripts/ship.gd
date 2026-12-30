class_name Ship
extends AnimatableBody3D
## Something that floats, travels and can be walked on. It rides the waves and carries whoever is aboard.
##
## The deck is at height 0 in this scene. Everything you add as a child moves with it.
## What it is made of is the business of its Deck. This script makes any shape of deck float and go.
##
## It has weight, and it goes where it is pushed. Whatever drives it (a paddle, a sail, a rudder) calls push() every
## physics step, with the place where it pushes, so pushing at a corner turns it. Long and narrow goes well forwards and
## badly sideways. With the anchor down it stays where it is and swings a little. See anchor.gd for the anchor itself.

signal bumped(at: Vector3, speed: float) ## it ran into something hard, this fast
signal moved_far ## it has been put somewhere else altogether, such as where it was saved

const WORLD_END := Places.END ## metres from the middle of the sea. The current turns the raft back here, see places.gd
const DRAFT := 0.22 ## how deep it lies in the water
const WET := 1.5 ## the water it drags along makes it this much harder to start and stop
const PIECE := 85.0 ## kilos of one floor piece
const NET := 25.0
const THING := 40.0 ## kilos of something standing on it, when it doesn't say
const TOP := 4.0 ## metres a second. From about here on a raft makes such waves that it hardly gets any faster
const HOLD := 1.2 ## how hard the anchor holds
const LEAN_MOST := 0.15 ## however much weight is on one side, it never leans more than this, about nine degrees

@export var deck: Deck
@export var ride_height := 0.42 ## how high the deck sits above the water
@export var bounce := 4.6 ## how quickly it follows the water. Lower feels heavier
@export var swing := 1.0 ## how much it wanders about its anchor

var anchored := true ## the anchor is down. Use hold_here() and set_free() to change it
var moored := false ## it lies at a berth with its ropes out, and hardly stirs. See mooring.gd
var velocity := Vector2.ZERO ## metres a second in the world, x and z, of its middle
var spin := 0.0 ## how fast it turns, in radians a second. Above 0 is to the left
var since_steered := 0.0 ## seconds since anyone paddled, trimmed a sail or held the tiller
var aground := 0.0 ## how much of its weight lies on sand, 0 to 1
var scraping := 0.0 ## how fast it is scraping over sand or along rock, in metres a second

var _home := Vector2.ZERO # where it is anchored, measured at the mast
var _home_yaw := 0.0
var _slack := 1.0 # just after the anchor goes down it doesn't wander yet
var _spot := Vector2.ZERO # where the mast is now
var _yaw := 0.0
var _afloat := false # a building on land is a ship too, and never moves
var _before := Transform3D.IDENTITY
var _height := 0.0
var _height_speed := 0.0
var _tilt := Vector2.ZERO # x leans the right side up, y leans the stern up
var _tilt_speed := Vector2.ZERO
var _last_want := Vector3.INF # the height and the tilt it was after in the step before
var _load := Vector3.ZERO # weight aboard that moves about: x and z are where, y is how much
var _cargo := Vector3.ZERO # and what stands still
var _aboard := 0.0 # kilos of people and loose things, from the step before
var _list := Vector2.ZERO # how far the load leans it
var _clock := 0.0
var _tick := 0
var _middle := Vector2.ZERO # the centre of the deck, which is the point that rises, falls, leans and turns
var _balance := Vector2.ZERO # where a weight leans it to no side at all

var _hull := 370.0 # kilos of the raft alone
var _drag := Vector2.ONE # how hard the water holds it back, sideways and lengthways
var _turn_drag := 1.0
var _keel_drag := 1.0
var _push := Vector2.ZERO # what everyone pushes with in this step
var _twist := 0.0
var _keels: Array[Vector3] = [] # x and z across the board, and how hard it holds

var _drift: Drift = null
var _weather: Node = null
var _edge: PackedVector2Array = [] # points round the outside of the hull, that feel for the bottom
var _bottom := PackedFloat32Array() # how high the ground is under each
var _slope: PackedVector2Array = [] # and which way is down
var _lift := PackedFloat32Array() # the same for the nine points it floats by
var _water := 0.0 # the height of the sea under it
var _bump_wait := 0.0
var _said_edge := false
var _knock := PhysicsTestMotionResult3D.new()
var _probe := PhysicsTestMotionParameters3D.new()


func _ready() -> void:
	sync_to_physics = false
	process_physics_priority = -100 # after the sea, before the people
	collision_mask = 1 # only for feeling its way along rocks. Nothing pushes it by itself
	_afloat = true
	_bottom.resize(9)
	_lift.resize(9)
	_lift.fill(-99.0)
	_weather = get_node_or_null(^"/root/Weather")
	deck.start(self)
	put_at(Vector2(global_position.x, global_position.z), global_rotation.y)


func _physics_process(delta: float) -> void:
	_before = global_transform
	_clock += delta
	_tick += 1
	since_steered += delta
	if _tick % 30 == 0:
		_weigh()
	_go(delta)
	_float(delta)


# ---------------------------------------------------------------- what others ask

## Where a point on the ship ends up after this step. This is what keeps your feet planted.
func carry(point: Vector3) -> Vector3:
	return global_transform * (_before.affine_inverse() * point)


## The same for something that has to turn with it as well.
func carry_all(what: Transform3D) -> Transform3D:
	return global_transform * (_before.affine_inverse() * what) if _afloat else what


## How far it turned in this step, in radians. Above 0 is to the left.
func turned() -> float:
	return angle_difference(_before.basis.get_euler().y, global_transform.basis.get_euler().y) if _afloat else 0.0


## How far the deck below this point slid sideways in this step. Keeps you over the same spot when you jump, however much it leans.
func slide(point: Vector3) -> Vector3:
	var on_deck := _before.affine_inverse() * point
	on_deck.y = 0.0
	var moved := global_transform * on_deck - _before * on_deck
	return Vector3(moved.x, 0.0, moved.z)


## How fast a point on the ship is moving, in metres a second.
func velocity_at(point: Vector3) -> Vector3:
	return (carry(point) - point) * Engine.physics_ticks_per_second


## How fast it travels, without the rocking.
func speed() -> float:
	return velocity.length()


## How fast this point travels and turns with it, level and without the rocking.
func travel_at(point: Vector3) -> Vector3:
	var v := velocity + _whirl(Vector2(point.x, point.z) - _centre())
	return Vector3(v.x, 0.0, v.y)


## How fast this point slides through the water: x and z in the world.
func through_water(point: Vector3) -> Vector2:
	return velocity + _whirl(Vector2(point.x, point.z) - _centre()) - _stream()


## Is this point over the deck?
func is_over_deck(point: Vector3) -> bool:
	var p := to_local(point)
	return p.y > -0.35 and p.y < Deck.STOREY * Deck.STOREYS + 3.0 and deck.covers(p, 0.35)


## Everything it weighs, in kilos, with whoever is aboard.
func weight() -> float:
	return _hull + _cargo.y + _aboard


## The way the ship points as drawn on screen this frame.
func smooth_yaw() -> float:
	return get_global_transform_interpolated().basis.get_euler().y


# ---------------------------------------------------------------- what others do to it

## Pushes it, in newtons, at a point in the world. Call this every physics step for as long as you push.
## Pushing high up, the way a sail does, leans it as well.
func push(at: Vector3, force: Vector3) -> void:
	var f := Vector2(force.x, force.z)
	_push += f
	_twist += _torque(Vector2(at.x, at.z) - _centre(), f)
	var high := maxf(at.y - _water, 0.0) * 0.35 / 9.8
	var lean := f.rotated(_yaw) * high
	_load += Vector3(lean.x, 0.0, lean.y)


## Only turns it, in newton metres. Above 0 is to the left.
func twist(how_hard: float) -> void:
	_twist += how_hard


## A board under water that slides well along this way and badly across it. Call this every physics step while it is down.
func keel(along: Vector3, how_hard: float) -> void:
	var a := Vector2(along.x, along.z).normalized()
	_keels.append(Vector3(-a.y, how_hard, a.x))


## Someone is looking after where it goes.
func steered() -> void:
	since_steered = 0.0


## The anchor has got hold of the bottom. It glides on a little and then stays there.
func hold_here() -> void:
	if anchored:
		return
	anchored = true
	_slack = 0.0
	_home = _spot + (velocity / HOLD).limit_length(2.5)
	_home_yaw = _yaw + clampf(spin / HOLD, -0.5, 0.5)


func set_free() -> void:
	anchored = false
	since_steered = 0.0


## The ropes of a berth hold it here: this is where the mast goes, and the way it points. See mooring.gd.
func lie_at(at: Vector2, facing: float) -> void:
	anchored = true
	_home = at
	_home_yaw = facing


## From the mast to the middle of the deck, if it pointed this way.
func deck_middle_turned(facing: float) -> Vector3:
	return Basis(Vector3.UP, facing) * Vector3(deck.middle.x, 0.0, deck.middle.y)


## Puts it somewhere else altogether, lying still. "at" is where the mast goes.
func put_at(at: Vector2, facing: float) -> void:
	_spot = Places.inside(at, 40.0) if at.is_finite() else Vector2.ZERO
	_yaw = facing if is_finite(facing) else 0.0
	_home = _spot
	_home_yaw = _yaw
	_slack = 1.0
	velocity = Vector2.ZERO
	spin = 0.0
	_push = Vector2.ZERO
	_twist = 0.0
	_lift.fill(-99.0)
	_clock = 0.0
	if anchored:
		_spot += _wander()
		_yaw += _wander_yaw()
	_height = Sea.height_at(_spot.x, _spot.y) + ride_height
	_float(0.0)
	_before = global_transform
	reset_physics_interpolation()
	moved_far.emit()


## Where it is, for saving: x, z and which way it points. With the anchor down that is where the anchor holds it.
func place() -> Vector3:
	return Vector3(_home.x, _home.y, _home_yaw) if anchored else Vector3(_spot.x, _spot.y, _yaw)


## The deck has a new shape, so it floats about a new middle. Carry the movement over so that nothing jumps.
func deck_changed() -> void:
	var step := deck.middle - _middle
	_middle = deck.middle
	_last_want = Vector3.INF
	_height += _tilt.dot(step)
	_height_speed += _tilt_speed.dot(step)
	velocity += _whirl(step.rotated(-_yaw))
	_shape_hull()
	_weigh()


## People and cargo lean the deck a little. Call this every physics step.
func add_weight(point: Vector3, kilos: float) -> void:
	var p := to_local(point)
	_load += Vector3(p.x - _balance.x, 1.0, p.z - _balance.y) * kilos


## A thump, like someone landing from a jump.
func thump(point: Vector3, speed_down: float) -> void:
	var p := to_local(point)
	var share := 9.0 / (deck.half.x * deck.half.y * 4.0) # a big deck hardly notices
	_height_speed -= speed_down * 0.055 * share
	_tilt_speed -= (Vector2(p.x, p.z) - _middle) * speed_down * 0.006 * share


# ---------------------------------------------------------------- how heavy it is, and how it lies in the water

func _weigh() -> void:
	var sum := Vector2.ZERO
	var count := 0
	_hull = 30.0 # the mast and what hangs on it
	for cell in deck.floors:
		if deck.is_solid(cell):
			var c := Deck.centre_of(cell)
			sum += Vector2(c.x, c.z)
			count += 1
			_hull += PIECE
		else:
			_hull += NET
	_balance = sum / maxf(count, 1.0)
	_cargo = Vector3.ZERO
	for thing in deck.things():
		var kilos := THING
		var holds := thing.contents()
		for kind: Variant in holds:
			if holds[kind] is int or holds[kind] is float:
				kilos += float(holds[kind])
		var at := thing.position + Vector3(0, 0, -0.4).rotated(Vector3.UP, thing.rotation.y) # it stands at the back of its piece
		_cargo += Vector3(at.x - _balance.x, 1.0, at.z - _balance.y) * kilos


## Works out from the shape of the deck how the water holds it back.
func _shape_hull() -> void:
	var size := deck.half * 2.0
	var area := size.x * size.y
	_drag.y = 37.5 * size.x * pow(size.x / size.y, 0.6) + 2.0 * area # lengthways
	_drag.x = 37.5 * size.y * pow(size.y / size.x, 0.6) + 2.0 * area # sideways
	_turn_drag = 1150.0 * pow(area / 9.0, 1.4)
	_keel_drag = 1000.0 * pow(area / 9.0, 1.4)
	var points: Dictionary[Vector2, bool] = {}
	for cell in deck.floors:
		if not deck.is_solid(cell):
			continue
		for side in deck.open_sides(cell):
			var mid := (Vector2(cell) + Vector2(0.5, 0.5) + Vector2(side) * 0.47) * Deck.CELL
			var along := Vector2(-side.y, side.x) * Deck.CELL * 0.47
			points[(mid - along).snappedf(0.01)] = true
			points[mid.snappedf(0.01)] = true
	_edge = PackedVector2Array(points.keys())
	_bottom.resize(_edge.size())
	_bottom.fill(-99.0)
	_slope.resize(_edge.size())
	_slope.fill(Vector2.ZERO)


# ---------------------------------------------------------------- where it goes

func _centre() -> Vector2:
	return _spot + _middle.rotated(-_yaw)


## How fast a point this far from the middle goes round.
func _whirl(from_middle: Vector2) -> Vector2:
	return Vector2(from_middle.y, -from_middle.x) * spin


static func _torque(from_middle: Vector2, force: Vector2) -> float:
	return from_middle.y * force.x - from_middle.x * force.y


func _wander() -> Vector2:
	var t := _clock * swing
	return Vector2(sin(t * 0.23) * 0.32 + sin(t * 0.61) * 0.10, cos(t * 0.19) * 0.36) * swing * _slack * (0.1 if moored else 1.0)


func _wander_yaw() -> float:
	var t := _clock * swing
	return (sin(t * 0.13) * 0.055 + sin(t * 0.071 + 1.3) * 0.035) * swing * _slack * (0.1 if moored else 1.0)


## What the current and the wind do to anything that floats here, in metres a second. A raft with its anchor up goes along with it.
func _stream() -> Vector2:
	if anchored:
		return Vector2.ZERO
	var at := _centre()
	var out := Vector2.ZERO
	if _drift == null or not is_instance_valid(_drift):
		_drift = Drift.of(self)
	var open := 0.4 + 0.6 * smoothstep(0.35, 0.9, Sea.calm_at(at.x, at.y) / maxf(Sea.roughness, 0.1)) # the current is weak where land shelters the water
	open *= 1.0 - Places.harbour(at) # and there is none at the berths, or nobody could come alongside
	if _drift:
		out += _drift.flow_at(at) * 0.3 * open
	if _weather:
		out += (_weather.get(&"wind") as Vector2) * 0.015 * open
	if Sea.swell > 0.05: # big waves carry it to and fro
		out += Sea.flow_at(at.x, at.y) * 0.8 * smoothstep(0.05, 0.5, Sea.swell)
	var off := Places.off_middle(at)
	var far := off.length()
	if far > WORLD_END - 30.0:
		out -= off / far * (far - WORLD_END + 30.0) * 0.12
	return out


func _go(delta: float) -> void:
	var kilos := weight() * WET
	var turning := kilos * deck.half.length_squared() / 3.0 # how hard it is to start it turning
	var force := _push
	var turn := _twist
	_push = Vector2.ZERO
	_twist = 0.0
	if anchored:
		_slack = minf(_slack + delta * 0.1, 1.0)
		var to := _home + _wander()
		var to_yaw := _home_yaw + _wander_yaw()
		var off := to + _middle.rotated(-to_yaw) - _centre()
		if off.length() > 4.0: # dragged off by something, or pushed out of a rock. It holds where it is now
			_home = _spot - _wander()
			off = Vector2.ZERO
		velocity += (off * HOLD * HOLD - velocity * HOLD * 1.9 + force * 0.3 / kilos) * delta
		spin += (angle_difference(_yaw, to_yaw) * HOLD * HOLD - spin * HOLD * 1.9 + turn * 0.3 / turning) * delta
	else:
		velocity += force / kilos * delta
		spin += turn / turning * delta
		_be_held_back(kilos, turning, delta)
		_turn_back(delta)
	_keels.clear()
	_meet_land(kilos, turning, delta)
	if not (velocity.is_finite() and is_finite(spin)):
		velocity = Vector2.ZERO
		spin = 0.0
	var centre := _centre() + velocity * delta
	_yaw = wrapf(_yaw + spin * delta, -PI, PI)
	_spot = centre - _middle.rotated(-_yaw)


## The water holds it back. This is worked out so that even a very strong hold can only ever stop it, never throw it back.
func _be_held_back(kilos: float, turning: float, delta: float) -> void:
	var stream := _stream()
	var way := velocity - stream
	for k in _keels:
		var across := Vector2(k.x, k.z)
		var s := way.dot(across)
		way += across * (s / (1.0 + k.y * (absf(s) + 0.25) / kilos * delta) - s)
	var u := way.rotated(_yaw)
	var deeper := (1.0 + pow(u.length() / TOP, 6.0)) * (1.0 + _aboard / (deck.half.x * deck.half.y * 1600.0))
	var slower := Vector2(1.0 + _drag.x * (absf(u.x) + 0.25) * deeper / kilos * delta, 1.0 + _drag.y * (absf(u.y) + 0.25) * deeper / kilos * delta)
	var lost := (u / slower - u) / delta * kilos # the drag in newtons
	u /= slower
	spin += _torque(_list * 3.0, lost) / turning * delta # the side that lies deeper drags more, so it turns that way
	spin /= 1.0 + (_turn_drag * (absf(spin) + 0.2) + _keel_drag * u.length()) / turning * delta
	velocity = stream + u.rotated(-_yaw)


## Nothing is out there, so near the end of the world the current brings it round.
func _turn_back(delta: float) -> void:
	var at := Places.off_middle(_centre())
	var far := at.length()
	if far < WORLD_END - 25.0:
		_said_edge = _said_edge and far > WORLD_END - 60.0
		return
	var heading := velocity - _stream()
	if heading.dot(at) > 0.0 and heading.length() > 0.3: # still on its way out, so turn its way in
		spin += signf(-_torque(heading, at)) * 0.05 * delta
	if not _said_edge:
		_said_edge = true
		for who: Player in get_tree().get_nodes_in_group(&"players"):
			if who.ship == self:
				who.say("The current is turning the raft back")


# ---------------------------------------------------------------- land, rocks and wrecks

func _meet_land(kilos: float, turning: float, delta: float) -> void:
	aground = 0.0
	scraping = 0.0
	_bump_wait -= delta
	var at := _centre()
	if not Places.close_to_any(at.x, at.y, deck.half.length() + 14.0):
		_lift.fill(-99.0)
		return
	_feel_bottom()
	_lie_on_sand(kilos, turning, delta)
	_bump(kilos, turning, delta)


## Feels how high the ground is under the hull, a third of the places in each step.
func _feel_bottom() -> void:
	var space := get_world_3d().direct_space_state
	var ask := PhysicsRayQueryParameters3D.new()
	ask.collision_mask = Player.GROUND
	var out := deck.half * 0.8
	for i in range(_tick % 3, _edge.size() + 9, 3):
		var j := i - _edge.size()
		var p := (_edge[i] if j < 0 else _middle + Vector2((j % 3 - 1) * out.x, (j / 3 - 1) * out.y)).rotated(-_yaw) + _spot
		ask.from = Vector3(p.x, _water + 3.0, p.y)
		ask.to = Vector3(p.x, _water - 1.6, p.y)
		var hit := space.intersect_ray(ask)
		var high := -99.0
		var down := Vector2.ZERO
		if not hit.is_empty():
			high = hit.position.y
			down = Vector2(hit.normal.x, hit.normal.z)
		if j < 0:
			_bottom[i] = high
			_slope[i] = down
		else:
			_lift[j] = high


## Sand slows it, holds it and tips it up. It slides back down much easier than up.
func _lie_on_sand(kilos: float, turning: float, delta: float) -> void:
	var share := 1.0 / maxf(_edge.size(), 1.0)
	var heavy := weight() * 9.8
	var pushed := since_steered < 0.4
	for i in _edge.size():
		var dig := _bottom[i] + DRAFT - _water
		if dig <= 0.0:
			continue
		var on := minf(dig / DRAFT, 2.0) * share
		aground += minf(on, share)
		var r := (_edge[i] - _middle).rotated(-_yaw)
		var give := 1.0 / kilos + r.length_squared() / turning # how easily this corner moves
		var down := _slope[i]
		var push_out := down * heavy * on * (0.9 if dig < 0.4 else 3.0) * delta
		velocity += push_out / kilos
		spin += _torque(r, push_out) / turning
		var v := velocity + _whirl(r)
		scraping = maxf(scraping, v.length())
		var rough := (0.75 if v.dot(down) < 0.0 else (0.05 if pushed else 0.3)) * heavy * on / maxf(v.length(), 0.06)
		var stop := -v * (1.0 - 1.0 / (1.0 + rough * give * delta)) / give
		velocity += stop / kilos
		spin += _torque(r, stop) / turning


## Rock, wreckage and trees stop it dead, with a little bounce. It feels ahead with its own solid shapes.
func _bump(kilos: float, turning: float, delta: float) -> void:
	_probe.from = global_transform
	_probe.motion = Vector3(velocity.x, 0.0, velocity.y) * delta * 1.5
	_probe.margin = 0.03
	_probe.max_collisions = 24
	_probe.recovery_as_collision = true
	if not PhysicsServer3D.body_test_motion(get_rid(), _probe, _knock):
		return
	var hardest := 0.0
	var where := Vector3.ZERO
	var hard := false
	for i in _knock.get_collision_count():
		var up := _knock.get_collision_normal(i)
		var point := _knock.get_collision_point(i)
		var r := Vector2(point.x, point.z) - _centre()
		var v := velocity + _whirl(r)
		if up.y > 0.65: # the top of something, just under the water
			var on := instance_from_id(_knock.get_collider_id(i)) as CollisionObject3D
			if on and not on.collision_layer & Player.GROUND: # for land _lie_on_sand has done it
				var slow := -v * (0.6 if since_steered < 0.4 else 3.0) * delta / (1.0 / kilos + r.length_squared() / turning)
				velocity += slow / kilos
				spin += _torque(r, slow) / turning
				scraping = maxf(scraping, v.length())
			continue
		hard = true
		var n := Vector2(up.x, up.z).normalized()
		if n == Vector2.ZERO: # it caught on something from below
			n = -r.normalized()
		var into := -v.dot(n)
		if into <= 0.0:
			continue
		var knock := n * into * (1.25 if into > 0.4 else 1.0) / (1.0 / kilos + pow(_torque(r, n), 2.0) / turning)
		var along := v + n * into
		knock -= along * minf(0.25 * into / maxf(along.length(), 0.01), 1.0) / (1.0 / kilos + r.length_squared() / turning) # it rubs along
		velocity += knock / kilos
		spin += _torque(r, knock) / turning
		scraping = maxf(scraping, along.length())
		if into > hardest:
			hardest = into
			where = point
	if not hard:
		return
	var out := _knock.get_travel() - _probe.motion * _knock.get_collision_safe_fraction()
	var ease_out := Vector2(out.x, out.z).limit_length(1.5 * delta) # it comes out of a rock gently, if it ever ends up in one
	_spot += ease_out
	if anchored:
		_home += ease_out
	if hardest > 0.35 and _bump_wait <= 0.0:
		_bump_wait = 0.5
		_tilt_speed += (Vector2(where.x, where.z) - _centre()).rotated(_yaw).normalized() * -minf(hardest, 3.0) * 0.12
		bumped.emit(where, hardest)


# ---------------------------------------------------------------- up and down, and leaning

func _float(delta: float) -> void:
	# Read the water at nine places under the hull and find the best flat fit.
	var turn := Basis(Vector3.UP, _yaw)
	var mid := Vector3(_middle.x, 0.0, _middle.y)
	var out := deck.half * 0.8
	var mean := 0.0
	var water := 0.0
	var lean := Vector2.ZERO
	var i := 0
	for iz: int in [-1, 0, 1]:
		for ix: int in [-1, 0, 1]:
			var p := turn * (mid + Vector3(ix * out.x, 0.0, iz * out.y))
			var h := Sea.height_at(_spot.x + p.x, _spot.y + p.z)
			water += h / 9.0
			h = maxf(h, minf(_lift[i] + DRAFT * 0.75, h + 0.5)) # it lies on the sand where that is higher
			mean += h / 9.0
			lean += Vector2(ix * h, iz * h)
			i += 1
	lean /= out * 6.0
	_water = water

	# Weight pushes its own corner down.
	var area := deck.half.x * deck.half.y * 4.0
	var all := _load + _cargo
	_aboard = _load.y
	_load = Vector3.ZERO
	var stiff := Vector2(maxf(deck.half.x / 1.5, 1.0), maxf(deck.half.y / 1.5, 1.0)) * area * 380.0
	_list = (Vector2(all.x, all.z) / stiff).limit_length(LEAN_MOST)
	var want_height := mean + ride_height - minf(all.y / (area * 420.0), 0.16)
	var want_tilt := lean * (1.0 - 0.28 * smoothstep(0.05, 0.5, Sea.swell)) - _list # it cuts through the steepest of a storm

	if delta <= 0.0:
		_height = want_height
		_tilt = want_tilt
	else:
		# A spring that settles without ringing. On a big swell it goes along with the water, or it would come late for every wave.
		var heed := smoothstep(0.05, 0.5, Sea.swell) if _last_want.is_finite() else 0.0
		var rises := clampf((want_height - _last_want.x) / delta, -6.0, 6.0) * heed if heed > 0.0 else 0.0
		var tips := (Vector2(want_tilt.x - _last_want.y, want_tilt.y - _last_want.z) / delta).limit_length(1.2) * heed if heed > 0.0 else Vector2.ZERO
		_height_speed += ((want_height - _height) * bounce * bounce - (_height_speed - rises) * bounce * 2.0 * 0.85) * delta
		_height += _height_speed * delta
		_tilt_speed += ((want_tilt - _tilt) * bounce * bounce - (_tilt_speed - tips) * bounce * 2.0 * 0.85) * delta
		_tilt += _tilt_speed * delta
	_last_want = Vector3(want_height, want_tilt.x, want_tilt.y)

	var lean_basis := Basis(Vector3.RIGHT, -atan(_tilt.y)) * Basis(Vector3.BACK, atan(_tilt.x))
	var stance := turn * lean_basis
	var centre := Vector3(_spot.x, 0.0, _spot.y) + turn * mid
	centre.y = _height
	global_transform = Transform3D(stance, centre - stance * mid)
