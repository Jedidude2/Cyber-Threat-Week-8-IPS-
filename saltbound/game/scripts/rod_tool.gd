class_name RodTool
extends HandTool
## A fishing rod. Hold the button to swing it back and let go to cast. Wait until the float is pulled right under and press
## once to strike. Then fight the fish in: hold to wind, let go when it runs, and lean the rod against the way it swims.
##
## Which fish comes is decided in bites.gd and how it fights in fish_fight.gd. The rod bends in the shader (rod_bend.gdshaderinc),
## and bent() below works out the same curve to know where the tip is.

signal bitten(kind: StringName) ## something has the hook in its mouth
signal hooked(kind: StringName, kilos: float) ## and now it can't get rid of it
signal lost(how: StringName) ## early, late, snapped, slipped, reef or thrown
signal landed(kind: StringName, kilos: float)

enum State { IN_HAND, SWINGING, FLYING, WAITING, STRANDED, FIGHTING, BESIDE, LIFTING, BACK }
enum Bite { NONE, TOUCHING, UNDER }

const KEPT_AS := "rod"
const BEND_FROM := -0.45 ## these three are in shaders/rod_bend.gdshaderinc as well
const LONG := 1.65
const MORE := 1.7
const REEL := Vector3(0.0, 0.066, -0.155) ## the middle of the reel, see tools/make_fishing.py
const KNOB := Vector3(0.072, 0.050, 0.0) ## what your left hand turns, measured from there. The whole rod is upside down in your hand, so that is on the left

const SWING_TIME := 1.0 ## seconds until a cast is at its strongest
const SWEET := 0.26 ## let go within this many seconds after that and it goes further still
const SLOWEST := 5.0 ## metres a second
const FASTEST := 18.0
const GRAVITY := 13.0
const STRIKE_WITHIN := 0.9 ## seconds
const WINDS := 3.4 ## metres a second, with nothing on the hook
const FULL := 40.0 ## metres of line on a full reel
const LEAST := 16.0 ## however often it breaks, this much is left
const HANGS := 0.40 ## how far below the tip the float hangs
const WAITS_BESIDE := 8.0 ## seconds a beaten fish lies there before it tries again
const LIFT_TIME := 0.9

var state := State.IN_HAND
var bite := Bite.NONE
var power := 0.0 ## how strong the cast will be. A little over 1 if the moment is right
var sweet := false ## now is the moment
var fight: FishFight = null
var lean := 0.0 ## how well you lean against it, -1 to 1
var bait := &"" ## what is on the hook out there
var wants := &"best" ## the bait you chose, "best" for the best you have, or "none"
var line_left := FULL
var coming := &"" ## the kind that is at the hook

@onready var in_hand: Node3D = $"../Right/RodInHand"
@onready var crank: Node3D = $"../Right/RodInHand/Crank"
@onready var line: FishingLine = $Line
@onready var bob: Node3D = $Float
@onready var rings: Ripples = $Rings
@onready var more_rings: Ripples = $MoreRings
@onready var spot: UseSpot = $Spot ## a beaten fish beside the raft can be lifted by either of you

var _at := Vector3.ZERO # the float, or the mouth of the fish
var _was := Vector3.ZERO # and where it was a step ago
var _tip := Vector3.ZERO
var _speed := Vector3.ZERO
var _aboard: Ship = null # the float lies on it
var _held_for := 0.0
var _since := 0.0 # seconds in this state
var _launched := false
var _winding := false
var _far := 0.0 # metres from the tip to the float, along the water
var _dip := 0.0 # how far the float is above the water it sits in
var _dip_speed := 0.0
var _dip_goal := 0.0
var _water := 5.0 # metres of it under the hook
var _until_look := 0.0
var _until := 10.0 # the next thing the fish does
var _touches: Array[float] = []
var _moving := 0.0 # how fast the hook is dragged along behind the raft
var _kilos := 0.0
var _fish: LiveFish = null
var _deep := 0.3
var _was_in_air := false
var _stuck := false # there is no water to bring it closer through
var _lifter: Player = null
var _from := Vector3.ZERO
var _bend := Vector2.ZERO # which way the tip is pulled, and how far, in the rod's own space
var _bend_speed := Vector2.ZERO
var _turned := 0.0 # the crank
var _crank_speed := 0.0
var _dangle := Vector3.ZERO
var _dangle_speed := Vector3.ZERO
var _struck := 9.0 # seconds since you struck
var _told: Dictionary[StringName, int] = {}
var _parts: Array[GeometryInstance3D] = []
var _reel_sound: AudioStreamPlayer3D
var _run_sound: AudioStreamPlayer3D


func _ready() -> void:
	process_priority = 11 # after the hands have moved
	bob.top_level = true
	spot.top_level = true
	for n: Node3D in [bob, spot]:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_parts.assign(in_hand.find_children("*", "GeometryInstance3D", true, false).filter(func(n: Node) -> bool: return n.get_parent() == in_hand))
	_reel_sound = WorldSounds.loop(&"reel", in_hand, -80.0, 3.0, 25.0)
	_run_sound = WorldSounds.loop(&"line_run", in_hand, -80.0, 4.0, 35.0)
	(player.get_node("Controls") as PlayerInput).interrupted.connect(func() -> void: # opening a list is not a cast
		if state == State.SWINGING:
			put_away())
	(player.get_node("Needs") as Needs).gave_out.connect(put_away)
	player.ready.connect(_show_to_all, CONNECT_ONE_SHOT)
	_open_spot(false)


## The line, the float and the fish are for everyone to see. The rod that others see is in the hand of your body.
func _show_to_all() -> void:
	for n: VisualInstance3D in [line, rings, more_rings] + bob.find_children("*", "VisualInstance3D", true, false):
		n.layers = 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready(): # the menu has opened
		put_away()


# ---------------------------------------------------------------- what the person does

## Called every physics step while this is what you are holding.
func work(delta: float) -> void:
	var c := player.controls
	if player.mode != Player.Mode.WALK:
		return
	_winding = false
	match state:
		State.IN_HAND:
			if player.hands.ready_to_use() and c.take(&"use_tool", 0.2):
				_swing_back()
			elif c.take(&"aim", 0.2):
				_next_bait()
		State.SWINGING:
			_hold_back(delta)
			if c.take(&"aim"):
				_rest()
			elif not c.held(&"use_tool"):
				_cast()
		State.WAITING:
			if c.take(&"use_tool", 0.2):
				_strike()
			elif c.take(&"aim", 0.2):
				_bring_back()
			else:
				_winding = c.held(&"use_tool") and bite == Bite.NONE
		State.STRANDED:
			if c.take(&"use_tool", 0.2) or c.take(&"aim", 0.2):
				_bring_back()
		State.FIGHTING:
			if c.take(&"aim", 0.2): # cut it loose
				_lose(&"cut")
		State.BESIDE:
			if c.take(&"interact", 0.3) and can_lift(player):
				lift(player)
			elif c.take(&"aim", 0.2):
				_lose(&"cut")


## Whatever is going on out there is over, and the line is back on the reel.
func put_away() -> void:
	if state != State.IN_HAND:
		_free_the_fish()
		_rest()


func _swing_back() -> void:
	state = State.SWINGING
	_since = 0.0
	power = 0.0
	sweet = false
	_held_for = 0.0
	_fill_reel()
	_bend_speed.y -= 5.0
	player.sounds.play("throw", -26.0, 0.05, 0.7)


func _hold_back(delta: float) -> void:
	_held_for += delta
	var was_sweet := sweet
	power = minf(_held_for / SWING_TIME, 1.0)
	sweet = _held_for >= SWING_TIME and _held_for <= SWING_TIME + SWEET
	if sweet:
		power = 1.15
		if not was_sweet:
			Feel.play(player, &"latch", 0.45)
	elif _held_for > SWING_TIME:
		power = maxf(1.0 - (_held_for - SWING_TIME - SWEET) * 0.4, 0.85) # your arm gets tired
	Feel.hold(player, &"band", 0.35 * minf(power, 1.0))


func _cast() -> void:
	state = State.FLYING
	_since = 0.0
	_launched = false
	bite = Bite.NONE
	bait = _bait_now()
	if bait != &"":
		player.pockets.pay({bait: 1})
	_bend_speed.y += 15.0
	player.sounds.play("cast", -11.0 + minf(power, 1.0) * 4.0, 0.05, 1.12 - 0.15 * minf(power, 1.0))
	player.controls.rumble(0.35, 0.15, 0.09)
	Feel.stop(player, &"band")


## The best bait you have, or the one you chose.
func _bait_now() -> StringName:
	if wants == &"none":
		return &""
	if wants != &"best" and player.pockets.have(wants) > 0:
		return wants
	for kind in Bites.BITES_AT:
		if kind != &"bait" and player.pockets.have(kind) > 0: # Nan's is too good to waste, so you have to choose it
			return kind
	return &""


func _next_bait() -> void:
	var have: Array[StringName] = Bites.BITES_AT.filter(func(k: StringName) -> bool: return player.pockets.have(k) > 0)
	have.append(&"none")
	var now := _bait_now()
	wants = have[(have.find(now if now != &"" else &"none") + 1) % have.size()]
	player.sounds.play("tick", -24.0)
	if have.size() == 1:
		player.say("No bait. Raw fish or crab draws the bigger ones", 2.5)
	else:
		player.say("Bare hook" if wants == &"none" else "%s on the hook" % Catalogue.GOODS[wants], 1.6)


## Line is lost when it snaps. Twine or rope makes more.
func _fill_reel() -> void:
	for kind: StringName in [&"twine", &"rope"]:
		if line_left < 25.0 and player.pockets.pay({kind: 1}):
			line_left = minf(line_left + 12.0, FULL)
			player.say("%s for new line on the reel" % Catalogue.GOODS[kind], 2.5)


func _strike() -> void:
	match bite:
		Bite.UNDER:
			_hook_it()
		Bite.TOUCHING:
			_struck = 0.0
			player.sounds.play("cant", -22.0)
			player.say("Too soon. It swam off", 2.2)
			rings.start(_at, 1.8, 1.0, 1)
			lost.emit(&"early")
			_next_fish()


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	_since += delta
	_was = _at
	match state:
		State.FLYING: _fly(delta)
		State.WAITING: _wait(delta)
		State.STRANDED: _lie()
		State.FIGHTING: _fight(delta)
		State.BESIDE: _keep_beside(delta)
		State.LIFTING: _lift()
		State.BACK: _come_back()


func _fly(delta: float) -> void:
	if not _launched:
		_at = _dangle
		_was = _at
		if _since < 0.10: # the rod comes over first
			return
		_launched = true
		_at = _tip
		var eyes := player.camera.global_position
		var blocked := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, _tip, 1 | 2))
		if not blocked.is_empty(): # the rod reaches through a wall or the deck, but the float can't
			_at = (blocked.position as Vector3).lerp(eyes, 0.12)
		_was = _at
		var look := -player.camera.global_basis.z
		var up := clampf(asin(clampf(look.y, -1.0, 1.0)) + 0.50, -0.90, 1.10) # look at your feet and that is where it goes
		var flat := Vector3(look.x, 0.0, look.z)
		flat = flat.normalized() if flat.length() > 0.05 else -player.camera.global_basis.y * signf(look.y)
		_speed = (flat * cos(up) + Vector3.UP * sin(up)) * lerpf(SLOWEST, FASTEST, power)
		if player.ship:
			_speed += player.ship.velocity_at(player.global_position)
	Feel.hold(player, &"line_run", 0.35)
	var from := _at
	_speed.y -= GRAVITY * delta
	var to := from + _speed * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 2))
	if not hit.is_empty():
		_at = hit.position + (hit.normal as Vector3) * 0.05
		_aboard = hit.collider as Ship
		state = State.STRANDED
		_since = 0.0
		WorldSounds.play_at(&"knock", _at, -20.0, 1.5)
		_tell(&"land", "The float has to land in the water", 3.0, 99)
		return
	_at = to
	if to.y < Sea.height_at(to.x, to.z):
		_splash_down()
	elif Vector2(to.x - _tip.x, to.z - _tip.z).length() > line_left:
		_speed *= Vector3(0.1, 1.0, 0.1)


func _splash_down() -> void:
	state = State.WAITING
	if bait == &"bait":
		Bites.spice(_at)
	_since = 0.0
	_speed = Vector3.ZERO
	_far = Vector2(_at.x - _tip.x, _at.z - _tip.z).length()
	_dip = 0.0
	_dip_speed = -1.6
	_dip_goal = 0.0
	_moving = 0.0
	_water = water_under(_at)
	_until_look = 0.5
	WorldSounds.play_at(&"plop", _at, -4.0)
	player.sounds.play("plop", -20.0)
	Bits.splash(self, _at, 0.3)
	rings.start(_at, 2.0, 1.0, 3, 1.8)
	Feel.play(player, &"tap", 0.6)
	if _water < Bites.SHALLOW:
		player.say("Too shallow here. Nothing will bite", 3.0)
	else:
		_tell(&"wait", "Now wait. When the float is pulled right under, press [%s]" % player.controls.button_name(&"use_tool"), 5.0, 2)
	_next_fish()


## The fish that was interested has gone. Something else will come.
func _next_fish() -> void:
	bite = Bite.NONE
	coming = &""
	_dip_goal = 0.0
	_until = Bites.wait(bait, _shoal())


func _shoal() -> float:
	var shoals := Shoals.of(self)
	return shoals.near(_at.x, _at.z) if shoals else 0.0


## How much water there is under a spot, in metres.
func water_under(p: Vector3) -> float:
	var top := Sea.height_at(p.x, p.z)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, top + 2.0, p.z), Vector3(p.x, top - 14.0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return 14.0 if hit.is_empty() else top - (hit.position as Vector3).y


func _wait(delta: float) -> void:
	var off := Vector3(_at.x - _tip.x, 0.0, _at.z - _tip.z)
	var far := off.length()
	var way := off / maxf(far, 0.01)
	var drift := Drift.of(self)
	if drift:
		_at += Vector3(drift.flow.x, 0.0, drift.flow.y) * 0.25 * delta
	_crank_speed = 0.0
	var dragged := 0.0
	if _winding:
		_at -= way * WINDS * delta
		dragged = WINDS
		_crank_speed = 15.0
		_far = minf(_far, far)
		if far < 2.1:
			_bring_back()
			return
	elif far > line_left: # all the line is out, so it comes along behind you
		_at -= way * (far - line_left)
		dragged = (far - line_left) / delta
	_far = maxf(_far, minf(far, line_left))
	_moving = lerpf(_moving, dragged, 1.0 - exp(-2.0 * delta))
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.4
		_water = water_under(_at)

	_dip_speed += ((_dip_goal - _dip) * 130.0 - _dip_speed * 11.0) * delta
	_dip += _dip_speed * delta
	_at.y = Sea.height_at(_at.x, _at.z) + _dip + 0.02 + maxf(0.10 - _water, 0.0)
	_nibble(delta)


## Something looks at the hook, touches it a few times, and then takes it.
func _nibble(delta: float) -> void:
	if _winding and bite == Bite.NONE:
		_until = maxf(_until, 2.5)
		return
	_until -= delta
	match bite:
		Bite.NONE:
			if _until <= 0.0 and _water >= Bites.SHALLOW:
				coming = Bites.pick(_at, _water, bait, _shoal(), _moving, _hour())
				_kilos = Bites.weigh(coming, bait, _shoal())
				_touches = Bites.touches(coming)
				bite = Bite.TOUCHING
				_until = 0.0
		Bite.TOUCHING:
			if _until > 0.0:
				pass
			elif _touches.is_empty():
				_take()
			else:
				_until = _touches.pop_front()
				_dip_speed -= randf_range(0.9, 1.4)
				_bend_speed.y -= 1.6
				rings.start(_at, 1.1, 0.9, 1, 1.1)
				player.sounds.play("nibble", -17.0, 0.12)
				Feel.play(player, &"nibble", 0.9)
		Bite.UNDER:
			Feel.hold(player, &"fish_run", 0.55)
			if _until <= 0.0:
				player.say("Too late. It took the bait" if bait != &"" else "Too late. It let go", 2.4)
				bait = &""
				_dip_speed = 2.6
				lost.emit(&"late")
				_next_fish()


## Right under it goes.
func _take() -> void:
	bite = Bite.UNDER
	_until = STRIKE_WITHIN
	_dip_goal = -0.62
	_dip_speed = -3.4
	_bend_speed.y -= 7.0
	rings.start(_at, 2.6, 1.0, 3, 1.6)
	Bits.splash(self, _at, 0.35)
	WorldSounds.play_at(&"plop", _at, -3.0, 0.8)
	player.sounds.play("plop", -13.0, 0.05, 0.75)
	Feel.play(player, &"tail_kick")
	bitten.emit(coming)


func _hour() -> float:
	var weather := get_node_or_null(^"/root/Weather")
	return weather.get(&"hour") if weather else 17.0


# ---------------------------------------------------------------- the fight

func _hook_it() -> void:
	state = State.FIGHTING
	_since = 0.0
	_struck = 0.0
	bite = Bite.NONE
	fight = FishFight.new(coming, _kilos)
	_deep = 0.4
	_stuck = false
	_was_in_air = false
	_fish = LiveFish.make(coming, _kilos)
	_fish.top_level = true
	add_child(_fish)
	_fish.led(_at, 1.0)
	_fish.global_position = _at
	player.sounds.play("strike", -8.0)
	Feel.play(player, &"strike")
	player.shake(0.10 + 0.12 * fight.force)
	_bend_speed.y -= 9.0
	Bits.splash(self, _at, 0.5)
	hooked.emit(coming, _kilos)
	_tell(&"fight", "Hold [%s] to wind in. Let go when it pulls hard" % player.controls.button_name(&"use_tool"), 5.0, 2)


func _fight(delta: float) -> void:
	var beaten := fight.is_done() and not fight.is_small()
	var from := player.global_position if beaten else _tip # a beaten one is brought right to your feet
	var off := Vector3(_at.x - from.x, 0.0, _at.z - from.z)
	var far := off.length()
	var ahead := off / maxf(far, 0.01)
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var look := -player.camera.global_basis.z
	look = Vector3(look.x, 0.0, look.z).normalized()
	lean = clampf(-look.dot(right) * signf(fight.swims) / 0.38, -1.0, 1.0) if look.dot(ahead) > 0.0 else -1.0
	var go := player.velocity + (player.ship.velocity_at(player.global_position) if player.ship else Vector3.ZERO)
	var hold := player.controls.held(&"use_tool") and player.mode == Player.Mode.WALK
	fight.step(delta, hold, lean, line_left - far, -go.dot(ahead))
	if fight.over != &"":
		_lose(fight.over)
		return

	var done := fight.is_done()
	var nearest := (1.5 if beaten else 2.2) if done else (2.6 if fight.is_small() else 4.2) # one with some fight left won't come right up to you
	var step := fight.outward * delta
	if hold and go.dot(ahead) < 0.0: # it comes along as you walk off
		step += go.dot(ahead) * delta
	step = maxf(step, minf(nearest - far, 0.05))
	var to := _at + ahead * step + right * fight.across * delta * (0.35 if done else 1.0)
	_stuck = false
	if not _can_swim(to):
		if _can_swim(_at + ahead * step):
			fight.turn_back()
			to = _at + ahead * step
		else:
			_stuck = step < 0.0
			to = _at if _can_swim(_at) else _at + ahead * 1.5 * delta
	_at = to
	_water = maxf(water_under(_at), 0.2)
	_deep = lerpf(_deep, minf(0.22 + fight.deep * 3.6, _water - 0.15) if not done else 0.12, 1.0 - exp(-2.2 * delta))
	var top := Sea.height_at(_at.x, _at.z)
	_at.y = top - _deep * (1.0 - smoothstep(0.0, 0.25, fight.high)) + fight.high
	_leap(top)
	_fish.led(_at, 0.15 if done else clampf(0.25 + fight.pull * 0.9 + 0.5 * float(fight.in_air), 0.0, 1.0))
	_feel_the_fight(delta, hold)
	_talk_through_it()

	if done and fight.is_small() and (far < 3.4 or (_stuck and far < 8.0)):
		_begin_lift(player)
	elif beaten and (far < 2.2 or _stuck):
		_come_beside()


## Is there water enough for it here, and no raft on top?
func _can_swim(p: Vector3) -> bool:
	if water_under(p) < 0.35:
		return false
	var drift := Drift.of(self)
	return drift == null or not drift.ship.deck.covers(drift.ship.to_local(p), 0.45)


## Out of the water and back in.
func _leap(top: float) -> void:
	if fight.in_air != _was_in_air:
		_was_in_air = fight.in_air
		var size := clampf(_fish.metres * 0.9, 0.3, 1.5)
		var where := Vector3(_at.x, top, _at.z)
		Bits.splash(self, where, size)
		more_rings.start(where, 2.0 + 3.0 * size, 1.0, 3, 2.0)
		WorldSounds.play_at(&"fish_splash", where, -1.0, lerpf(1.25, 0.85, clampf(_kilos / 20.0, 0.0, 1.0)))


func _feel_the_fight(delta: float, hold: bool) -> void:
	var out := maxf(fight.outward, 0.0)
	Feel.hold(player, &"fish_run", clampf(fight.pull * fight.force * 1.05, 0.0, 1.0))
	Feel.hold(player, &"line_run", clampf(out / 5.0, 0.0, 1.0))
	Feel.hold(player, &"strain", smoothstep(0.78, 1.0, fight.tight) * float(hold))
	_crank_speed = 15.0 * clampf(-fight.outward / 2.4, 0.0, 1.0) if hold else 0.0
	if hold and fight.outward > -0.2:
		_crank_speed = 2.0 * absf(sin(_since * 9.0)) # it will hardly turn
	if fight.started and fight.act in [&"run", &"dive", &"dart", &"plod"]:
		_bend_speed += Vector2(0.0, -5.0 * fight.force)
		if not fight.is_small():
			player.shake(0.10 * fight.force)
			rings.start(Vector3(_at.x, 0.0, _at.z), 3.0, 0.9, 2, 1.4)
	if delta > 0.0 and fight.act == &"shake" and randf() < delta * 9.0:
		_bend_speed += Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 0.0)) * fight.force


## A few words, the first times something new happens.
func _talk_through_it() -> void:
	if not fight.started or _since < 1.0:
		return
	var button := player.controls.button_name(&"use_tool")
	match fight.act:
		&"run":
			_tell(&"run", "Let it run. Hold [%s] again when it slows down" % button, 3.0, 2)
		&"dive":
			_tell(&"dive", "It is going for the reef. Hold on and keep winding", 3.0, 3)
		&"jump":
			_tell(&"jump", "Let go of the reel while it is in the air", 3.0, 3)
		&"circle", &"plod":
			_tell(&"lean", "Look the other way to it. That tires it sooner", 4.0, 3)
		&"rush":
			_tell(&"rush", "It is coming at you. Wind in fast", 3.0, 2)


func _lose(how: StringName) -> void:
	match how:
		&"snapped":
			player.sounds.play("line_snap", -5.0)
			Feel.play(player, &"line_snap")
			player.shake(0.25)
			line_left = maxf(line_left - 4.0, LEAST)
			bait = &""
			player.say("The line snapped. Let go when the needle nears the red", 3.5)
		&"reef":
			player.sounds.play("line_snap", -9.0, 0.05, 0.85)
			Feel.play(player, &"tear")
			line_left = maxf(line_left - 2.0, LEAST)
			bait = &""
			player.say("It got into the rocks and cut the line. Hold on when it dives", 3.5)
		&"slipped":
			Feel.play(player, &"tap")
			bait = &""
			player.say("The line went slack and the hook fell out", 3.0)
		&"thrown":
			Feel.play(player, &"tear")
			bait = &""
			player.say("It threw the hook. Let go of the reel when it leaps", 3.5)
		&"cut":
			bait = &""
			player.sounds.play("tick", -20.0)
			player.say("You let it go", 2.0)
	_bend_speed.y += 12.0
	lost.emit(how)
	_free_the_fish()
	_bring_back()


## It swims off, still very much alive.
func _free_the_fish() -> void:
	if _fish:
		var f := _fish
		_fish = null
		BigFish.swim_off(f, player.global_position)
	fight = null
	lean = 0.0
	_open_spot(false)


# ---------------------------------------------------------------- landing it

## It has given up, and lies beside the raft or in the shallows. Somebody has to lift it out.
func _come_beside() -> void:
	state = State.BESIDE
	_since = 0.0
	_open_spot(true)
	_tell(&"lift", "Get hold of it. It won't lie there long", 3.0, 3)


func _keep_beside(delta: float) -> void:
	var off := Vector3(_at.x - player.global_position.x, 0.0, _at.z - player.global_position.z)
	var far := off.length()
	var go := player.ship.velocity_at(player.global_position) if player.ship else Vector3.ZERO
	var to := _at + Vector3(go.x, 0.0, go.z) * delta
	if far > 1.6:
		to -= off / far * minf(1.2, far - 1.6) * delta * 2.0
	if _can_swim(to):
		_at.x = to.x
		_at.z = to.z
	_at.y = Sea.height_at(_at.x, _at.z) - 0.10
	_fish.led(_at, 0.12 + 0.35 * maxf(sin(_since * 2.6), 0.0))
	spot.global_position = _fish.global_position
	Feel.hold(player, &"fish_run", 0.22)
	if _since > WAITS_BESIDE:
		_open_spot(false)
		state = State.FIGHTING
		_since = 5.0
		fight.wake_up(0.28)
		Bits.splash(self, _at, 0.9)
		WorldSounds.play_at(&"fish_splash", _at, -2.0)
		player.say("It has some fight left", 2.0)


func _open_spot(open: bool) -> void:
	spot.process_mode = Node.PROCESS_MODE_INHERIT
	spot.set_deferred(&"monitorable", open)
	(spot.get_child(0) as CollisionShape3D).set_deferred(&"disabled", not open)


func can_lift(who: Player) -> bool:
	return state == State.BESIDE and who.carrying == null and who.mode == Player.Mode.WALK \
		and Vector2(_fish.global_position.x - who.global_position.x, _fish.global_position.z - who.global_position.z).length() < 3.0 + _fish.metres * 0.4


func prompt(who: Player) -> String:
	if state != State.BESIDE:
		return ""
	return "Lift the %s out" % String(Species.ALL[fight.kind].name).to_lower() if can_lift(who) else "Get closer"


func use(who: Player) -> void:
	if can_lift(who):
		lift(who)


## Either of you can do this part.
func lift(who: Player) -> void:
	_begin_lift(who)


func _begin_lift(who: Player) -> void:
	state = State.LIFTING
	_since = 0.0
	_lifter = who
	_from = _at
	_open_spot(false)
	Bits.splash(self, _at, clampf(_fish.metres, 0.3, 1.2))
	rings.start(_at, 2.0 + 2.0 * _fish.metres, 1.0, 2)
	WorldSounds.play_at(&"fish_splash", _at, -5.0, 1.1)
	Feel.play(who, &"thud" if not fight.is_small() else &"flop", 0.8)
	_fish.life = 1.0


func _lift() -> void:
	if not is_instance_valid(_lifter):
		_lifter = player
	var small := fight.is_small()
	var t := clampf(_since / (0.62 if small else LIFT_TIME), 0.0, 1.0)
	var eyes := _lifter.camera.global_transform
	var level := Transform3D(Basis(Vector3.UP, eyes.basis.get_euler().y), eyes.origin)
	var into := level * (BigFish.small_at() if small else BigFish.big_at(_fish.metres)) * Vector3(0.0, 0.0, -_fish.metres * 0.5)
	var k := smoothstep(0.0, 1.0, t)
	_at = _from.lerp(into, k) + Vector3.UP * sin(PI * t) * (0.55 if small else 0.18)
	_fish.led(_at, 0.8)
	if t >= 1.0:
		_land_it()


func _land_it() -> void:
	var one := {"kind": fight.kind, "kilos": fight.kilos, "by": player.number}
	var who := _lifter
	_fish.queue_free()
	_fish = null
	bait = &""
	Crew.of(self).caught(one.kind, one.kilos, player)
	landed.emit(one.kind, one.kilos)
	_rest()
	BigFish.hand_to(who, one)


# ---------------------------------------------------------------- bringing the line in

func _lie() -> void:
	if _aboard:
		_at = _aboard.carry(_at)
	if Vector2(_at.x - _tip.x, _at.z - _tip.z).length() > line_left:
		_bring_back()


func _bring_back() -> void:
	state = State.BACK
	_since = 0.0
	_from = _at
	bite = Bite.NONE
	coming = &""
	Feel.stop(player, &"fish_run")
	player.sounds.play("line_zip" if WorldSounds.versions(&"line_zip") > 0 else "tick", -22.0)


func _come_back() -> void:
	var t := clampf(_since / 0.38, 0.0, 1.0)
	_crank_speed = 18.0
	var end := _tip + Vector3.DOWN * HANGS
	_at = _from.lerp(end, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(PI * t) * 0.5
	if t >= 1.0:
		_rest()


## Everything is back where it was before the cast. Bait that nobody ate goes back in your pocket.
func _rest() -> void:
	if bait != &"":
		player.pockets.add_or_drop({bait: 1}, true)
	bait = &""
	state = State.IN_HAND
	_since = 0.0
	bite = Bite.NONE
	coming = &""
	fight = null
	power = 0.0
	sweet = false
	lean = 0.0
	_crank_speed = 0.0
	_dangle = _tip + Vector3.DOWN * HANGS
	_dangle_speed = Vector3.ZERO
	_at = _dangle
	_was = _at
	_open_spot(false)
	for what: StringName in [&"fish_run", &"line_run", &"strain", &"reel", &"band"]:
		Feel.stop(player, what)


# ---------------------------------------------------------------- how it looks

## Where the tip is in the rod's own space when it is pulled that way, that far. The shader does the same sum.
static func bent(way: Vector2) -> Vector3:
	var most := way.length()
	var to := Vector3(way.x, way.y, 0.0) / most if most > 0.0005 else Vector3.ZERO
	var at := Vector3(0.0, 0.0, BEND_FROM)
	for i in 8:
		var a := most * pow((i + 0.5) / 8.0, MORE)
		at += (to * sin(a) - Vector3(0.0, 0.0, cos(a))) * LONG / 8.0
	return at


func _process(delta: float) -> void:
	_struck += delta
	var out := player.hands.shows(&"rod") and player.hands.visible
	line.visible = out
	bob.visible = out
	if not out:
		_quiet()
		return
	var here := _was.lerp(_at, Engine.get_physics_interpolation_fraction())
	var hangs := state in [State.IN_HAND, State.SWINGING] or (state == State.FLYING and not _launched)
	_bend_it(here if not hangs else _dangle, delta)
	_tip = in_hand.global_transform * (bent(_bend) + Vector3(0.0, 0.011, 0.0)) # the last ring
	if hangs:
		_swing_the_float(delta)
		here = _dangle
	_turned = fposmod(_turned + _crank_speed * delta, TAU)
	crank.rotation.x = _turned
	_bend_theirs(player.get_node_or_null(^"Body/Held/Right/RodInHand"))
	_place_the_float(here, hangs)
	_draw_the_line(here, hangs)
	_make_noise()


## The tip is pulled towards whatever is on the line, the harder the tighter it is, and springs back.
func _bend_it(towards: Vector3, delta: float) -> void:
	var rod := in_hand.global_transform
	var to := (rod.basis.inverse() * (towards - rod * bent(_bend))).normalized()
	var side := Vector2(to.x, to.y)
	var most := acos(clampf(-to.z, -1.0, 1.0)) * 0.90
	var want := side.normalized() * minf(_heavy(), most) if side.length() > 0.001 else Vector2.ZERO
	var left := minf(delta, 0.1)
	while left > 0.0: # a spring worked out in big steps flies apart
		var d := minf(left, 1.0 / 120.0)
		_bend_speed += ((want - _bend) * 260.0 - _bend_speed * 15.0) * d
		_bend += _bend_speed * d
		left -= d
	_bend = _bend.limit_length(1.7)
	for p in _parts:
		p.set_instance_shader_parameter(&"pull", Vector4(_bend.x, _bend.y, 0.0, 0.0))


## The rod that others see bends and turns like yours.
func _bend_theirs(rod: Node) -> void:
	for p: Node3D in rod.get_children() if rod else []:
		if p is GeometryInstance3D:
			(p as GeometryInstance3D).set_instance_shader_parameter(&"pull", Vector4(_bend.x, _bend.y, 0.0, 0.0))
		else:
			p.rotation.x = _turned


## How far the tip would like to turn, in radians.
func _heavy() -> float:
	match state:
		State.SWINGING: return 0.10
		State.FLYING: return 0.05
		State.WAITING:
			if bite == Bite.UNDER:
				return 0.70
			return 0.20 if _winding else 0.07
		State.FIGHTING:
			var small := lerpf(0.42, 1.0, smoothstep(0.50, 0.95, fight.force))
			return lerpf(0.12, 1.50, pow(clampf(fight.tight, 0.0, 1.1), 0.9)) * small
		State.BESIDE: return 0.65
		State.LIFTING: return 0.35 if fight and fight.is_small() else 0.5
	return 0.07


func _swing_the_float(delta: float) -> void:
	if _dangle.distance_squared_to(_tip) > 4.0:
		_dangle = _tip + Vector3.DOWN * HANGS
		_dangle_speed = Vector3.ZERO
	var left := minf(delta, 0.1)
	while left > 0.0:
		var d := minf(left, 1.0 / 120.0)
		_dangle_speed += (Vector3.DOWN * 14.0 - _dangle_speed * 1.6) * d
		var to := _dangle + _dangle_speed * d
		to = _tip + (to - _tip).normalized() * HANGS
		_dangle_speed = (to - _dangle) / d
		_dangle = to
		left -= d


func _place_the_float(here: Vector3, hangs: bool) -> void:
	var up := Vector3.UP
	var at := here
	var size := 1.0
	if hangs:
		up = (_tip - here).normalized()
	elif state == State.FLYING:
		up = (_tip - here).normalized().slerp(Vector3.UP, 0.4)
	elif state == State.WAITING:
		size = 1.0 + 1.5 * smoothstep(6.0, 26.0, here.distance_to(player.camera.global_position)) # or you could not see it out there
		up = (Vector3.UP * 1.2 + Sea.normal_at(here.x, here.z) * 0.6 + (_tip - here).normalized() * (0.9 if bite == Bite.UNDER or _winding else 0.12)).normalized()
	elif state in [State.FIGHTING, State.BESIDE, State.LIFTING]:
		up = (_tip - here).normalized()
		at = here + up * (0.45 if state != State.LIFTING else 0.3)
	elif state == State.STRANDED:
		up = (Vector3.UP * 0.2 + player.camera.global_basis.x).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	bob.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * size), at - up * (0.155 if hangs else 0.0) * size)
	var on := _bait_now() if hangs else bait
	(bob.get_node(^"BaitFish") as Node3D).visible = on == &"raw_fish"
	(bob.get_node(^"BaitCrab") as Node3D).visible = on in [&"crab_meat", &"bait"]
	for part: String in ["Hook", "Snood"]:
		(bob.get_node(NodePath(part)) as Node3D).visible = fight == null


func _draw_the_line(here: Vector3, hangs: bool) -> void:
	var to := bob.global_transform * Vector3(0.0, 0.155, 0.0)
	if fight:
		to = here
	var far := _tip.distance_to(to)
	var sag := 0.0
	var lie := -100.0
	var shiver := 0.0
	match state:
		State.FLYING:
			if _launched: # it runs out in a bow above the float, and then drops
				sag = lerpf(-0.10, 0.05, smoothstep(0.1, 1.4, _since)) * far
		State.WAITING, State.STRANDED:
			var slack := 0.10 * (1.0 - smoothstep(0.0, 0.5, _since) * 0.35)
			if bite == Bite.UNDER or _winding:
				slack = 0.012
			sag = slack * far
			lie = Sea.height_at(here.x, here.z) + 0.03
		State.FIGHTING:
			sag = (1.0 - smoothstep(0.10, 0.45, fight.tight)) * 0.10 * far
			shiver = 0.012 * smoothstep(0.75, 1.0, fight.tight)
			lie = to.y - 0.5
		State.BACK:
			sag = 0.04 * far
	if hangs:
		sag = 0.0
	line.stretch(_tip, to, sag, lie, shiver)


## The reel ticks as you wind, and the line sings higher and higher the tighter it gets.
func _make_noise() -> void:
	var winds := clampf(_crank_speed / 15.0, 0.0, 1.0)
	_set_loop(_reel_sound, -13.0 if winds > 0.05 else -80.0, 0.70 + 0.45 * winds)
	Feel.hold(player, &"reel", 0.30 * winds if winds > 0.4 else 0.0)
	var loud := -80.0
	var pitch := 1.0
	if state == State.FLYING and _launched:
		loud = -22.0
		pitch = 1.25
	elif state == State.FIGHTING:
		var out := clampf(maxf(fight.outward, 0.0) / 5.0, 0.0, 1.0)
		var sings := smoothstep(0.45, 1.0, fight.tight)
		if out > 0.08 or sings > 0.02:
			loud = lerpf(-30.0, -9.0, maxf(pow(out, 0.6), sings * 0.7))
			pitch = 0.72 + 0.30 * out + 0.75 * sings
	_set_loop(_run_sound, loud, pitch)


func _set_loop(v: AudioStreamPlayer3D, loud: float, pitch: float) -> void:
	v.volume_db = move_toward(v.volume_db, loud, 6.0) if loud > -79.0 and v.volume_db > -60.0 else loud
	v.pitch_scale = lerpf(v.pitch_scale, pitch, 0.2)
	v.stream_paused = v.volume_db < -70.0


func _quiet() -> void:
	for v: AudioStreamPlayer3D in [_reel_sound, _run_sound]:
		v.volume_db = -80.0
		v.stream_paused = true


# ---------------------------------------------------------------- your hands

func pose() -> Array[Transform3D]:
	var r := _right()
	var both := state == State.SWINGING or (state == State.FLYING and _since < 0.45)
	if both: # one hand on the grip and one at the end
		return [r, r * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.22))]
	var a := _turned + _crank_speed * 0.05 # the hand follows a moment behind, so aim ahead
	var knob := REEL + Basis(Vector3.RIGHT, a) * KNOB
	return [r, r * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-knob.x, -knob.y, knob.z))]


func _right() -> Transform3D:
	var t := _since
	match state:
		State.SWINGING:
			var k := smoothstep(0.0, 1.0, minf(power, 1.0))
			var shiver := sin(t * 42.0) * 0.0022 * float(_held_for > SWING_TIME * 0.9)
			return Hands.at(Vector3(0.21 + 0.03 * k + shiver, -0.25 + 0.11 * k, -0.42 + 0.06 * k), Vector3(30 + 82 * k, 4 - 6 * k, 0))
		State.FLYING:
			var k := smoothstep(0.35, 0.9, t)
			return Hands.at(Vector3(0.15, -0.21, -0.58).lerp(Vector3(0.18, -0.26, -0.44), k), Vector3(lerpf(4.0, 20.0, k), 2, 0))
		State.WAITING, State.STRANDED:
			var bump := sin(_turned) * 0.004 * float(_winding)
			var tilt := 24.0 + sin(t * 0.9) * 0.5
			if bite == Bite.UNDER:
				tilt = 10.0
			elif _struck < 0.4: # struck too soon
				tilt = 24.0 + 42.0 * (1.0 - _struck / 0.4)
			return Hands.at(Vector3(0.18, -0.26 + bump, -0.43), Vector3(tilt, 2, 0))
		State.FIGHTING:
			var hit := maxf(1.0 - _struck / 0.4, 0.0)
			var give := clampf(fight.tight, 0.0, 1.1)
			var shake := sin(t * 27.0) * 0.004 * smoothstep(0.6, 1.0, give)
			var to_side := signf(fight.swims) * maxf(lean, 0.0)
			return Hands.at(Vector3(0.10 - to_side * 0.05 + shake, -0.235 - 0.03 * give + sin(_turned) * 0.004, -0.42 - 0.05 * give + 0.08 * hit),
				Vector3(56 - 20 * give + 26 * hit, 2 + to_side * 16, to_side * 8))
		State.BESIDE:
			return Hands.at(Vector3(0.17, -0.22, -0.40), Vector3(38 + 4 * sin(t * 2.6), 4, 0))
		State.LIFTING:
			var k := smoothstep(0.0, 0.5, t)
			return Hands.at(Vector3(0.20, -0.24, -0.40), Vector3(lerpf(38, 74, k), 0, 0))
	return Hands.at(Vector3(0.21, -0.25, -0.42), Vector3(30 + sin(t * 0.8) * 0.6, 4, 0))


func grips() -> Array[StringName]:
	return [&"hold", &"hold" if state in [State.SWINGING, State.FLYING] else &"fist"] # a fist turns round the knob by itself


# ---------------------------------------------------------------- small things

## Says something only the first few times.
func _tell(what: StringName, words: String, seconds: float, times := 1) -> void:
	if _told.get(what, 0) < times:
		_told[what] = _told.get(what, 0) + 1
		player.say(words, seconds)


func pack() -> Dictionary:
	return {"line": snappedf(line_left, 0.1), "bait": String(wants), "told": _told.duplicate()}


func unpack(d: Dictionary) -> void:
	line_left = Saves.number(d, "line", FULL, LEAST, FULL)
	var chosen := StringName(Saves.word(d, "bait"))
	wants = chosen if chosen in Bites.BITES_AT or chosen == &"none" else &"best"
	_told.clear()
	var told := Saves.part(d, "told")
	for what: Variant in told.keys().slice(0, 20):
		_told[StringName(str(what))] = int(Saves.number(told, str(what), 0, 0, 99))
