class_name Visitor
extends Ship
## A boat that comes from over the horizon, lies beside your raft or off your beach for a while, and goes again.
##
## Only the boat itself: how it floats, finds its way round land, where it lies, its engine, horn, wake and smoke. Who is
## aboard and what they want is up to somebody else, see trader.gd, so anybody who comes by sea may use this.
##   come(raft, people, chart, from)   leave()   horn()
## Its water line is at height 0 in its scene and its bow points to -z. While it is away it is hidden and does nothing at all.

signal arrived ## it lies still, close enough to talk
signal gave_up ## the raft would not stay in one place
signal gone ## it is out of sight

enum Way {AWAY, COMING, WAITING, LYING, GOING}

const FAR := 780.0 ## metres off where it first shows, and where it is gone again
const GAP := 4.7 ## metres of water between it and the raft
const WIDER: Array[float] = [0.0, 5.0, 12.0, 22.0, 36.0] ## and this much more if there is no room
const LANE := 46.0 ## it comes in straight for this long before it lies beside you
const DOCK := 17.0 ## from here on it only creeps
const FAST := 13.0 ## metres a second, far out
const CRUISE := 6.6 ## and in sight of the raft
const PATIENCE := 90.0 ## seconds it waits for a raft that won't stop
const TOWN := Vector2(262, -476) ## the city of containers. Nobody sails through it
const TOWN_WIDE := 190.0
const CLOSE := 170.0 ## metres. Nearer than this it rides every wave properly

@export var long := 10.0
@export var wide := 3.6
@export var deck_height := 0.8 ## above the water
@export var boat_lamps: MeshInstance3D
@export var boat_wake: MeshInstance3D
@export var boat_smoke: MeshInstance3D
@export var boat_sail: MeshInstance3D
@export var boat_engine: Node3D ## shakes while it runs
@export var engine_at := Vector3.ZERO
@export var engine_loud := -12.0
@export var engine_pitch := 1.0

var state := Way.AWAY
var at := Vector2.ZERO ## where its middle is, x and z
var faces := 0.0
var pace := 0.0 ## metres a second, forwards
var berth_at := Vector2.ZERO
var berth_faces := 0.0
var off_beach := false ## it lies off a beach and not beside the raft
var raft: Ship
var people: Array[Player] = []
var chart: SeaChart

var _gap := GAP
var _side := Vector2.RIGHT # which side of the raft it lies on, and which way round
var _turned := false
var _beach := Vector2.ZERO
var _route := PackedVector2Array()
var _next := 0
var _turning := 0.0
var _slip := Vector2.ZERO # how it drifts while it creeps
var _creeping := false
var _waited := 0.0
var _until_look := 0.0
var _raft_was := Vector2.ZERO
var _raft_moves := 0.0
var _rises := 0.0
var _rises_speed := 0.0
var _leans := Vector2.ZERO # x leans the right side up, y leans the stern up
var _leans_speed := Vector2.ZERO
var _sea := Vector3.ZERO # what the water under it was like when it last looked
var _pressed := Vector3.ZERO
var _age := 0.0
var _steps := 0
var _idle: AudioStreamPlayer3D
var _run: AudioStreamPlayer3D
var _horn := AudioStreamPlayer3D.new()
var _engine_home := 0.0


func _ready() -> void:
	sync_to_physics = false
	process_physics_priority = -100 # after the sea, before the people
	set(&"_afloat", true)
	_engine_home = boat_engine.position.y if boat_engine else 0.0
	_horn.unit_size = 34.0
	_horn.max_distance = 1000.0
	_horn.volume_db = -5.0
	_horn.position = Vector3(0, 3, 0)
	add_child(_horn)
	_idle = WorldSounds.loop(&"engine_idle", self, -60.0, 9.0, 260.0)
	_run = WorldSounds.loop(&"engine_run", self, -60.0, 16.0, 620.0)
	for v: AudioStreamPlayer3D in [_idle, _run]:
		v.position = engine_at
		v.pitch_scale = engine_pitch
	put_away()


# ---------------------------------------------------------------- what others ask of it

## Sets out for the raft, or for the beach if the people are ashore. "from" is the way it comes from, as an angle, or leave it
## out. False if there is nowhere for it to lie.
func come(to: Ship, those: Array[Player], map: SeaChart, from := INF) -> bool:
	raft = to
	people = those
	chart = map
	_raft_was = _flat(raft.global_position)
	_raft_moves = 0.0
	var start := _start_from(from)
	if not _choose_berth(start):
		return false
	at = start
	faces = _towards(at, _goal())
	pace = FAST
	state = Way.COMING
	_creeping = false
	_waited = 0.0
	_until_look = 0.0
	_plan()
	if _route.size() > 6:
		faces = _towards(at, _route[5])
	_turning = 0.0
	_slip = Vector2.ZERO
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	_settle()
	return true


## Goes off over the horizon.
func leave() -> void:
	if state == Way.AWAY or state == Way.GOING:
		return
	state = Way.GOING
	_creeping = false
	_waited = 0.0
	_plan_exit()


func horn() -> void:
	var n := WorldSounds.versions(&"boat_horn")
	if n > 0:
		_horn.stream = WorldSounds.sound("boat_horn_%d" % randi_range(1, n))
		_horn.pitch_scale = engine_pitch * randf_range(0.97, 1.03)
		_horn.play()


## Gone at once, without going anywhere.
func put_away() -> void:
	state = Way.AWAY
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	global_position = Vector3(FAR, -60, FAR)


## Beside you at once, for tests and pictures.
func be_at_berth() -> void:
	_update_berth()
	at = berth_at
	faces = berth_faces
	pace = 0.0
	_slip = Vector2.ZERO
	_turning = 0.0
	_settle()
	state = Way.LYING
	arrived.emit()


func is_here() -> bool:
	return state == Way.LYING


## How far it is from this point to the nearest part of the boat, level.
func distance_to(point: Vector3) -> float:
	var p := to_local(point)
	return Vector2(maxf(absf(p.x) - wide / 2.0, 0.0), maxf(absf(p.z) - long / 2.0, 0.0)).length()


## Who is standing on it.
func aboard() -> Array[Player]:
	var out: Array[Player] = []
	for who in people:
		if is_instance_valid(who) and who.ship == self:
			out.append(who)
	return out


# ---------------------------------------------------------------- what a ship has to answer

func is_over_deck(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) < wide / 2.0 + 0.3 and absf(p.z) < long / 2.0 + 0.3 and p.y > deck_height - 0.5 and p.y < deck_height + 6.0


func add_weight(point: Vector3, kilos: float) -> void:
	var p := to_local(point)
	_pressed += Vector3(p.x, 1.0, p.z) * kilos


func thump(point: Vector3, speed_down: float) -> void:
	var p := to_local(point)
	_rises_speed -= speed_down * 0.012
	_leans_speed -= Vector2(p.x, p.z) * speed_down * 0.0012


func deck_changed() -> void:
	pass


# ---------------------------------------------------------------- all the time

func _physics_process(delta: float) -> void:
	_before = global_transform
	_steps += 1
	_age += delta
	_watch_raft(delta)
	match state:
		Way.COMING: _come(delta)
		Way.WAITING: _wait(delta)
		Way.LYING: _lie(delta)
		Way.GOING: _go_off(delta)
	if state == Way.AWAY:
		return
	_ride(delta)
	set(&"velocity", _ahead() * pace + _slip) # a ship that travels keeps this for others to read


func _process(delta: float) -> void:
	if state == Way.AWAY:
		return
	var working := clampf(pace / CRUISE, 0.0, 1.0)
	var bob := lerpf(1.0, 0.55, working)
	_idle.volume_db = lerpf(_idle.volume_db, engine_loud + linear_to_db(maxf(bob * (1.0 - working), 0.001)), minf(delta * 3.0, 1.0))
	_run.volume_db = lerpf(_run.volume_db, engine_loud + linear_to_db(maxf(working, 0.001)), minf(delta * 3.0, 1.0))
	_run.pitch_scale = engine_pitch * lerpf(0.80, 1.08, working)
	if boat_engine:
		boat_engine.position.y = _engine_home + sin(_age * 61.0) * 0.006
		boat_engine.rotation.z = sin(_age * 47.0) * 0.008
	var near := _nearest_person() < 420.0
	if boat_wake:
		boat_wake.visible = near and pace > 0.35
		var foam := boat_wake.material_override as ShaderMaterial
		foam.set_shader_parameter(&"amount", clampf(pace / 5.0, 0.0, 1.0))
		foam.set_shader_parameter(&"churn", clampf(pace / 3.5, 0.0, 0.85))
	if boat_smoke:
		(boat_smoke.material_override as ShaderMaterial).set_shader_parameter(&"way", Vector3(_ahead().x, 0.0, _ahead().y) * pace)
	if boat_sail:
		(boat_sail.material_override as ShaderMaterial).set_shader_parameter(&"loose", lerpf(1.0, 0.25, working))


func _watch_raft(delta: float) -> void:
	var now := _flat(raft.global_position)
	_raft_moves = lerpf(_raft_moves, now.distance_to(_raft_was) / delta, minf(delta * 1.5, 1.0))
	_raft_was = now


func _is_raft_moving() -> bool:
	return not off_beach and _raft_moves > 0.55


# ---------------------------------------------------------------- coming, waiting, lying, going

func _come(delta: float) -> void:
	_update_berth()
	var left := at.distance_to(berth_at)
	if _is_raft_moving() and left < 60.0:
		state = Way.WAITING
		return
	if _creeping:
		_creep(delta, 1.5)
		if left < 0.9 and absf(angle_difference(faces, berth_faces)) < 0.16:
			state = Way.LYING
			arrived.emit()
		return
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 1.6
		if _route.is_empty() or _route[_route.size() - 1].distance_to(berth_at) > 1.5:
			if not chart.hull_fits(get_world_3d().direct_space_state, berth_at, berth_faces, long, wide):
				_choose_berth(at)
			_plan()
	var rest := _follow(delta, minf(_open_pace(), 1.5 + maxf(_still_to_go() - DOCK, 0.0) * 0.13))
	if rest < DOCK and absf(angle_difference(faces, berth_faces)) < 0.7:
		_creeping = true
		_slip = _ahead() * pace
		pace = 0.0


## The raft is under way. Hang back, and give up after a while.
func _wait(delta: float) -> void:
	_waited += delta
	_creeping = false
	var to_raft := _flat(raft.global_position) - at
	if to_raft.length() < 24.0: # keep out of its way
		_steer(at - to_raft.normalized() * 30.0, 2.6, delta)
	else:
		_steer(at + to_raft, 0.0 if to_raft.length() < 55.0 else 3.0, delta)
	if not _is_raft_moving() and _raft_moves < 0.2:
		_choose_berth(at)
		state = Way.COMING
		_plan()
	elif _waited > PATIENCE:
		gave_up.emit()


func _lie(delta: float) -> void:
	_update_berth()
	if _is_raft_moving() and at.distance_to(berth_at) > 3.0:
		state = Way.WAITING
		return
	_creep(delta, 0.7)


func _go_off(delta: float) -> void:
	var far := INF
	for who in people:
		if is_instance_valid(who):
			far = minf(far, _flat(who.global_position).distance_to(at))
	_follow(delta, minf(_open_pace(), 1.2 + _waited * 0.8))
	_waited += delta
	if far > FAR or _next >= _route.size() - 3:
		put_away()
		gone.emit()


## How fast it dares to go here.
func _open_pace() -> float:
	return lerpf(CRUISE, FAST, clampf((_nearest_person() - 260.0) / 140.0, 0.0, 1.0))


# ---------------------------------------------------------------- steering

func _ahead() -> Vector2:
	return Vector2(-sin(faces), -cos(faces))


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func _towards(from: Vector2, to: Vector2) -> float:
	return atan2(from.x - to.x, from.y - to.y)


## Follows the route by looking a little way ahead along it. Gives back how many metres of it are left.
func _follow(delta: float, want: float) -> float:
	if _route.is_empty():
		_steer(_goal(), minf(want, 2.0), delta)
		return at.distance_to(_goal())
	var least := INF
	var best := _next
	for i in range(_next, mini(_next + 24, _route.size())):
		var d := _route[i].distance_squared_to(at)
		if d < least:
			least = d
			best = i
	_next = best
	var look := int(clampf(pace * 1.7, 7.0, 22.0) / 2.0)
	_steer(_route[mini(_next + look, _route.size() - 1)], want, delta)
	return _still_to_go()


func _still_to_go() -> float:
	return (_route.size() - 1 - _next) * 2.0


func _steer(to: Vector2, want: float, delta: float) -> void:
	var off := angle_difference(faces, _towards(at, to))
	var most := clampf(pace / 13.0, 0.09, 0.50)
	_turning = move_toward(_turning, clampf(off * 1.1, -most, most), delta * 0.5)
	faces = wrapf(faces + _turning * delta, -PI, PI)
	pace = move_toward(pace, want * (0.62 if absf(off) > 0.7 else 1.0), delta * (0.7 if want > pace else 1.4))
	_slip = _slip.move_toward(Vector2.ZERO, delta * 0.4)
	at += (_ahead() * pace + _slip) * delta


## The last few metres, and staying there: slides gently to its berth and turns to lie the right way.
func _creep(delta: float, most: float) -> void:
	var idle := Vector2(sin(_age * 0.31), cos(_age * 0.23)) * (0.28 if state == Way.LYING else 0.0)
	var want := ((berth_at + idle - at) * 0.30).limit_length(most)
	_slip = _slip.move_toward(want, delta * 0.55)
	at += _slip * delta
	var off := angle_difference(faces, berth_faces + sin(_age * 0.17) * 0.03)
	_turning = move_toward(_turning, clampf(off * 0.35, -0.13, 0.13), delta * 0.10)
	faces = wrapf(faces + _turning * delta, -PI, PI)
	pace = move_toward(pace, 0.0, delta)


# ---------------------------------------------------------------- where to lie

func _goal() -> Vector2:
	return berth_at


## The raft swings about, so its berth moves with it.
func _update_berth() -> void:
	if off_beach:
		return
	var b := _berth_beside(_side, _turned)
	berth_at = b[0]
	berth_faces = b[1]


func _berth_beside(side: Vector2, turned: bool) -> Array:
	var half := raft.deck.half
	var out := absf(side.x) * half.x + absf(side.y) * half.y + _gap + wide / 2.0
	var spot := raft.deck.middle + side * out
	var place := raft.global_transform * Vector3(spot.x, 0.0, spot.y)
	var yaw := raft.global_rotation.y + (0.0 if side.x != 0.0 else PI / 2.0) + (PI if turned else 0.0)
	return [_flat(place), wrapf(yaw, -PI, PI)]


func _choose_berth(from: Vector2) -> bool:
	var ashore := Vector2.ZERO
	var many := 0
	for who in people:
		if is_instance_valid(who) and who.ship != raft and who.mode == Player.Mode.WALK and _flat(who.global_position).distance_to(_flat(raft.global_position)) > 45.0:
			ashore += _flat(who.global_position)
			many += 1
	if many > 0 and many == people.size() and _choose_beach(ashore / many, from):
		return true
	off_beach = false
	var space := get_world_3d().direct_space_state
	var best := INF
	for more: float in WIDER: # a raft close to the shore may have no room right beside it
		_gap = GAP + more
		for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			for turned: bool in [false, true]:
				var b := _berth_beside(side, turned)
				var spot: Vector2 = b[0]
				var ahead := Vector2(-sin(b[1]), -cos(b[1]))
				if not chart.hull_fits(space, spot, b[1], long, wide):
					continue
				var start := spot - ahead * LANE
				var cost := from.distance_to(start) + LANE + absf(angle_difference(_towards(from, start), b[1])) * 22.0
				cost += (1.0 - chart.open_line(start, spot)) * 400.0 + (1.0 - chart.open_line(spot, spot + ahead * 24.0)) * 150.0
				if cost < best:
					best = cost
					_side = side
					_turned = turned
		if best < INF:
			_update_berth()
			return true
	return false


## The nearest place off the beach where it would float, along the shore.
func _choose_beach(shore: Vector2, from: Vector2) -> bool:
	var space := get_world_3d().direct_space_state
	var best := INF
	for i in 20:
		var way := Vector2.from_angle(TAU * i / 20)
		for out in range(8, 80, 3):
			var spot := shore + way * out
			var cost := out + (1.0 - chart.open_line(spot + way * 18.0, spot + way * 40.0)) * 60.0
			if cost > best:
				break
			var yaw := _towards(Vector2.ZERO, way.orthogonal())
			if chart.hull_fits(space, spot + way * 1.5, yaw, long, wide):
				best = cost
				_beach = spot + way * 1.5
				berth_at = _beach
				berth_faces = yaw if absf(angle_difference(_towards(from, _beach), yaw)) < PI / 2.0 else wrapf(yaw + PI, -PI, PI)
				break
	off_beach = best < INF
	return off_beach


# ---------------------------------------------------------------- finding the way

## A direction to come from: open sea all the way in, and not through the city of containers.
func _start_from(wanted: float) -> Vector2:
	var middle := _flat(raft.global_position)
	var best := middle + Vector2(FAR, 0)
	var least := INF
	for i in 14:
		var way := Vector2.from_angle(wanted if wanted != INF else randf() * TAU)
		var start := middle + way * FAR
		var cost := (1.0 - chart.open_line(middle + way * 20.0, middle + way * 330.0)) * 3.0 + randf() * 0.4 + _town_in_the_way(start, middle)
		if cost < least:
			least = cost
			best = start
		if wanted != INF:
			break
	return best


static func _town_in_the_way(a: Vector2, b: Vector2) -> float:
	return 10.0 if Geometry2D.get_closest_point_to_segment(TOWN, a, b).distance_to(TOWN) < TOWN_WIDE else 0.0


func _plan() -> void:
	_next = 0
	var ahead := Vector2(-sin(berth_faces), -cos(berth_faces))
	var lane := berth_at - ahead * LANE
	for shorter: float in [LANE, 32.0, 20.0]: # near land there may not be room for a long straight run
		lane = berth_at - ahead * shorter
		if chart.open_line(lane, berth_at) > 0.85:
			break
	var limit := (SeaChart.HALF - 3) * SeaChart.CELL
	var line := PackedVector2Array()
	var from := at
	if at.length() > limit: # still off the map: straight to its edge
		line.append(at)
		from = at.lerp(_flat(raft.global_position), clampf((at.length() - limit * 0.95) / maxf(at.length(), 1.0), 0.0, 0.95))
	var clear := 0.0 if off_beach else maxf(raft.deck.half.x, raft.deck.half.y) + GAP + wide + 2.0
	line.append_array(chart.way(from, lane, _flat(raft.global_position), clear))
	line.append(berth_at)
	_route = SeaChart.smooth(line)


func _plan_exit() -> void:
	_next = 0
	var ahead := _ahead()
	var first := at + ahead * 26.0
	for one: float in [26.0, 16.0, 8.0]:
		first = at + ahead * one
		if chart.open_line(at, first) > 0.9:
			break
	var middle := _flat(raft.global_position)
	var best := first
	var least := INF
	for i in 12:
		var way := Vector2.from_angle(randf() * TAU)
		var edge := first + way * 330.0
		var cost := absf(ahead.angle_to(way)) + (1.0 - chart.open_line(first, edge)) * 2.0 + _town_in_the_way(first, first + way * FAR) + (1.5 if (edge - middle).dot(first - middle) < 0.0 else 0.0)
		if cost < least:
			least = cost
			best = edge
	var clear := 0.0 if off_beach else maxf(raft.deck.half.x, raft.deck.half.y) + wide + 3.0
	var line := PackedVector2Array([at])
	line.append_array(chart.way(first, best, middle, clear))
	line.append(line[line.size() - 1] + (best - first).normalized() * (FAR + 200.0))
	_route = SeaChart.smooth(line)


# ---------------------------------------------------------------- the water

func _nearest_person() -> float:
	var least := INF
	for who in people:
		if is_instance_valid(who):
			least = minf(least, _flat(who.global_position).distance_to(at))
	return least


## How high the water stands under it, and how it slopes to the right and to the back.
func _read_sea() -> void:
	var a := _ahead()
	var r := Vector2(-a.y, a.x)
	if _nearest_person() > CLOSE:
		if _steps % 6 == 0:
			_sea = Vector3(0.0, Sea.height_at(at.x, at.y), 0.0)
		return
	var l := long * 0.36
	var w := wide * 0.42
	var hf := Sea.height_at(at.x + a.x * l, at.y + a.y * l)
	var hb := Sea.height_at(at.x - a.x * l, at.y - a.y * l)
	var hr := Sea.height_at(at.x + r.x * w, at.y + r.y * w)
	var hl := Sea.height_at(at.x - r.x * w, at.y - r.y * w)
	_sea = Vector3((hr - hl) / (w * 2.0), (hf + hb + hr + hl) / 4.0, (hb - hf) / (l * 2.0))


func _ride(delta: float) -> void:
	_read_sea()
	var far := _nearest_person()
	var sunk := smoothstep(560.0, FAR, far) * 7.5 # still below the horizon
	var area := long * wide
	var want := _sea.y - sunk - _pressed.y / (area * 900.0)
	var lean := Vector2(_sea.x * 0.75, _sea.z) - Vector2(_pressed.x, _pressed.z) / (area * 5200.0)
	lean += Vector2(_turning * pace * 0.030, -pace * 0.005)
	_pressed = Vector3.ZERO
	const BOUNCE := 3.4
	_rises_speed += ((want - _rises) * BOUNCE * BOUNCE - _rises_speed * BOUNCE * 1.6) * delta
	_rises += _rises_speed * delta
	_leans_speed += ((lean - _leans) * BOUNCE * BOUNCE - _leans_speed * BOUNCE * 1.6) * delta
	_leans += _leans_speed * delta
	_put()


func _put() -> void:
	var stance := Basis(Vector3.UP, faces) * Basis(Vector3.RIGHT, -atan(_leans.y)) * Basis(Vector3.BACK, atan(_leans.x))
	global_transform = Transform3D(stance, Vector3(at.x, _rises, at.y))


func _settle() -> void:
	_steps = 0
	_read_sea()
	_rises = _sea.y - smoothstep(560.0, FAR, _nearest_person()) * 7.5
	_rises_speed = 0.0
	_leans = Vector2.ZERO
	_leans_speed = Vector2.ZERO
	_put()
	_before = global_transform
	reset_physics_interpolation()
