class_name Player
extends CharacterBody3D
## A person. Walks, jumps, swims, dives and climbs, on land or on a moving ship.

signal stepped(ground: StringName)
signal jumped
signal landed(speed: float)
signal splashed(speed: float)
signal climbed
signal looking_at(thing: Node)
signal hooked(thing: Flotsam) ## your hook has caught something
signal grabbed(thing: Flotsam) ## and now it is in your pockets
signal made(kind: StringName) ## you made or built something
signal mended ## you made a chewed piece good again
signal struck(creature: Node) ## your spear found something
signal rested(bunk: Bunk)
signal said(text: String, seconds: float) ## a line for your own screen
signal took_up(thing: Carried) ## you have something big in your arms, or nothing any more

enum Mode { WALK, SWIM, CLIMB, DOWN } ## DOWN is on your back: out of health and waiting for your mate, or lying on a bunk

const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.15
const FLAT_HEIGHT := 1.0 ## how much room you need lying flat in the water
const LYING_EYES := 0.36 ## how high your eyes are over the ground when you lie on your back
const GROUND := 16 ## the layer for the land and the sea bed, without rocks, trees or ships

@export_group("Walking")
@export var walk_speed := 3.5
@export var sprint_speed := 5.9
@export var crouch_speed := 1.8
@export var grip := 12.0 ## how sharply you start and stop
@export var jump_height := 1.0
@export var gravity := 17.0 ## heavier than real life so jumps feel snappy
@export var weight := 80.0 ## leans the deck under you

@export_group("Swimming")
@export var swim_speed := 2.8
@export var fast_swim_speed := 4.2
@export var float_line := 1.40 ## how far up your body the water comes when you float
@export var glide := 1.05 ## how quickly the water stops you once you stop swimming. Lower glides further

@export_group("Climbing")
@export var reach := 1.40 ## highest ledge you can climb, measured from your feet
@export var reach_from_water := 1.05 ## highest ledge you can climb when swimming, measured from the water
@export var climb_time := 0.55

@export_group("Looking")
@export var eyes := 1.62
@export var crouched_eyes := 1.02
@export var flat_eyes := 0.78 ## how high they are over the lowest part of you when you lie flat in the water
@export var use_distance := 2.6

@export var number := 0 ## 0 is the first player, 1 the second. Set it before the player goes into the world

var hud: Hud = null ## your own screen
var carrying: Carried = null ## something big that you have in your arms or on your shoulder
var helping: Carried = null ## what they have the other end of, while somebody else carries it. See cargo.gd
var holding_on: Node = null ## something aboard that you have hold of: the tiller, the winch, a boom. See take_hold()
var own_layer := 0 ## the picture layer that only you see, for your hands and the marks on your own screen
var body_layer := 0 ## the picture layer of your body, which everyone sees but you
var mode := Mode.WALK
var in_bed := false ## lying in a bunk, waiting for the other to lie down as well
var ship: Ship = null ## the ship you are aboard, if any
var yaw := 0.0 ## which way you face. Measured from the ship's bow while you are aboard
var pitch := 0.0
var crouching := false
var kept_down := false ## you stay down without the button, for as long as a job says so
var depth := 0.0 ## how far your feet are below the water. Negative when you are above it
var eyes_under := false
var effort := 0.0 ## how hard you are swimming: 0 is hanging still, 1 is swimming, 2 is flat out
var stroke := 0.0 ## where you are in a stroke of arms and legs. Each whole number is the start of a pull, and the second half is the glide
var flat := 0.0 ## 0 is upright in the water and 1 is stretched out along it. Your lowest point comes up as you lie down, and your eyes stay where they are

@onready var controls: PlayerInput = $Controls
@onready var sounds: PlayerSounds = $Sounds
@onready var pockets: Pockets = $Pockets
@onready var needs: Needs = $Needs
@onready var builder: Builder = $Builder
@onready var goals: Goals = $Goals
@onready var outfit: Outfit = $Outfit
@onready var first_aid: FirstAid = $FirstAid
@onready var mate: Mate = $Mate
@onready var hands: Hands = $Camera/Hands
@onready var head: Camera3D = $Camera ## where your eyes are. Hang things on this one: your hands and lamps are there
@onready var camera: Camera3D = $Camera ## the one that draws your picture. With two players that is another one, in your half of the screen. See views.gd
@onready var shape: CollisionShape3D = $Shape
@onready var use_ray: RayCast3D = $Camera/UseRay

var _capsule: CapsuleShape3D
var _was_on_floor := false
var _since_floor := 0.0
var _fall_speed := 0.0
var _crouch_locked := false # a controller tap crouches until the next tap
var _sprint_locked := false
var _eye_height := 1.62
var _dip := 0.0
var _dip_speed := 0.0
var _steps := 0.0 # counts up by one for each step, wherever you are in it
var _bob := 0.0
var _push_time := 0.0
var _last_water := 0.0
var _last_water_known := false
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_clock := 0.0
var _climb_after := false # crouch once up, if there is no room to stand
var _down_after := false # or lie down again, if somebody pulled you up like that
var _target: Node = null
var _until_check := 0.0
var _shake := 0.0
var _shake_clock := 0.0
var _pace := 0.0 # how fast you are walking just now, 1 is a normal walk
var _since_jump := 0.0 # seconds before you can take hold of a ladder again
var _flat_before := 0.0
var _roll := 0.0 # how far you lean into a turn under water
var _turn_speed := 0.0
var _swim_clock := 0.0


func _ready() -> void:
	process_physics_priority = 0
	_capsule = shape.shape.duplicate()
	shape.shape = _capsule
	platform_floor_layers = 0 # the ship carries us itself, exactly
	platform_wall_layers = 0
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	head.top_level = true
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	yaw = global_rotation.y
	global_rotation = Vector3.ZERO
	use_ray.add_exception(self)
	own_layer = 1 << (10 + number)
	body_layer = 1 << (12 + number)
	head.cull_mask = 0xFFFFF & ~(body_layer | (0b11 << 10)) | own_layer # everything but your own body and what is meant for the other one
	only_mine(hands)


## Makes this, and everything in it, something that only this player can see.
func only_mine(what: Node) -> void:
	if what is VisualInstance3D and not what is Light3D:
		(what as VisualInstance3D).layers = own_layer
	for n in what.get_children():
		only_mine(n)


# ---------------------------------------------------------------- every frame: looking around

func _process(delta: float) -> void:
	var turn := controls.take_look(delta)
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, -1.52, 1.52)

	var want := crouched_eyes if crouching else eyes
	if mode == Mode.DOWN:
		want = LYING_EYES
	_eye_height = lerpf(_eye_height, want, 1.0 - exp(-13.0 * delta))
	var lying := lerpf(_flat_before, flat, Engine.get_physics_interpolation_fraction()) * (eyes - flat_eyes)
	_lean_into_it(turn.x, delta)
	# Your knees bend as you land. This is a spring, and a spring worked out in big steps flies apart,
	# so on a slow computer it is worked out several times for each picture.
	var left := minf(delta, 0.25)
	while left > 0.0:
		var d := minf(left, 1.0 / 60.0)
		_dip_speed += (-_dip * 210.0 - _dip_speed * 21.0) * d
		_dip += _dip_speed * d
		left -= d

	var feet := get_global_transform_interpolated().origin
	var facing := yaw + (ship.smooth_yaw() if ship else 0.0)
	# Your head is lowest as each foot lands, which is also when it makes its sound.
	_bob = lerpf(_bob, -cos(_steps * TAU) * 0.014 if mode == Mode.WALK else 0.0, 1.0 - exp(-18.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.8)
	_shake_clock += delta
	var rattle := _shake * _shake * 0.07
	var turned := Vector3(pitch + sin(_shake_clock * 41.0) * rattle, facing + sin(_shake_clock * 33.0 + 1.0) * rattle, _roll + sin(_shake_clock * 37.0 + 2.0) * rattle * 0.8)
	head.global_transform = Transform3D(Basis.from_euler(turned), feet + Vector3.UP * (_eye_height - lying + _dip + _bob))
	if camera != head:
		camera.global_transform = head.global_transform
	eyes_under = camera.global_position.y < Sea.height_at(camera.global_position.x, camera.global_position.z) - 0.02


## Which camera draws your picture from now on. Nothing is the one in your own head, as with one player.
func look_through(eye: Camera3D) -> void:
	camera = eye if eye else head
	if eye:
		eye.near = head.near
		eye.far = head.far
		eye.cull_mask = head.cull_mask
		eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		eye.global_transform = head.global_transform


## Under water you roll a little into a turn, and sway as you hang there.
func _lean_into_it(turned: float, delta: float) -> void:
	var under := mode == Mode.SWIM and eyes_under
	_turn_speed = lerpf(_turn_speed, clampf(turned / maxf(delta, 0.001), -2.5, 2.5), 1.0 - exp(-6.0 * delta))
	_swim_clock += delta
	var side := (_facing().inverse() * velocity).x if under else 0.0
	var want := clampf(_turn_speed * -0.045 - side * 0.016, -0.13, 0.13) + sin(_swim_clock * 0.62) * 0.010 if under else 0.0
	_roll = lerpf(_roll, want, 1.0 - exp(-(3.2 if under else 9.0) * delta))


# ---------------------------------------------------------------- every physics step: moving

func _physics_process(delta: float) -> void:
	if holding_on and (not is_instance_valid(holding_on) or mode != Mode.WALK or (ship == null and not holding_on.has_method(&"works_ashore")) or carrying or builder.active):
		let_go()
	depth = Sea.height_at(global_position.x, global_position.z) - global_position.y
	_flat_before = flat
	match mode:
		Mode.WALK: _walk(delta)
		Mode.SWIM: _swim(delta)
		Mode.CLIMB: _climb(delta)
		Mode.DOWN: _lie(delta)
	_until_check -= delta
	if _until_check <= 0.0:
		_until_check = 0.4
		_get_out_of_the_ground()
	_look_for_things()


## A safety net. The land is only a thin skin, so anyone who somehow got under it would be stuck there.
## If there is ground overhead, lift them back on top. Land with caves in it will need something cleverer.
func _get_out_of_the_ground() -> void:
	if ship or mode == Mode.CLIMB:
		return
	var feet := global_position
	var from := Vector3(feet.x, maxf(feet.y, 0.0) + 60.0, feet.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, feet + Vector3.UP * 0.5, GROUND))
	if hit.is_empty():
		return
	global_position = (hit.position as Vector3) + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	mode = Mode.WALK
	_last_water_known = false
	reset_physics_interpolation()


func _walk(delta: float) -> void:
	_choose_crouch()
	var push := controls.move()
	if holding_on:
		push = holding_on.call(&"walk", self, push)
	var sprinting := _choose_sprint(push)
	var speed := crouch_speed if crouching else (sprint_speed if sprinting else walk_speed)
	var wading := 0.0 if ship else clampf((depth - 0.3) / 0.9, 0.0, 1.0) # the sea can stand higher than the boards of a big ship
	speed *= lerpf(1.0, 0.45, wading) * needs.pace() * outfit.walk_pace() # wading is slow, and so are you when parched
	if carrying or helping:
		speed *= 1.0 - (carrying if carrying else helping).slows
	var want := _facing() * Vector3(push.x, 0.0, -push.y) * speed

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor():
		flat = flat.lerp(want, 1.0 - exp(-grip * delta))
	elif push != Vector2.ZERO:
		flat = flat.move_toward(want, 11.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	_since_floor = 0.0 if is_on_floor() else _since_floor + delta
	if _hold_the_ladder(want):
		pass
	elif is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y = maxf(velocity.y - gravity * delta, -28.0)

	if controls.take(&"jump"):
		var ledge := _find_ledge(global_position.y + 0.45, global_position.y + reach)
		if not ledge.is_empty() and push.y > 0.1:
			_start_climb(ledge)
			return
		if _since_floor < 0.12 and not crouching:
			velocity.y = sqrt(2.0 * gravity * jump_height) + (ship.velocity_at(global_position).y if ship else 0.0)
			_since_floor = 1.0
			_since_jump = 0.5
			jumped.emit()
		elif crouching:
			_crouch_locked = false
	elif not is_on_floor() and velocity.y < 1.5 and push.y > 0.3 and controls.held(&"jump"):
		# holding jump grabs a ledge on the way past
		var ledge := _find_ledge(global_position.y + 0.45, global_position.y + reach)
		if not ledge.is_empty():
			_start_climb(ledge)
			return

	_fall_speed = -velocity.y
	move_and_slide()
	_ride()
	_feet(delta)

	if depth > float_line - 0.08:
		_enter_water()


func _swim(delta: float) -> void:
	var push := controls.move()
	var sinking := controls.held(&"crouch")
	var rising := controls.held(&"jump")
	var too_deep := depth - _floats_at() # above 0 means lower than you would float
	var look_down := pitch < -0.35 and push.y > 0.1
	var under := too_deep > 0.45

	var way := _facing()
	if under or look_down:
		way = way * Basis(Vector3.RIGHT, pitch)
	var want := way * Vector3(push.x, 0.0, -push.y)
	if sinking:
		want.y -= 0.9
	if rising and too_deep > 0.0:
		want.y += 0.9
	want = want.limit_length(1.0)
	var hard := _swims_hard(push, rising or sinking)
	effort = lerpf(effort, want.length() * (2.0 if hard else 1.0), 1.0 - exp(-6.0 * delta))
	var speed := (fast_swim_speed if hard else swim_speed) * needs.pace() * outfit.swim_pace()
	if carrying or helping:
		speed *= 1.0 - (carrying if carrying else helping).slows

	# You move in strokes: a pull that pushes you on, and then a glide. The sea keeps a good part of your speed.
	stroke += delta * lerpf(0.55, 1.15, clampf(effort - 1.0, 0.0, 1.0)) * clampf(effort, 0.0, 1.0)
	var pull := sin(clampf(fposmod(stroke, 1.0) / 0.5, 0.0, 1.0) * PI) # 0 to 1 and back in the first half
	want *= speed * (lerpf(0.80, 1.42, pull) if under else 1.0)
	var working := want != Vector3.ZERO
	var ease_in := 1.0 - exp(-(3.6 if not under else (2.5 if working else glide)) * delta)
	velocity.x = lerpf(velocity.x, want.x, ease_in)
	velocity.z = lerpf(velocity.z, want.z, ease_in)
	if too_deep < 0.5 and want.y > -0.4 * speed / swim_speed:
		# close to the surface: bob up to it and follow the waves
		var water := (Sea.height_at(global_position.x, global_position.z) - _last_water) / delta if _last_water_known else 0.0
		velocity.y = lerpf(velocity.y, clampf(too_deep * 5.0, -4.0, 2.6) + clampf(water, -2.0, 2.0), 1.0 - exp(-7.0 * delta))
	else:
		# Near the top your lungs lift you. Deep down they are squeezed, and you hang there or sink a little.
		var lift := lerpf(0.20, -0.07, clampf(too_deep / 9.0, 0.0, 1.0))
		if working: # someone who fell in and swims for the raft wants to be on top. Look down a little to stay under
			lift = 0.8 * (1.0 - smoothstep(0.6, 1.8, too_deep)) if pitch > -0.15 and not sinking else 0.0
		velocity.y = lerpf(velocity.y, want.y + lift, ease_in)
		if too_deep < 0.0:
			velocity.y = minf(velocity.y, 0.0)
	velocity.y = outfit.pulls(velocity.y, too_deep, delta)
	_last_water = Sea.height_at(global_position.x, global_position.z)
	_last_water_known = true

	_lie_down(1.0 if under else 0.0, delta)
	too_deep = _last_water - global_position.y - _floats_at()
	move_and_slide()

	# Climb out: swim against something low enough, or press jump beside it.
	var surface := _last_water
	if too_deep < 0.9 and push.y > 0.3:
		var ledge := _find_ledge(surface - 0.35, surface + reach_from_water, true)
		_push_time = _push_time + delta if not ledge.is_empty() else 0.0
		if not ledge.is_empty() and (_push_time > 0.16 or controls.take(&"jump", 0.4)):
			_start_climb(ledge)
			return
	else:
		_push_time = 0.0

	# Walk out: the bottom has come up to meet your feet.
	depth = _last_water - global_position.y
	if depth < float_line - 0.22 and (is_on_floor() or test_move(global_transform, Vector3.DOWN * 0.25)):
		if flat <= 0.0 or _has_room(global_position, STAND_HEIGHT):
			_leave_water()


## How far up from your lowest point the water comes when you float.
func _floats_at() -> float:
	return lerpf(float_line, float_line - (eyes - flat_eyes), flat)


## Under water you stretch out along your way. Your eyes stay where they are and your legs come up behind you, so you
## fit through a hatch, and can put your nose right down to the sand. Near the top your legs go down again.
func _lie_down(want: float, delta: float) -> void:
	var to := move_toward(flat, want, delta * 2.4)
	if to == flat:
		return
	var up := (to - flat) * (eyes - flat_eyes)
	if up < 0.0 and test_move(global_transform, Vector3.UP * (up - 0.02)):
		return # there is something right under you. Stay as you are
	flat = to
	_capsule.height = lerpf(STAND_HEIGHT, FLAT_HEIGHT, flat)
	shape.position.y = _capsule.height * 0.5
	global_position.y += up


## On your feet, or about to be. Your eyes stay where they are.
func _straighten_up() -> void:
	global_position.y -= flat * (eyes - flat_eyes)
	flat = 0.0
	_flat_before = 0.0
	effort = 0.0
	_stand_up_shape(true)


func _climb(delta: float) -> void:
	_climb_clock += delta / climb_time
	var t := minf(_climb_clock, 1.0)
	var up := smoothstep(0.0, 0.70, t)
	var over := smoothstep(0.35, 1.0, t)
	var p := Vector3(lerpf(_climb_from.x, _climb_to.x, over), lerpf(_climb_from.y, _climb_to.y, up), lerpf(_climb_from.z, _climb_to.z, over))
	global_position = ship.global_transform * p if ship else p
	velocity = Vector3.ZERO
	if t >= 1.0:
		mode = Mode.DOWN if _down_after else Mode.WALK
		_down_after = false
		_since_floor = 0.0
		_was_on_floor = true
		if _climb_after:
			_crouch_locked = true


## Walk into a ladder and you go up it. Step back and you go down. Stand still and you hang on. Jump to let go.
func _hold_the_ladder(want: Vector3) -> bool:
	if _since_jump > 0.0:
		_since_jump -= get_physics_process_delta_time()
		return false
	var rungs := Ladder.at(self)
	if rungs == null:
		return false
	var up := want.dot(rungs.ahead())
	if is_on_floor() and up < 0.3:
		return false
	velocity.y = Ladder.PACE * (1.0 if up > 0.3 else (-1.0 if up < -0.3 else 0.0))
	if up < -0.3: # stay on it on the way down
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		_since_floor = 0.0 # so that you can jump off it
	return true


# ---------------------------------------------------------------- on your back

## You go down where you are, and can only look about until get_up().
func lie_down() -> void:
	builder.leave()
	hands.drop_everything()
	put_down()
	mode = Mode.DOWN
	flat = 0.0
	_flat_before = 0.0
	effort = 0.0
	_stand_up_shape(false)
	pitch = maxf(pitch, 0.5)


func get_up() -> void:
	if mode != Mode.DOWN and not _down_after:
		return
	_down_after = false
	if mode == Mode.DOWN:
		mode = Mode.WALK # and in deep water that turns into swimming by itself
	_stand_up_shape(true)
	_since_floor = 0.0
	_last_water_known = false


## You lie where you fell. In the water you come up and float on your back.
func _lie(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-2.5 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-2.5 * delta))
	if ship == null and depth > 0.15:
		velocity.y = lerpf(velocity.y, clampf((depth - 0.16) * 5.0, -2.5, 2.6), 1.0 - exp(-7.0 * delta))
		if is_on_ceiling(): # under a raft. Slide out from there
			var out := global_position - Drift.of(self).ship.global_position
			velocity += Vector3(out.x, 0.0, out.z).normalized() * 6.0 * delta
	else:
		velocity.y = 0.0 if is_on_floor() else maxf(velocity.y - gravity * delta, -28.0)
	move_and_slide()
	_ride()
	_was_on_floor = is_on_floor()


## Somebody pulls you up to a spot beside them, on a ship or on land.
func be_pulled_up(spot: Vector3, on: Ship) -> void:
	var was_down := mode == Mode.DOWN
	_start_climb({"spot": spot, "on": on, "low": false})
	_down_after = was_down


# ---------------------------------------------------------------- being carried by a ship

## Moves you along with the deck. Your own walking is worked out first, against the deck where it was,
## then this puts you exactly where the deck went. That is why you never slide or jitter.
func _ride() -> void:
	if is_on_floor():
		var under := move_and_collide(Vector3.DOWN * 0.3, true)
		if under:
			_board(under.get_collider() as Ship)
	if ship == null:
		return
	velocity = velocity.rotated(Vector3.UP, ship.turned()) # or a jump would drift off to one side while it turns
	if is_on_floor():
		ship.add_weight(global_position, weight)
		global_position = ship.carry(global_position)
	elif ship.is_over_deck(global_position):
		global_position += ship.slide(global_position) # in the air: keep up with the ship, but rise and fall normally
	else:
		_board(null)


func _board(other: Ship) -> void:
	if other == ship:
		return
	if ship:
		yaw += ship.global_rotation.y
		velocity += ship.velocity_at(global_position)
	if other:
		yaw -= other.global_rotation.y
		var v := other.velocity_at(global_position)
		velocity -= Vector3(v.x, 0.0, v.z)
	yaw = wrapf(yaw, -PI, PI)
	ship = other


# ---------------------------------------------------------------- water

func _enter_water() -> void:
	if carrying and not carrying.swims:
		put_down()
	_board(null)
	mode = Mode.SWIM
	_crouch_locked = false
	_stand_up_shape(true)
	_last_water_known = false
	_push_time = 0.0
	splashed.emit(absf(velocity.y))
	velocity.y *= 0.45
	velocity.x *= 0.7
	velocity.z *= 0.7


func _leave_water() -> void:
	mode = Mode.WALK
	_eye_height = eyes - flat * (eyes - flat_eyes) # and up from there
	flat = 0.0
	_flat_before = 0.0
	effort = 0.0
	_stand_up_shape(true)
	_since_floor = 0.0
	velocity.y = 0.0


# ---------------------------------------------------------------- climbing

## Looks for a top just ahead, between two heights, with room to stand on it. Empty if there is none.
## Coming out of the water you can reach further, and a steep bank will do.
func _find_ledge(lowest: float, highest: float, wet := false) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var ahead := _facing() * Vector3.FORWARD
	var over_head := Vector3(global_position.x, highest + 0.12, global_position.z)
	# nobody climbs up through a ceiling
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.7, over_head, collision_mask, [get_rid()])).is_empty():
		return {}
	var flattest := cos(floor_max_angle) + 0.01 if wet else 0.72
	for distance: float in ([0.42, 0.58, 0.76, 0.96, 1.18] if wet else [0.42, 0.58, 0.76]):
		var top := over_head + ahead * distance
		var clear := PhysicsRayQueryParameters3D.create(over_head, top, collision_mask, [get_rid()])
		if not space.intersect_ray(clear).is_empty():
			return {}
		var down := PhysicsRayQueryParameters3D.create(top, Vector3(top.x, lowest, top.z), collision_mask, [get_rid()])
		var hit := space.intersect_ray(down)
		if hit.is_empty() or hit.normal.y < flattest:
			continue
		# step a little further on if the top carries on, so you do not balance on the edge
		var spot: Vector3 = hit.position
		var level: float = hit.normal.y
		var on := spot + ahead * 0.34
		var deeper := space.intersect_ray(PhysicsRayQueryParameters3D.create(on + Vector3.UP * 0.3, on - Vector3.UP * 0.2, collision_mask, [get_rid()]))
		if not deeper.is_empty() and deeper.normal.y > flattest:
			spot = deeper.position
			level = deeper.normal.y
		for tall: float in [STAND_HEIGHT, CROUCH_HEIGHT]:
			if _has_room(spot, tall, level):
				return {"spot": spot, "on": hit.collider, "low": tall < STAND_HEIGHT}
	return {}


## Could someone stand here?
func has_room(feet: Vector3) -> bool:
	return _has_room(feet, STAND_HEIGHT)


## "level" is how upright the ground is: 1 is flat. On a slope the round end of your body sits a little higher.
func _has_room(feet: Vector3, tall: float, level := 1.0) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = _capsule.radius * 0.9
	body.height = tall - 0.08
	feet.y += body.radius * (1.0 / maxf(level, 0.5) - 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (tall * 0.5 + 0.07))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _start_climb(ledge: Dictionary) -> void:
	if flat > 0.0:
		_straighten_up()
	_board(ledge.on as Ship)
	mode = Mode.CLIMB
	_climb_clock = 0.0
	_climb_after = ledge.low
	_push_time = 0.0
	var spot: Vector3 = ledge.spot + Vector3.UP * 0.02
	# The ledge was measured against the deck where it was at the start of this step.
	_climb_from = ship.to_local(ship.carry(global_position)) if ship else global_position
	_climb_to = ship.to_local(ship.carry(spot)) if ship else spot
	climbed.emit()


# ---------------------------------------------------------------- small things

## Your heading as a rotation.
func _facing() -> Basis:
	return Basis(Vector3.UP, yaw + (ship.global_rotation.y if ship else 0.0))


func _choose_sprint(push: Vector2) -> bool:
	if controls.using_controller:
		if controls.take(&"sprint", 0.3):
			_sprint_locked = true
		if push.y < 0.5:
			_sprint_locked = false
		return _sprint_locked
	return controls.held(&"sprint") and push.y > 0.1


## The same button makes you swim flat out, and that works straight up and down as well.
func _swims_hard(push: Vector2, up_or_down: bool) -> bool:
	if controls.using_controller:
		if controls.take(&"sprint", 0.3):
			_sprint_locked = true
		if push.length() < 0.5 and not up_or_down:
			_sprint_locked = false
		return _sprint_locked
	return controls.held(&"sprint") and (push.y > 0.1 or up_or_down)


func _choose_crouch() -> void:
	var want := false
	if controls.using_controller:
		if controls.take(&"crouch", 0.3):
			_crouch_locked = not _crouch_locked
		want = _crouch_locked
	else:
		_crouch_locked = _crouch_locked and not _has_room(global_position, STAND_HEIGHT)
		want = controls.held(&"crouch") or _crouch_locked or kept_down
	if want != crouching and (want or _has_room(global_position, STAND_HEIGHT)):
		_stand_up_shape(not want)


func _stand_up_shape(standing: bool) -> void:
	crouching = not standing
	_capsule.height = STAND_HEIGHT if standing else CROUCH_HEIGHT
	shape.position.y = _capsule.height * 0.5


func _feet(delta: float) -> void:
	if is_on_floor():
		if not _was_on_floor and _fall_speed > 1.5:
			_dip_speed -= clampf(_fall_speed * 0.16, 0.0, 1.5)
			landed.emit(_fall_speed)
			_steps = floorf(_steps) + 0.4
			if ship:
				ship.thump(global_position, _fall_speed)
		# Going faster makes your steps longer more than it makes them quicker, as in real life:
		# 1.9 a second crouched, 2.4 at a walk and 2.9 at a sprint.
		var speed := Vector2(velocity.x, velocity.z).length()
		var before := floorf(_steps)
		_pace = lerpf(_pace, clampf(speed / walk_speed, 0.0, 1.5), 1.0 - exp(-9.0 * delta))
		if speed > 0.3:
			_steps += pow(speed, 0.35) / 0.65 * delta
		elif speed < 0.05:
			_steps = before + 0.55 # so the first step comes soon after setting off
		if floorf(_steps) > before:
			stepped.emit(ground())
	else:
		_pace = lerpf(_pace, 0.0, 1.0 - exp(-9.0 * delta))
	_was_on_floor = is_on_floor()


## What you are standing on. Decides the sound of your steps.
func ground() -> StringName:
	if ship:
		return &"wood"
	if depth > 0.05:
		return &"water"
	var solid := Footing.under(self)
	if solid != &"":
		return solid
	if global_position.distance_to(Vector3(150.0, 0.0, -78.0)) < 50.0: # nothing but the freighter stands out of the sea there
		return &"metal"
	return &"grass" if depth < -1.75 else &"sand"


## Takes hold of something that is part of a ship. Your tools are away until you let go. It needs these functions:
## walk(who, push) -> Vector2 gets your steps first and gives back what is left of them, words(who) is the hint on your
## screen, pose(who) and grips() are your hands, as in HandTool. If it has let_go(who), that is called when you let go.
func take_hold(of: Node) -> void:
	if holding_on == of or carrying or mode != Mode.WALK:
		return
	let_go()
	hands.drop_everything()
	holding_on = of


func let_go() -> void:
	var was := holding_on
	holding_on = null
	if is_instance_valid(was) and was.has_method(&"let_go"):
		was.call(&"let_go", self)


## Takes something big in your arms. Your tools are away until you put it down.
func take_up(thing: Carried) -> void:
	if carrying or builder.active or not (mode == Mode.WALK or (mode == Mode.SWIM and thing.swims)):
		return
	carrying = thing
	hands.drop_everything()
	thing.taken(self)
	took_up.emit(thing)
	sounds.play("stow", -18.0, 0.06, 0.85)


## Lets go of it in front of you. "hard" is how fast you throw it, in metres a second.
func put_down(hard := 0.0) -> void:
	var thing := hand_over()
	if thing == null:
		return
	var ahead := _facing() * Vector3.FORWARD
	var from := global_position + Vector3.UP * (0.9 if hard <= 0.0 else 1.35)
	var reach := 0.35 + thing.size.z * 0.5 if absf((thing.global_basis * Vector3.BACK).dot(ahead)) > 0.7 else 0.35 + thing.size.x * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, from + ahead * (reach + 0.3), collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var out := reach if hit.is_empty() else maxf(from.distance_to(hit.position) - 0.35, 0.0)
	var speed := velocity + (ship.velocity_at(global_position) if ship else Vector3.ZERO)
	speed += (-camera.global_basis.z + Vector3.UP * 0.25).normalized() * hard + ahead * (0.4 if hard <= 0.0 else 0.0)
	thing.let_go(Transform3D(thing.global_basis, from + ahead * out), speed)


## Gives up what you carry without dropping it, to a bench or a friend. Whoever calls this has to put it somewhere.
func hand_over() -> Carried:
	var thing := carrying
	carrying = null
	if thing:
		took_up.emit(null)
	return thing


func _look_for_things() -> void:
	var found: Node = null
	if use_ray.is_colliding() and not builder.active and holding_on == null: # the same button takes things apart while you build
		var n := use_ray.get_collider() as Node
		if n and n != carrying and n.has_method(&"use") and (not n.has_method(&"usable") or n.call(&"usable", self)):
			found = n
	elif mode == Mode.WALK and not builder.active: # somebody on a boat beside you, close enough to call across to
		for n in get_tree().get_nodes_in_group(&"hailable"):
			if n.call(&"can_hail", self):
				found = n
	var rod := hands.tool_named(&"rod") as RodTool
	if rod and rod.can_lift(self) and holding_on == null: # a beaten fish won't lie there long, so it comes before whatever stands in the way
		found = rod.spot
	if found and carrying and carrying.has_method(&"comes_first") and carrying.call(&"comes_first", self, found): # the end of a tow line, with a mast in the way
		found = null
	if found != _target:
		_target = found
		looking_at.emit(found)
	if _target and is_instance_valid(_target) and controls.take(&"interact"):
		if not StormDeck.press(self, _target): # big things on a raft are tied down by holding the button, so a press waits to see
			_target.call(&"use", self)


## Rattles your view. 1 is a hard knock.
func shake(strength: float) -> void:
	_shake = clampf(_shake + strength, 0.0, 1.2)


## Where you are in a stride, for anything that should move with your steps. Nothing while you stand still.
func stride() -> Vector2:
	var s := sin(_steps * PI)
	return Vector2(s, s) * _pace


func say(text: String, seconds := 4.0) -> void:
	said.emit(text, seconds)


## A reminder on your own screen. Call it again and again for as long as it is true.
func hint(text: String) -> void:
	if hud:
		hud.hint(text)


func rest(bunk: Bunk) -> void:
	rested.emit(bunk)


## Puts you somewhere, standing still. Used to start, to wake up, and if something goes badly wrong.
func go_home(at: Transform3D) -> void:
	put_down()
	let_go()
	_down_after = false
	_board(null)
	mode = Mode.WALK
	flat = 0.0
	_flat_before = 0.0
	effort = 0.0
	_stand_up_shape(true)
	velocity = Vector3.ZERO
	global_position = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	_last_water_known = false
	_since_floor = 0.0
	reset_physics_interpolation()
	controls.forget_everything()
