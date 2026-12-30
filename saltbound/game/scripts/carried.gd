class_name Carried
extends RigidBody3D
## Something too big for your pockets: a log, a chest, a bucket with a fish in it. Look at it and press the button to
## take it up. It falls, rolls, floats or sinks when you let go of it, and once it lies still on a ship it stays put there.
##
## Make a scene for each kind in scenes/loose. Its solid shapes are its children, and its long side runs along z.
## Everything in the group "loose" is saved by loose.gd, with whatever pack() gives back.

enum State { LOOSE, HELD, ABOARD, TOWED }

const LAYER := 8 | 32 ## things to use, and loose things
const HITS := 1 | 2 | 32
const STILL_FOR := 0.35 ## seconds it has to lie still on a ship before it counts as put down there

@export var kind := &"" ## the name of its scene in scenes/loose
@export var title := "crate" ## what the prompt calls it
@export var size := Vector3(0.5, 0.4, 0.5) ## metres. What the water holds up
@export var density := 0.6 ## 1 is as heavy as water. Less floats, more sinks
@export_range(0.0, 0.9) var slows := 0.25 ## how much slower you walk with it
@export var swims := false ## you can pick it up and keep hold of it in the water
@export var precious := false ## it is never tidied away, however many things lie about
@export var hookable := false ## it floats and is too heavy to pull out of the water, so the hook tows it

var state := State.LOOSE
var holder: Player = null
var aboard: Ship = null
var lashed := false ## tied down with a rope, so it stays put in a storm. storm_deck.gd ties and unties it
var lash: Lash = null ## the rope you see then

var _heights := PackedFloat32Array() # of the sea at each end
var _tick := 0
var _still := 0.0
var _touching: Ship = null


func _init() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = HITS
	process_priority = 12 # after the camera and the hands
	add_to_group(&"loose")
	mass = maxf(size.x * size.y * size.z * density * 1000.0, 1.0)
	_heights.resize(3)
	_tick = randi() % 4


# ---------------------------------------------------------------- what each kind may change

## Where it sits while you carry it, measured from your eyes with your head level. Forward is -z.
func held_at() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, -0.42, -0.62))


## Your hands while you carry it, measured from the camera like the ones in a HandTool.
func pose() -> Array[Transform3D]:
	return [Hands.at(Vector3(0.24, -0.34, -0.52), Vector3(20, 30, 0)), Hands.at(Vector3(-0.24, -0.34, -0.52), Vector3(20, -30, 0))]


func grips() -> Array[StringName]:
	return [&"cradle", &"cradle"]


## The "use tool" button while you carry it. Throwing it is a good answer.
func used(who: Player) -> void:
	who.put_down(3.2)


## What to show at the bottom of the screen while you carry it.
func words(who: Player) -> String:
	return "[%s]  throw      [%s]  put down" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")]


func pack() -> Dictionary:
	return {}


func unpack(_d: Dictionary) -> void:
	pass


# ---------------------------------------------------------------- taking it up and putting it down

func prompt(_who: Player) -> String:
	return "Pick up the " + title


func usable(who: Player) -> bool:
	return state in [State.LOOSE, State.ABOARD] and who.carrying == null


func use(who: Player) -> void:
	who.take_up(self)


## Called by the player who takes it up.
func taken(who: Player) -> void:
	_leave_ship()
	state = State.HELD
	holder = who
	freeze = true
	collision_layer = 0
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow()


## Called by the player who lets go of it. "speed" is in metres a second, in the world.
func let_go(at: Transform3D, speed: Vector3) -> void:
	state = State.LOOSE
	holder = null
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	global_transform = at
	collision_layer = LAYER
	collision_mask = HITS
	freeze = false
	linear_velocity = speed
	angular_velocity = Vector3.ZERO
	_still = 0.0
	_touching = null
	reset_physics_interpolation()


## Puts it down on a ship for good, exactly here.
func settle_on(ship: Ship) -> void:
	state = State.ABOARD
	aboard = ship
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(ship)
	if not ship.deck.changed.is_connected(_check_deck):
		ship.deck.changed.connect(_check_deck)
	reset_physics_interpolation()


func leave_ship() -> void:
	_leave_ship()


func _leave_ship() -> void:
	if aboard == null:
		return
	lashed = false
	if is_instance_valid(lash):
		lash.queue_free()
	lash = null
	if aboard.deck.changed.is_connected(_check_deck):
		aboard.deck.changed.disconnect(_check_deck)
	aboard = null
	reparent(Loose.of(self) if Loose.of(self) else get_tree().current_scene)


## The boards under it may have gone.
func _check_deck() -> void:
	if aboard and not aboard.deck.covers(aboard.to_local(global_position), 0.1):
		var at := global_transform
		var speed := aboard.velocity_at(global_position)
		_leave_ship()
		let_go(at, speed)


# ---------------------------------------------------------------- moving

func _process(_delta: float) -> void:
	if state == State.HELD:
		_follow()


func _follow() -> void:
	if not is_instance_valid(holder):
		return
	var eyes := holder.camera.global_transform
	global_transform = Transform3D(Basis(Vector3.UP, eyes.basis.get_euler().y), eyes.origin) * held_at()


func _physics_process(delta: float) -> void:
	match state:
		State.ABOARD:
			aboard.add_weight(global_position, mass)
		State.LOOSE, State.TOWED:
			_float()
			if state == State.LOOSE:
				_watch_for_deck(delta)
			if global_position.y < -60.0:
				queue_free()


## It is on the end of a rope: pulled along flat towards this point, at this many metres a second. Set state to TOWED first, call
## this every physics step, and set it back to LOOSE when the rope is let go.
func tow(to: Vector3, pace: float) -> void:
	var way := Vector3(to.x - global_position.x, 0.0, to.z - global_position.z)
	var want := way.limit_length(1.0) * pace
	var push := (want - Vector3(linear_velocity.x, 0.0, linear_velocity.z)).limit_length(2.0) * mass * 3.2
	apply_central_force(push + Vector3.UP * mass * 1.2) # a rope pulls up a little as well, so it rides over the lip of the sand
	sleeping = false


## How far the hook on its rope is from something it can hold on to, in metres. See hookable.
func hook_gap(at: Vector3) -> float:
	var p := global_transform.affine_inverse() * at
	p.z -= clampf(p.z, -size.z * 0.5, size.z * 0.5)
	return p.length()


## Where the prongs hold on while it is pulled this way: the near end.
func hook_place(way: Vector3) -> Vector3:
	return global_position + global_basis.z * (1.0 if global_basis.z.dot(way) >= 0.0 else -1.0) * size.z * 0.42 + Vector3.UP * size.y * 0.5


## The water pushes up on both ends and the middle by as much as is under it, and drags at whatever is wet.
func _float() -> void:
	var half := Vector3(0, 0, size.z * 0.5 * 0.8)
	var thick := maxf(minf(size.x, size.y), 0.05)
	_tick += 1
	var spots: Array[Vector3] = [global_basis * -half, Vector3.ZERO, global_basis * half]
	var wet := 0.0
	for i in 3:
		var p := global_position + spots[i]
		if (_tick + i) % 3 == 0 or _tick < 4: # asking for the height of the sea is dear
			_heights[i] = Sea.height_at(p.x, p.z)
		var under := clampf((_heights[i] - p.y) / thick + 0.5, 0.0, 1.0)
		if under > 0.0:
			wet += under / 3.0
			apply_force(Vector3.UP * (mass / density) * 9.8 * under / 3.0, spots[i])
	if wet > 0.0:
		var drift := Drift.of(self)
		var flow := Vector3.ZERO
		if drift: # the current is weak where the water is calm, or your logs would wander off
			var here := drift.flow_at(Vector2(global_position.x, global_position.z))
			flow = Vector3(here.x, 0.0, here.y) * 0.3 * smoothstep(0.35, 0.9, Sea.calm_at(global_position.x, global_position.z) / maxf(Sea.roughness, 0.1))
		apply_central_force((flow - linear_velocity) * mass * wet * Vector3(1.3, 2.6, 1.3))
		apply_torque(-angular_velocity * mass * wet * (size.length_squared() / 12.0) * 2.4)
		sleeping = false


## Lying still on a ship for a moment means it has been put down there.
func _watch_for_deck(delta: float) -> void:
	_touching = null
	for b in get_colliding_bodies():
		if b is Ship:
			_touching = b as Ship
	if _touching == null:
		_still = 0.0
		return
	var slip := (linear_velocity - _touching.velocity_at(global_position)).length()
	_still = _still + delta if slip < 0.35 and angular_velocity.length() < 0.8 else 0.0
	if _still > STILL_FOR and _touching.deck.covers(_touching.to_local(global_position)):
		global_transform = _touching.carry_all(global_transform) # the ship has moved on in this step and it has not, yet
		settle_on(_touching)
