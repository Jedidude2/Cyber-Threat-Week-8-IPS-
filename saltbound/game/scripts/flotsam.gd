class_name Flotsam
extends Area3D
## One thing adrift. The current carries it, a hook or a net can catch it, and you can grab it by hand.
## What each kind looks like and gives is set in scenes/adrift.

enum State { ADRIFT, HOOKED, NETTED, TAKEN }

const AFLOAT := -100.0

@export var kind := &""
@export var title := "" ## what the prompt calls it
@export var gives: Dictionary[StringName, Vector2i] = {} ## what is in it, at least and at most
@export var extras := Vector2i.ZERO ## how many more things, picked by luck
@export var scrap_luck := 0.0 ## the chance of scrap metal
@export var sits_at := 0.0 ## height of its middle above the water
@export var wide := 0.4 ## how close it can come to the side of the ship
@export var tip := 0.8 ## how much it leans with the waves

var state := State.ADRIFT
var loot := {} ## what it holds, decided when it is made
var drift: Drift
var rest := AFLOAT ## how high a bag lies if there is land under it

var _height := 0.0
var _want_height := 0.0
var _up := Vector3.UP
var _want_up := Vector3.UP
var _yaw := 0.0
var _spin := 0.0
var _tick := 0
var _mark := Vector2.ZERO
var _idle := 0
var _seed := 0.0
var _flow := Vector2.ZERO # the current here
var _land_known := false


func _ready() -> void:
	_yaw = randf() * TAU
	_spin = randf_range(-0.12, 0.12)
	_seed = randf() * 100.0
	_tick = randi() % 48 # so that they don't all ask in the same step
	settle()


## Puts it at the height of the water straight away. For when it has just been put somewhere.
func settle() -> void:
	_want_height = Sea.height_at(global_position.x, global_position.z) + sits_at
	_height = _want_height
	reset_physics_interpolation()


## Decides what is in it.
func fill() -> void:
	loot = {}
	for good in gives:
		loot[good] = randi_range(gives[good].x, gives[good].y)
	for i in randi_range(extras.x, extras.y):
		var good: StringName = [&"timber", &"timber", &"plastic", &"plastic", &"rope"].pick_random()
		loot[good] = loot.get(good, 0) + 1
	if randf() < scrap_luck:
		loot[&"scrap"] = loot.get(&"scrap", 0) + 1


func is_bag() -> bool:
	return kind == &"bag"


func _physics_process(delta: float) -> void:
	if state != State.ADRIFT:
		return
	if is_bag() and not _land_known:
		_find_land()
	var at := global_position
	if not is_bag(): # a bag stays where you lost it
		var t := Sea.time * 0.23 + _seed
		if _tick % 16 == 0 or _flow == Vector2.ZERO:
			_flow = drift.flow_at(Vector2(at.x, at.z))
		at.x += (_flow.x + sin(t) * 0.13) * delta
		at.z += (_flow.y + cos(t * 0.8) * 0.13) * delta
	var close := at.distance_squared_to(drift.ship.global_position) < 900.0
	if close:
		at = drift.keep_off(at, wide, delta)
	# Asking for the height of the sea is dear, and there can be sixty of these. A few times a second is plenty, eased in between.
	_tick += 1
	if _tick % (4 if close else 16) == 0:
		_want_height = maxf(Sea.height_at(at.x, at.z) + sits_at, rest)
	if close and _tick % 12 == 1:
		_want_up = Vector3.UP.slerp(Sea.normal_at(at.x, at.z), tip) if _want_height > rest else Vector3.UP
	_height = lerpf(_height, _want_height, 0.09)
	_up = _up.lerp(_want_up, 0.06)
	_yaw += _spin * delta
	at.y = _height
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, _up.normalized())) * Basis(Vector3.UP, _yaw), at)


## Called by the hook that has hold of it.
func tow(to: Vector3) -> void:
	global_position = to


func let_go() -> void:
	state = State.ADRIFT
	collision_layer = 8
	_height = global_position.y
	_land_known = false
	if drift.ship.deck.is_solid(Deck.cell_at(drift.ship.to_local(global_position))):
		_over_the_side()


## It was let go on the boards, so toss it in the water beside them.
func _over_the_side() -> void:
	state = State.HOOKED # nothing else can catch it until it lands
	var from := global_position
	var to := drift.clear_of_ship(from) + Vector3.UP * sits_at
	var t := create_tween()
	t.tween_method(func(k: float) -> void: global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.6, 0.0, 1.0, 0.45)
	t.tween_callback(func() -> void:
		state = State.ADRIFT
		_height = to.y
		_want_height = to.y
		WorldSounds.play_at(&"splash_small", to, -16.0)
		Bits.splash(self, to, 0.4))


## How many seconds it has sat in one place beside the ship. Asked once a second.
func idle_for() -> int:
	var at := drift.ship.to_local(global_position)
	var here := Vector2(at.x, at.z)
	if here.distance_to(_mark) > 0.6:
		_mark = here
		_idle = 0
	_idle += 1
	return _idle


func sink() -> void:
	state = State.TAKEN
	collision_layer = 0
	var t := create_tween()
	t.tween_property(self, "position:y", position.y - 2.0, 4.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(queue_free)


## Finds out if there is land under a bag, so that it lies on the beach and doesn't sink into it.
func _find_land() -> void:
	_land_known = true
	var from := global_position + Vector3.UP * 0.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, 1))
	rest = hit.position.y + 0.16 if not hit.is_empty() else AFLOAT
	_height = global_position.y
	_want_height = maxf(Sea.height_at(from.x, from.z) + sits_at, rest)


func prompt(_who: Player) -> String:
	return "Grab the " + title


func usable(_who: Player) -> bool:
	return state == State.ADRIFT


func use(who: Player) -> void:
	if state != State.ADRIFT:
		return
	if fits(who.pockets.spare()):
		give_to(who, 0)
	else:
		refuse(who)


## Does anything in it still fit? It takes up that room as well, so that a whole haul can be asked one after the other.
func fits(room: Room) -> bool:
	var some := is_bag()
	for good: StringName in loot:
		if Catalogue.GOODS.has(good) and room.put(good, int(loot[good])) > 0:
			some = true
	return some


## Tells someone they have no room for this. It stays where it is.
func refuse(who: Player) -> void:
	if not loot.is_empty():
		who.pockets.no_room.emit(loot.keys()[0])


## Hands it over. "order" is its place in a haul: each one pops a little higher than the last.
func give_to(who: Player, order: int) -> void:
	state = State.TAKEN
	collision_layer = 0
	if get_parent() != drift:
		reparent(drift)
	var from := global_position
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = from
	var t := create_tween()
	t.tween_interval(order * 0.11)
	t.tween_method(func(k: float) -> void:
		global_position = from.lerp(who.camera.global_position + Vector3.DOWN * 0.45, k * k) + Vector3.UP * sin(k * PI) * 0.35
		scale = Vector3.ONE * lerpf(1.0, 0.15, k), 0.0, 1.0, 0.20)
	t.tween_callback(func() -> void:
		who.sounds.play("pop", -17.0, 0.0, minf(1.0 + order * 0.09, 1.8))
		who.controls.rumble(0.15, 0.0, 0.05)
		var left := who.pockets.add_all(loot)
		if is_bag():
			who.hands.give_back(loot.get(&"tools", []))
		who.grabbed.emit(self)
		if left.is_empty():
			queue_free()
		elif is_bag(): # what you have no room for stays in the bag
			drift.drop_bag(from, left)
			queue_free()
		else:
			_go_back(from, left))


## Some of it didn't fit. That much stays where it was.
func _go_back(to: Vector3, left: Dictionary) -> void:
	loot = left
	scale = Vector3.ONE
	global_position = to
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	reset_physics_interpolation()
	let_go()


func pack() -> Dictionary:
	var p := global_position
	return {"kind": kind, "loot": loot, "x": snappedf(p.x, 0.1), "y": snappedf(p.y, 0.1), "z": snappedf(p.z, 0.1)}
