class_name Cargo
extends Carried
## Something a job is about: a crate, a tub or a barrel that somebody wants, in one piece. The scenes are cargo_<what>.tscn.
##
## What is fragile has a condition, from 1 down to 0. It drops when the thing is knocked, falls or rolls, and you hear it and see
## it. What is heavy slows you down a lot, until somebody takes the other end. Nothing here ever sinks or drifts off for good.

signal knocked(how_much: float) ## it has lost this much of its condition

const BEARS := 1.9 ## metres a second. A bump slower than this does no harm
const BREAKS := 0.105 ## how much of it goes for each metre a second over that
const BEARS_A_FALL := 5.6 ## how fast whoever carries it may land. A jump on the spot is less than this
const TWO_ARE_FASTER := 0.42 ## how much of the slowness is left once somebody has the other end
const REACH := 3.1 ## metres between the two of them before the second one has to let go
const WORDS := [[0.97, "as good as new"], [0.8, "a little shaken"], [0.55, "knocked about"], [0.25, "half of it broken"], [-1.0, "mostly bits"]]

@export var fragile := false ## knocks count
@export var heavy := false ## two can carry it faster
@export var inside := "" ## what is in it, in words, for whoever asks
@export var rattle := &"plop" ## the sound of what is in it when it gets a knock

var condition := 1.0
var wanted_by := 0 ## the number of the note it belongs to, see Jobs.offers. 0 is nobody's
var opened := false ## somebody has had a look inside
var helper: Player = null ## who has the other end
var called := "" ## a name of its own, if it has one

@onready var reaches := get_node_or_null(^"Use") as Area3D ## a bigger thing to look at, for as long as it floats

var _before := Vector3.ZERO # how fast it went in the step before
var _calm := 0.0 # seconds before another knock counts
var _usual := 0.0
var _carrier: Player = null
var _tied := Vector3.INF # to a buoy, here
var _shared := 0.0 # 0 in one person's arms, 1 between two
var _mate_at := Vector3.INF


func _ready() -> void:
	super()
	precious = true
	hookable = true
	_usual = slows
	add_to_group(&"cargo")


## The one that belongs to this note, or null.
static func for_note(near: Node, id: int) -> Array[Cargo]:
	var out: Array[Cargo] = []
	for n in near.get_tree().get_nodes_in_group(&"cargo"):
		if n is Cargo and (n as Cargo).wanted_by == id and not n.is_queued_for_deletion():
			out.append(n as Cargo)
	return out


# ---------------------------------------------------------------- carrying it

func held_at() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, -0.36 - size.y * 0.42, -0.36 - minf(size.z, size.x) * 0.5))


func pose() -> Array[Transform3D]:
	var out := size.x * 0.5 - 0.02
	var ahead := -0.34 - minf(size.z, size.x) * 0.5
	return [Hands.at(Vector3(out, -0.40 - size.y * 0.42, ahead), Vector3(16, 34, 0)), Hands.at(Vector3(-out, -0.40 - size.y * 0.42, ahead), Vector3(16, -34, 0))]


func prompt(who: Player) -> String:
	if state == State.HELD:
		return "Let go of your end" if helper == who else "Take the other end"
	return "Pick up the %s" % title


func usable(who: Player) -> bool:
	if state == State.HELD:
		return heavy and holder != who and who.carrying == null and (helper == null or helper == who)
	return super(who)


func use(who: Player) -> void:
	if state != State.HELD:
		super(who)
	elif helper == who:
		_lose_helper()
	else:
		helper = who
		slows = _usual * TWO_ARE_FASTER
		who.hands.drop_everything()
		who.helping = self
		who.sounds.play("stow", -19.0, 0.06, 0.8)
		who.say("You have the other end. Stay close", 2.5)
		if holder:
			holder.say("Your mate has the other end", 2.5)


func _lose_helper() -> void:
	if is_instance_valid(helper) and helper.helping == self:
		helper.helping = null
	helper = null
	slows = _usual


func _exit_tree() -> void:
	_lose_helper()


## In your arms, or between the two of you when somebody has the other end.
func _follow() -> void:
	super()
	_shared = move_toward(_shared, 1.0 if is_instance_valid(helper) else 0.0, get_process_delta_time() * 4.0)
	if is_instance_valid(helper):
		_mate_at = helper.global_position
	if _shared <= 0.0 or not is_instance_valid(holder) or not _mate_at.is_finite():
		return
	var by := _mate_at - holder.global_position
	var way := Vector3(by.x, 0.0, by.z)
	if way.length() < 0.3:
		return
	var at := holder.global_position + by * 0.5 + Vector3.UP * 0.74
	at = global_position + (at - global_position).limit_length(0.9)
	var along := atan2(-way.x, -way.z) + (0.0 if size.z >= size.x else PI * 0.5)
	global_transform = global_transform.interpolate_with(Transform3D(Basis(Vector3.UP, along), at), smoothstep(0.0, 1.0, _shared))


## What it says at the bottom while you carry it. Throwing something fragile is a choice, so it says so.
func words(who: Player) -> String:
	return "[%s]  %s      [%s]  put down" % [who.controls.button_name(&"use_tool"), "throw, and hope" if fragile else "throw", who.controls.button_name(&"aim")]


## How it is, in a few words.
func how_it_is() -> String:
	for row: Array in WORDS:
		if condition > row[0]:
			return row[1]
	return ""


func taken(who: Player) -> void:
	super(who)
	collision_layer = LAYER if heavy else 0 # so that your mate can take the other end
	_carrier = who
	if not who.landed.is_connected(_on_landed):
		who.landed.connect(_on_landed)


func let_go(at: Transform3D, speed: Vector3) -> void:
	_lose_helper()
	if is_instance_valid(_carrier):
		if _carrier.landed.is_connected(_on_landed):
			_carrier.landed.disconnect(_on_landed)
		var own := _carrier.velocity + (_carrier.ship.velocity_at(_carrier.global_position) if _carrier.ship else Vector3.ZERO)
		if speed.distance_to(own) < 1.0 and _carrier.mode == Player.Mode.WALK: # put down with care, and not dropped from the chest
			at.origin.y = _set_down_at(at.origin)
			speed.y = 0.0
	_carrier = null
	super(at, speed)
	_before = speed
	_calm = 0.08


## Somebody has put it here with care: it stands on whatever is under it, and it hasn't been knocked.
func stand_at(at: Transform3D) -> void:
	at.origin.y = _set_down_at(at.origin + Vector3.UP * 0.7)
	global_transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_before = Vector3.ZERO
	_calm = 1.5
	reset_physics_interpolation()


## How high its middle is when it stands on whatever is under it here.
func _set_down_at(from: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.7, HITS | 16)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return from.y if hit.is_empty() else (hit.position as Vector3).y + size.y * 0.5 + 0.03


func _on_landed(speed: float) -> void:
	if speed > BEARS_A_FALL:
		knock((speed - BEARS_A_FALL) * 0.05 + 0.04)


# ---------------------------------------------------------------- knocks

## Takes this much off its condition, with a noise. Others may call it too: a wave over the deck, a shark, a thief in a hurry.
func knock(how_much: float) -> void:
	if not fragile or how_much <= 0.0 or condition <= 0.0:
		return
	condition = maxf(condition - how_much, 0.0)
	_show_knocks()
	knocked.emit(how_much)
	WorldSounds.play_at(rattle, global_position, lerpf(-19.0, -8.0, clampf(how_much * 4.0, 0.0, 1.0)), randf_range(0.95, 1.15))
	if condition <= 0.0: # that was the end of it
		WorldSounds.play_at(&"crate_smash", global_position, -10.0, 1.1)
	Bits.dust(self, global_position + Vector3.UP * size.y * 0.5, 0.5)
	var who := holder if holder else _nearest()
	if who:
		who.say("That didn't sound good. The %s is %s" % [title, how_it_is()], 3.0)
		who.controls.rumble(0.2, 0.5, 0.12)


## It leans the more it has been through, and the lid no longer sits right.
func _show_knocks() -> void:
	if not fragile:
		return
	var lean := (1.0 - condition) * 0.30
	for look in get_children():
		if look is MeshInstance3D:
			var usual: Transform3D = look.get_meta(&"usual", look.transform)
			look.set_meta(&"usual", usual)
			var bent := Basis(Vector3.RIGHT, Vector3(lean, 1.0 - lean * 0.18, lean * 0.35), Vector3.BACK)
			look.transform = Transform3D(bent, Vector3.ZERO) * usual


func _nearest() -> Player:
	var best: Player = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(global_position) < 14.0 and (best == null or p.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = p
	return best


## Keeps it near a point on the water, as if on a short rope, until somebody takes it up.
func tie_to(at: Vector3) -> void:
	_tied = at


func untie() -> void:
	_tied = Vector3.INF


func _physics_process(delta: float) -> void:
	super(delta)
	_calm -= delta
	if reaches:
		reaches.collision_layer = 8 if state == State.LOOSE and global_position.y < _heights[1] + 0.6 else 0
	if state == State.LOOSE and _tied.is_finite():
		var off := Vector3(_tied.x - global_position.x, 0.0, _tied.z - global_position.z)
		apply_central_force((off * 2.2 - Vector3(linear_velocity.x, 0.0, linear_velocity.z) * 1.5) * mass)
	if state == State.LOOSE or state == State.TOWED:
		if fragile and _calm <= 0.0 and get_contact_count() > 0:
			var jolt := (linear_velocity - _before).length()
			if jolt > BEARS:
				_calm = 0.25
				knock((jolt - BEARS) * BREAKS)
			elif angular_velocity.length() > 3.0: # rolling about is not good for it either
				_calm = 0.5
				knock(0.03)
		_before = linear_velocity
	elif state == State.HELD and slows != _usual and (not is_instance_valid(helper) or helper.carrying or helper.mode != Player.Mode.WALK or helper.global_position.distance_to(holder.global_position) > REACH):
		_lose_helper()


## The raft has run into something.
func settle_on(ship: Ship) -> void:
	super(ship)
	if fragile and not ship.bumped.is_connected(_on_bumped):
		ship.bumped.connect(_on_bumped)


func _on_bumped(_at: Vector3, speed: float) -> void:
	if state == State.ABOARD and speed > 1.3:
		knock((speed - 1.3) * 0.08)


func _leave_ship() -> void:
	if aboard and aboard.bumped.is_connected(_on_bumped):
		aboard.bumped.disconnect(_on_bumped)
	super()


func pack() -> Dictionary:
	return {"condition": snappedf(condition, 0.001), "wanted_by": wanted_by, "opened": opened, "called": called}


func unpack(d: Dictionary) -> void:
	condition = Saves.number(d, "condition", 1.0, 0.0, 1.0)
	wanted_by = int(Saves.number(d, "wanted_by", 0, 0, 1e9))
	opened = Saves.yes(d, "opened")
	_show_knocks()
	called = Saves.word(d, "called").left(40)
	if called != "":
		title = called
