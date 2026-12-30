class_name StormDeck
extends Node3D
## What a rough sea does to a raft. Loose things slide about with the roll, bump into each other and go over the side unless they are
## tied down. People stagger when a wave hits, and whoever holds on to something doesn't. Nothing that is built ever moves.
##
## Tying down: a press on something big picks it up, as always, and holding the same button down puts one rope over it.
## Player asks this about every press. Get it from anywhere with  StormDeck.of(node)

signal tied(thing: Carried, who: Player)
signal overboard(thing: Carried)
signal hit(ship: Ship, way: Vector3, hard: float) ## a wave has given it a shove. "way" is level and points where everything leans

const TIES_IN := 0.8 ## seconds
const TAP := 0.3 ## a press shorter than this was not meant to tie anything
const STICKS := 0.14 ## the slope at which a thing starts to slide on wet boards. 0.14 is eight degrees
const SLIPS := 0.07 ## and how much the boards hold it back once it does
const FASTEST := 2.4 ## metres a second
const ROUGH_FROM := 0.22 ## Sea.swell. Below this everything lies where it was put
const TILTS := 0.24 ## radians a second. When the deck tips faster than this a wave has hit it
const LURCH := 0.42 ## seconds that a stagger takes
const CLEAR := 0.75 ## nobody is ever pushed closer to the edge than this

var _sliding: Dictionary[Carried, Vector2] = {} # metres a second, on the ship it lies on
var _slid: Dictionary[Carried, float] = {} # metres since the last scrape was heard
var _asking: Array[Dictionary] = [] # {"who", "thing", "for", "lash"}
# These have ships and people in them that may be gone the next moment, so nothing says of what kind the keys are.
var _ups := {}
var _tips := {} # how the deck tips just now, smoothed
var _until_hit := {}
var _lurches := {} # {"way", "left", "hard"}
var _shape := BoxShape3D.new()
var _ask := PhysicsShapeQueryParameters3D.new()
var _said := 0
var _since := 0.0 # seconds since the first warning

@onready var world: World = get_parent()


static func of(node: Node) -> StormDeck:
	return node.get_tree().get_first_node_in_group(&"storm_deck") as StormDeck


func _enter_tree() -> void:
	add_to_group(&"storm_deck")


func _ready() -> void:
	process_physics_priority = -50 # after the ships, before the people
	_ask.shape = _shape
	_ask.collision_mask = 1 | 2 | 4 | 32
	Weather.storm_coming.connect(_on_coming)
	Weather.storm_here.connect(func() -> void: _said = maxi(_said, 2))
	Weather.storm_over.connect(func() -> void: _said = 0)


func _physics_process(delta: float) -> void:
	_answer(delta)
	_warn(delta)
	if Sea.swell < ROUGH_FROM and Weather.storm <= 0.0:
		_sliding.clear()
		_lurches.clear()
		return
	for who in world.players:
		if who.ship and not who.ship is Plot and not _ups.has(who.ship):
			_ups[who.ship] = who.ship.global_basis.y
			_tips[who.ship] = Vector3.ZERO
	for ship: Variant in _ups.keys(): # one of them may have gone down in the meantime
		if is_instance_valid(ship):
			_feel_the_deck(ship, delta)
		else:
			_ups.erase(ship)
	for thing in Loose.of(self).all():
		if thing.state == Carried.State.ABOARD and not thing.lashed and thing.aboard and not thing.aboard is Plot:
			_slide(thing, delta)
		else:
			_sliding.erase(thing)
	for who: Variant in _lurches.keys():
		if is_instance_valid(who):
			_lurch(who, delta)
		else:
			_lurches.erase(who)


# ---------------------------------------------------------------- telling people

func _on_coming() -> void:
	_said = 0
	_since = 0.0
	var from := -Weather.storm_way()
	var side := wrapi(roundi(rad_to_deg(atan2(from.x, -from.y)) / 45.0), 0, 8)
	var called: String = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][side]
	for who in world.players:
		who.say("Black cloud to the %s. A storm is coming" % called, 6.0)


## What to do about it, once, while there is still time.
func _warn(delta: float) -> void:
	_since += delta
	if _said > 0 or Weather.storm_in > 75.0 or _since < 7.0:
		return
	_said = 1
	for who in world.players:
		if who.ship == null or who.ship is Plot:
			continue
		var words := ""
		for t in who.ship.deck.things():
			if t is Sail and (t as Sail).up > 0.1:
				words = "Get the sail down before it breaks"
		if words == "" and Loose.of(self).all().any(func(c: Carried) -> bool: return c.aboard == who.ship and not c.lashed):
			words = "Tie down what you want to keep. Hold [%s] on it, one rope each" % who.controls.button_name(&"interact")
		if words == "" and not who.ship.anchored:
			words = "It will be here in a minute. The anchor will hold you"
		if words != "":
			who.say(words, 6.0)


## One line for somebody in the middle of it, for whatever tells people what to do now. "line" is what that would say otherwise.
static func advice(who: Player, line := "") -> String:
	var ship := who.ship if who.ship and not who.ship is Plot else null
	if ship and Loose.of(who).all().any(func(c: Carried) -> bool: return c.aboard == ship and not c.lashed and c.state == Carried.State.ABOARD):
		return "Something lies loose on deck. Hold [%s] on it to tie it down" % who.controls.button_name(&"interact")
	var own := line.get_slice("\n", 1) if line.contains("\n") else ""
	if own != "":
		return own
	var town := Places.ALL[&"town"].at as Vector2
	if Vector2(who.global_position.x, who.global_position.z).distance_to(town) < 330.0:
		return "Listen for the bells. They lead to the town"
	return "Hold on to the mast when a big one comes"


# ---------------------------------------------------------------- tying things down

## Somebody presses the button on something. True if this deals with it, and false if it is to be used in the ordinary way.
static func press(who: Player, on: Node) -> bool:
	var one := of(who)
	if one == null or not on is Carried:
		return false
	var thing := on as Carried
	if thing is WaterFilter and (thing as WaterFilter).is_strapped(): # those are not our ropes
		return false
	if thing.lashed:
		one.untie(thing, who)
		return true
	if not can_tie(thing, who):
		return false
	one._asking.append({"who": who, "thing": thing, "for": 0.0, "lash": null})
	return true


static func can_tie(thing: Carried, who: Player) -> bool:
	return thing.state == Carried.State.ABOARD and thing.aboard and not thing.aboard is Plot and who.ship == thing.aboard and who.carrying == null \
		and not thing is Handful and not thing is LongSaw and who.pockets.have(&"rope") > 0


## What the button does, for the bottom of the screen. "words" is what the thing itself says.
static func words_for(on: Node, who: Player, words: String) -> String:
	if not on is Carried:
		return words
	var thing := on as Carried
	if thing is WaterFilter and (thing as WaterFilter).is_strapped():
		return words
	if thing.lashed:
		return "Untie the " + thing.title
	if words == "" or not (Weather.storm_in < INF or Weather.storm > 0.0 or Sea.swell > 0.1 or thing is Cargo):
		return words
	if can_tie(thing, who):
		return words + "      hold  tie it down"
	if thing.state == Carried.State.ABOARD and who.ship == thing.aboard and who.pockets.have(&"rope") == 0 and Weather.storm_in < INF:
		return words + ". It takes a rope to tie it down"
	return words


func _answer(delta: float) -> void:
	for ask: Dictionary in _asking.duplicate():
		var who: Player = ask.who if is_instance_valid(ask.who) else null
		var thing: Carried = ask.thing if is_instance_valid(ask.thing) else null
		var lash: Lash = ask.lash if is_instance_valid(ask.lash) else null
		var gone := who == null or thing == null or thing.is_queued_for_deletion() or thing.lashed or who.mode != Player.Mode.WALK
		if gone or not who.controls.held(&"interact") or (ask.for > TAP and who.global_position.distance_to(thing.global_position) > 3.2):
			_asking.erase(ask)
			if lash:
				lash.queue_free()
			if not gone and ask.for < TAP and (not thing.has_method(&"usable") or thing.usable(who)):
				thing.use(who)
			continue
		if not can_tie(thing, who):
			_asking.erase(ask)
			if lash:
				lash.queue_free()
			continue
		ask.for += delta
		if ask.for >= TAP and lash == null:
			lash = _rope_over(thing)
			ask.lash = lash
			WorldSounds.play_at(&"rope_tie" if WorldSounds.versions(&"rope_tie") > 0 else &"tug", thing.global_position, -11.0)
			var bow := Flinch.of(who)
			if bow:
				bow.bend(thing.global_position, TIES_IN)
		if lash:
			_sliding.erase(thing) # you have your weight on it
			lash.show_part((ask.for - TAP) / (TIES_IN - TAP))
			Feel.hold(who, &"strain", 0.25)
		if ask.for >= TIES_IN:
			_asking.erase(ask)
			who.pockets.pay({&"rope": 1})
			thing.lashed = true
			thing.lash = lash
			Feel.play(who, &"latch", 0.7)
			tied.emit(thing, who)
			world.saves.soon()


func _rope_over(thing: Carried) -> Lash:
	var lash: Lash = (load("res://scenes/jobs/lashing.tscn") as PackedScene).instantiate()
	thing.add_child(lash)
	lash.fit(thing)
	return lash


## Puts the rope back over something that was tied down when the game was saved.
func tie_again(thing: Carried) -> void:
	if thing.aboard and not thing.lashed:
		thing.lashed = true
		thing.lash = _rope_over(thing)
		thing.lash.show_part(1.0)


## Takes the rope off again. It is still good.
func untie(thing: Carried, who: Player = null) -> void:
	if not thing.lashed:
		return
	thing.lashed = false
	if is_instance_valid(thing.lash):
		thing.lash.queue_free()
	thing.lash = null
	WorldSounds.play_at(&"rope_slip" if WorldSounds.versions(&"rope_slip") > 0 else &"tug", thing.global_position, -13.0)
	if who:
		who.pockets.add_or_drop({&"rope": 1})
	world.saves.soon()


# ---------------------------------------------------------------- sliding

static func _half_height(thing: Carried) -> float:
	var b := thing.transform.basis
	return (absf(b.x.y) * thing.size.x + absf(b.y.y) * thing.size.y + absf(b.z.y) * thing.size.z) * 0.5


func _slide(thing: Carried, delta: float) -> void:
	var ship := thing.aboard
	var v: Vector2 = _sliding.get(thing, Vector2.ZERO)
	var down := ship.global_basis.inverse() * Vector3.DOWN
	var pull := Vector2(down.x, down.z)
	var sticks := STICKS
	var slips := SLIPS
	var rolls := thing.size.z > thing.size.x * 2.2 and absf(thing.size.x - thing.size.y) < thing.size.x * 0.12
	var axis := Vector2(thing.basis.z.x, thing.basis.z.z).normalized()
	if thing is Cargo and (thing as Cargo).heavy: # it stands fast until the deck is really steep, and then it goes slowly
		sticks = 0.27
		slips = 0.18
	if rolls: # a log goes far easier sideways than along
		var sideways := absf(axis.orthogonal().dot(v.normalized() if v != Vector2.ZERO else pull.normalized()))
		sticks *= lerpf(1.0, 0.35, sideways)
		slips *= lerpf(1.0, 0.4, sideways)
	if v == Vector2.ZERO and pull.length() < sticks:
		return
	v = (v + pull * 9.8 * delta).move_toward(Vector2.ZERO, slips * 9.8 * delta).limit_length(FASTEST)
	if v.length() < 0.01 and pull.length() < sticks:
		_sliding.erase(thing)
		return
	var storey := Deck.storey_at(thing.position.y)
	if thing.position.y - _half_height(thing) - storey * Deck.STOREY > 0.16: # it stood on top of something, so it falls off
		_send_off(thing, v)
		return
	# Feel ahead with a box that is a little smaller, held just off the boards.
	_shape.size = thing.size * 0.86
	_ask.transform = thing.global_transform.translated(ship.global_basis.y * (thing.size[thing.size.min_axis_index()] * 0.07 + 0.03))
	_ask.motion = ship.global_basis * Vector3(v.x, 0.0, v.y) * delta
	_ask.exclude = [thing.get_rid()]
	var space := get_world_3d().direct_space_state
	var free := space.cast_motion(_ask)
	var share := 1.0
	if free.size() == 2 and free[1] < 1.0:
		share = free[0]
		v = _bump(thing, ship, v, free[1], space)
	thing.position += Vector3(v.x, 0.0, v.y) * delta * share
	if rolls:
		var across := axis.orthogonal()
		var turn := v.dot(across) * delta * share / (thing.size.x * 0.5)
		thing.basis = (Basis(Vector3(axis.x, 0.0, axis.y), -turn) * thing.basis).orthonormalized()
	_sliding[thing] = v
	_slid[thing] = _slid.get(thing, 0.4) + v.length() * delta
	if _slid[thing] > 0.55:
		_slid[thing] = 0.0
		if rolls:
			WorldSounds.play_at(&"log_roll", thing.global_position, -15.0)
		else:
			WorldSounds.play_at(&"crate_slide" if WorldSounds.versions(&"crate_slide") > 0 else &"item_move", thing.global_position, -14.0, randf_range(0.7, 0.9))
	var there := ship.deck.covers(thing.position) if storey == 0 else ship.deck.piece_at(Deck.cell_at(thing.position), storey) != null
	if not there:
		_send_off(thing, v)


## It runs into something: a wall, a bench, somebody's legs or another thing, which gets a push.
func _bump(thing: Carried, ship: Ship, v: Vector2, at: float, space: PhysicsDirectSpaceState3D) -> Vector2:
	_ask.transform.origin += _ask.motion * minf(at + 0.02, 1.0)
	var rest := space.get_rest_info(_ask)
	if rest.is_empty():
		return v * -0.2
	var normal := ship.global_basis.inverse() * (rest.normal as Vector3)
	var n := Vector2(normal.x, normal.z)
	if n.length() < 0.2:
		return v * 0.5
	n = n.normalized()
	var into := -v.dot(n)
	if into <= 0.0:
		return v
	var other := instance_from_id(rest.collider_id) as Node
	if into > 0.35:
		WorldSounds.play_at(&"knock", thing.global_position, lerpf(-20.0, -9.0, clampf(into / FASTEST, 0.0, 1.0)), 0.75)
	if into > 0.9 and thing is Cargo:
		(thing as Cargo).knock((into - 0.9) * 0.05)
	if other is Carried and (other as Carried).state == Carried.State.ABOARD and not (other as Carried).lashed:
		_sliding[other as Carried] = _sliding.get(other, Vector2.ZERO) - n * into * 0.6
	elif other is Player and into > 0.6:
		_stagger(other as Player, ship.global_basis * Vector3(-n.x, 0.0, -n.y), 0.5)
		return v - n * v.dot(n) * 1.1
	return v - n * v.dot(n) * 1.35


## Over the side, or off whatever it stood on. From here on it falls and floats like anything else.
func _send_off(thing: Carried, v: Vector2) -> void:
	var ship := thing.aboard
	var over := not ship.deck.covers(thing.position)
	var way := ship.global_basis * Vector3(v.x, 0.0, v.y)
	var at := thing.global_transform
	var speed := ship.velocity_at(at.origin) + way * (1.0 if not over else 1.3)
	_sliding.erase(thing)
	_slid.erase(thing)
	thing.leave_ship()
	thing.let_go(at, speed)
	if not over:
		return
	thing.hookable = true
	overboard.emit(thing)
	for who in world.players:
		if who.ship == ship or who.global_position.distance_to(at.origin) < 25.0:
			who.say("The %s has gone over the side" % thing.title, 4.0)


# ---------------------------------------------------------------- people

## Finds out when a wave tips the deck, and passes the shove on to whoever and whatever is on it.
func _feel_the_deck(ship: Ship, delta: float) -> void:
	var up := ship.global_basis.y
	var tips: Vector3 = (up - _ups[ship]) / delta
	_ups[ship] = up
	_tips[ship] = _tips[ship].lerp(tips, 1.0 - exp(-9.0 * delta))
	_until_hit[ship] = _until_hit.get(ship, 1.0) - delta
	var fast: float = _tips[ship].length()
	if fast < TILTS or _until_hit[ship] > 0.0:
		return
	_until_hit[ship] = randf_range(1.9, 4.2)
	var way := Vector3(_tips[ship].x, 0.0, _tips[ship].z).normalized()
	var hard := clampf((fast - TILTS) / 0.30, 0.25, 1.0)
	hit.emit(ship, way, hard)
	for who in world.players:
		if who.ship == ship and who.mode == Player.Mode.WALK:
			_stagger(who, way, hard)
	_spray(ship, way, hard)


## Water comes up over the side that was hit, which is the one that went up.
func _spray(ship: Ship, way: Vector3, hard: float) -> void:
	var local := ship.global_basis.inverse() * -way
	var out := Vector2(local.x, local.z).normalized()
	var reach := ship.deck.half
	var far := minf(reach.x / maxf(absf(out.x), 0.01), reach.y / maxf(absf(out.y), 0.01))
	var at := ship.deck.middle + out * far
	var side := out.orthogonal()
	for k: float in ([-0.7, 0.0, 0.7] if hard > 0.5 else [0.0]):
		var p := at + side * k * minf(reach.x, reach.y)
		Bits.splash(self, ship.to_global(Vector3(p.x, 0.15, p.y)), 0.7 + 1.3 * hard)
	WorldSounds.play_at(&"splash_big" if hard > 0.45 else &"splash_small", ship.to_global(Vector3(at.x, 0.2, at.y)), lerpf(-16.0, -7.0, hard), randf_range(0.7, 0.9))
	if hard > 0.6:
		WorldSounds.play_at(&"creak", ship.global_position, -12.0, 0.8)


## Somebody loses their footing for a moment, unless they hold on to something.
func _stagger(who: Player, way: Vector3, hard: float) -> void:
	var steady := who.holding_on != null
	var turned := who.camera.global_basis.inverse() * way
	var view := Flinch.of(who)
	if view:
		view.kick(Vector3(-turned.z * -1.5, 0.0, -turned.x * 2.6) * hard * (0.35 if steady else 1.0))
	Feel.play(who, &"wave", hard * (0.5 if steady else 1.0))
	if not steady and not _lurches.has(who):
		_lurches[who] = {"way": way, "left": LURCH, "hard": hard}


func _lurch(who: Player, delta: float) -> void:
	var one: Dictionary = _lurches[who]
	one.left -= delta
	if not is_instance_valid(who) or one.left <= 0.0 or who.mode != Player.Mode.WALK or who.ship == null or who.ship is Plot or who.holding_on or not who.is_on_floor():
		_lurches.erase(who)
		return
	var ship := who.ship
	var here := ship.to_local(who.global_position)
	var way := ship.global_basis.inverse() * (one.way as Vector3)
	if not ship.deck.covers(here + way * CLEAR) or not ship.deck.covers(here + way * CLEAR * 0.5): # never over the edge
		_lurches.erase(who)
		return
	var pace := 1.35 * float(one.hard) * sin(PI * clampf(one.left / LURCH, 0.0, 1.0))
	who.velocity += (one.way as Vector3) * pace * who.grip * delta
