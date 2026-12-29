class_name Lift
extends Node3D
## Goes under anything too heavy to swim up with, and gets it to the surface. It lies on the bottom until somebody ties a lift
## bag to it and fills that with their own breath.
##
## With hardly any air in the bag it stays where it is. With some it comes up part of the way and hangs there. With enough it
## goes all the way, faster and faster as the air swells, and floats until it is towed to a raft and heaved aboard. Whoever
## does that gets the bags back. The thing itself is a Find: see heavy.gd and ship_bell.gd.

const BAG := &"lift_bag"
const BREATH := 20.0 ## seconds of your own air in one bagful
const BLOWS := 4.6 ## seconds of air you lose each second while you fill one
const STIRS := 0.5 ## with this part of the air it needs it comes off the bottom
const HEAVE := 2.0 ## seconds one person takes to heave it aboard. Two are twice as fast
const BESIDE := 2.4 ## metres from the deck that it can be heaved aboard from
const TOO_FAR := 3.8 ## metres from your eyes, for anything that takes a while
const PULLS := 3.4 ## metres a second at most behind a swimmer

@export var bagfuls := 0.6 ## how much air it takes
@export var room := 1 ## how many bags can be tied on
@export var tie := Vector3(0, 0.3, 0) ## where

var bags: Array[LiftBag] = []
var towed_by: Player = null
var bottom := -11.0 ## how low it lay last
var how_far := 0.0 ## through heaving it aboard

var _busy: Array[Player] = [] # whoever holds the button on it
var _until_puff := 0.0
var _was_up := false
var _from := 11.0 # how deep the air went in

@onready var thing: Find = get_parent()
@onready var rope: RopeLine = $Rope


func _ready() -> void:
	thing.add_to_group(&"heavy")
	thing.hookable = true
	rope.top_level = true
	rope.hide()


# ---------------------------------------------------------------- how much air there is in it

## The air in all its bags, in bagfuls.
func air() -> float:
	return bags.reduce(func(sum: float, b: LiftBag) -> float: return sum + b.air, 0.0)


## The same as a part of what it takes. 1 lifts it.
func share() -> float:
	return air() / maxf(bagfuls, 0.01)


func afloat() -> bool:
	return thing.state != Carried.State.ABOARD and thing.state != Carried.State.HELD and share() >= 1.0 and top().y > Sea.height_at(thing.global_position.x, thing.global_position.z) - 1.0


## The middle of its bags, in the world.
func top() -> Vector3:
	return thing.to_global(tie) + Vector3.UP * 0.85


## The first bag that isn't full, or null.
func _slack() -> LiftBag:
	for b in bags:
		if b.air < 1.0:
			return b
	return null


# ---------------------------------------------------------------- what people see and do

## Is this the time for bags of air, or can they simply take hold of it?
func wants(who: Player) -> bool:
	return thing.state != Carried.State.ABOARD and thing.state != Carried.State.HELD and (who.mode == Player.Mode.SWIM or not bags.is_empty())


func prompt(who: Player) -> String:
	if afloat():
		if ship_beside(who):
			return "Hold to heave it aboard"
		return ("Let go of the rope" if towed_by == who else "Tow it") if who.mode == Player.Mode.SWIM else ""
	if not who.eyes_under:
		return ""
	if _slack():
		return "Hold to breathe into the bag     %d%%" % floori(minf(share(), 9.99) * 100.0)
	if share() < 1.0 and bags.size() < room:
		if who.pockets.have(BAG) > 0:
			return "Tie a lift bag to it" if bags.is_empty() else "Tie on another lift bag"
		return "Too heavy to swim up with. It takes a lift bag" if bags.is_empty() else "Too heavy for one. It takes another lift bag"
	return ""


func use(who: Player) -> void:
	if afloat():
		if ship_beside(who):
			_join_in(who)
		elif who.mode == Player.Mode.SWIM:
			_take_the_rope(who)
	elif who.eyes_under:
		if _slack():
			_join_in(who)
		elif share() < 1.0 and bags.size() < room:
			if who.pockets.use_up(BAG):
				tie_on()
				who.sounds.play("stow", -12.0)
				Feel.play(who, &"latch", 0.7)
			else:
				who.sounds.play("cant", -16.0)


func _join_in(who: Player) -> void:
	if not _busy.has(who):
		_busy.append(who)
		_until_puff = 0.0


func tie_on(full := 0.0) -> void:
	var b := (load("res://scenes/bits/lift_bag.tscn") as PackedScene).instantiate() as LiftBag
	b.lift = self
	b.which = bags.size()
	b.air = full
	bags.append(b)
	add_child(b)


## Takes the bags off again and gives them to somebody.
func untie(who: Player) -> void:
	_drop_the_rope()
	who.pockets.add_or_drop({BAG: bags.size()})
	for b in bags:
		b.queue_free()
	bags.clear()


## The raft this person stands on, if it is close enough to heave this up onto it.
func ship_beside(who: Player) -> Ship:
	var ship := who.ship
	if ship == null or ship is Plot or who.mode != Player.Mode.WALK:
		return null
	var at := ship.to_local(thing.global_position)
	return ship if ship.deck.covers(at, BESIDE * 0.5) or ship.deck.covers(at, BESIDE) else null


# ---------------------------------------------------------------- filling it, and heaving it aboard

func _physics_process(delta: float) -> void:
	_work(delta)
	if thing.state == Carried.State.ABOARD or thing.state == Carried.State.HELD:
		return
	if share() < STIRS:
		if thing.resting:
			bottom = thing.global_position.y
		return
	if thing.resting:
		_come_loose()
	if towed_by:
		_follow_swimmer(delta)
	_rise()


func _work(delta: float) -> void:
	for i in range(_busy.size() - 1, -1, -1):
		var who := _busy[i]
		if not is_instance_valid(who) or not who.controls.held(&"interact") or who.carrying or minf(who.head.global_position.distance_to(thing.global_position), who.head.global_position.distance_to(top())) > TOO_FAR:
			_busy.remove_at(i)
	if _busy.is_empty():
		how_far = 0.0
	elif not afloat():
		_breathe_into(delta)
	elif ship_beside(_busy[0]):
		_heave(delta)
	else:
		_busy.clear()


func _breathe_into(delta: float) -> void:
	_until_puff -= delta
	var puff := _until_puff <= 0.0
	if puff:
		_until_puff = 0.85
	for who: Player in _busy.duplicate():
		var b := _slack()
		if b == null or not who.eyes_under or who.needs.air < 1.5:
			_busy.erase(who)
			if b and who.eyes_under:
				who.say("You have no breath left to give", 2.5)
			continue
		var before := share()
		who.needs.give_air(-BLOWS * delta)
		b.air = minf(b.air + BLOWS / BREATH * delta, 1.0)
		_from = clampf(-thing.global_position.y, 0.5, 40.0)
		Feel.hold(who, &"wind", 0.6)
		if puff:
			WorldSounds.play_at(&"bag_fill", b.global_position, -7.0, 0.92 + 0.25 * b.air)
			Bubbles.let_out(self, who.head.global_transform * Vector3(0.0, -0.10, -0.25), 0.25)
		if before < 1.0 and share() >= 1.0:
			WorldSounds.play_at(&"creak", thing.global_position, -12.0, 0.8)
			Feel.play(who, &"thud", 0.8)


## It comes off the bottom in a cloud of sand.
func _come_loose() -> void:
	thing.let_go_from_rest()
	thing.sleeping = false
	Bits.dust(self, thing.global_position + Vector3.DOWN * thing.size.y * 0.4, 1.6)
	WorldSounds.play_at(&"dig", thing.global_position, -14.0, 0.7)


func _heave(delta: float) -> void:
	var was := how_far
	how_far += delta / HEAVE * _busy.size()
	if was == 0.0 or int(was * 3.0) != int(how_far * 3.0):
		WorldSounds.play_at(&"tug", top(), -8.0, 0.8 + 0.1 * how_far)
		for who in _busy:
			Feel.play(who, &"thud", 0.5)
	if how_far < 1.0:
		return
	var who := _busy[0]
	var ship := ship_beside(who)
	var cell: Variant = _room_on(ship)
	_busy.clear()
	how_far = 0.0
	if cell == null:
		who.say("There is no room on deck for it", 3.0)
		who.sounds.play("cant", -14.0)
		return
	_come_aboard(ship, cell, who)


## The bare floor piece nearest to it.
func _room_on(ship: Ship) -> Variant:
	var here := ship.to_local(thing.global_position)
	var best: Variant = null
	var least := INF
	for at: Vector2i in ship.deck.floors:
		var p: FloorPiece = ship.deck.floors[at]
		var middle := Deck.centre_of(at)
		if p.kind != &"floor" or p.thing != null or middle.distance_to(here) > least:
			continue
		if Loose.of(self).all().any(func(c: Carried) -> bool: return c != thing and c.aboard == ship and Vector2(c.position.x - middle.x, c.position.z - middle.z).length() < 0.8):
			continue
		least = middle.distance_to(here)
		best = at
	return best


func _come_aboard(ship: Ship, cell: Vector2i, who: Player) -> void:
	var to := Transform3D(Basis(Vector3.UP, 0.12), Deck.centre_of(cell) + Vector3.UP * (thing.size.y * 0.5 + 0.01))
	untie(who)
	var sea := thing.global_position + Vector3.UP * 0.8
	Bits.splash(self, sea, 1.0)
	WorldSounds.play_at(&"splash_big", sea, -8.0)
	thing.resting = false
	thing.settle_on(ship)
	thing.collision_mask = 0
	var from := thing.transform
	var up := thing.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) # or the physics would put it back
	up.tween_method(func(t: float) -> void:
		var at := from.interpolate_with(to, smoothstep(0.0, 1.0, t))
		at.origin.y += sin(t * PI) * 0.7
		thing.transform = at, 0.0, 1.0, 0.7)
	up.tween_callback(func() -> void:
		thing.collision_mask = Carried.HITS
		WorldSounds.play_at(&"chop_deep", thing.global_position, -5.0, 0.7)
		Bits.splash(thing, thing.global_position, 0.3)
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p.ship == ship:
				p.shake(0.35)
				Feel.play(p, &"thud", 1.0))


# ---------------------------------------------------------------- towing it by hand, or on the hook

func _take_the_rope(who: Player) -> void:
	var was := towed_by
	_drop_the_rope()
	if was == who:
		return
	towed_by = who
	thing.state = Carried.State.TOWED
	who.sounds.play("log_pick", -18.0)
	who.say("You have it by a rope. Swim, and press [%s] to let it go" % who.controls.button_name(&"interact"), 4.0)


func _drop_the_rope() -> void:
	if towed_by and thing.state == Carried.State.TOWED:
		thing.state = Carried.State.LOOSE
	towed_by = null
	rope.hide()


func _follow_swimmer(delta: float) -> void:
	var who := towed_by
	if not is_instance_valid(who) or thing.state != Carried.State.TOWED or not afloat() or who.mode != Player.Mode.SWIM:
		_drop_the_rope()
		return
	var hold := who.global_position + Vector3.UP
	var way := Vector3(hold.x - thing.global_position.x, 0.0, hold.z - thing.global_position.z)
	if way.length() > 9.0 or (way.length() > 1.6 and who.controls.take(&"interact")):
		_drop_the_rope()
		return
	if way.length() > 2.1:
		thing.tow(hold, clampf((way.length() - 1.9) * 3.0, 0.0, PULLS))
		who.velocity *= 1.0 - 1.8 * delta # it is a weight to swim with


## A hook on a rope catches the bag, and only while it floats.
func hook_gap(at: Vector3) -> float:
	return Vector2(at.x - thing.global_position.x, at.z - thing.global_position.z).length() - 0.2 if afloat() and absf(at.y - top().y) < 1.6 else INF


func hook_place() -> Vector3:
	return top() + Vector3.DOWN * 0.25


# ---------------------------------------------------------------- the way up

func _rise() -> void:
	thing.sleeping = false
	var r := share()
	var at := thing.global_position
	var sea := Sea.height_at(at.x, at.z)
	var weight := thing.mass * maxf(1.0 - 1.0 / thing.density, 0.05) * 9.8 # what is left of it in the water
	var high := top().y
	var up := 0.0
	if r >= 1.0: # the air in it swells as there is less water over it
		var swell := minf((10.0 + _from) / (10.0 + clampf(sea - at.y, 0.0, 40.0)), 2.2)
		up = weight * minf(maxf(r, 1.2) * swell, 3.0) * clampf((sea - high) / 0.7 + 0.5, 0.0, 1.0)
	else:
		var to := lerpf(bottom + 0.8, sea - 3.0, (r - STIRS) / (1.0 - STIRS))
		up = weight * clampf(1.0 + (to - at.y) * 0.45 - thing.linear_velocity.y * 0.6, 0.0, 1.5)
	thing.apply_force(Vector3.UP * up, thing.global_basis * tie)
	var drift := Drift.of(self)
	var raft: Ship = drift.ship if drift else null
	if raft and high > sea - 2.5 and raft.deck.covers(raft.to_local(at), 0.5): # it came up under the raft. It slides out from there
		var out := (at - raft.global_position) * Vector3(1, 0, 1)
		thing.apply_central_force((out.normalized() if out.length() > 0.3 else raft.global_basis.x) * thing.mass * 3.0)
	var is_up := r >= 1.0 and high > sea - 0.35
	if is_up and not _was_up and thing.linear_velocity.y > 0.4:
		Bits.splash(self, Vector3(at.x, sea, at.z), 1.5)
		WorldSounds.play_at(&"splash_big", Vector3(at.x, sea, at.z), -5.0)
	_was_up = is_up


func _process(_delta: float) -> void:
	if towed_by and is_instance_valid(towed_by):
		rope.show()
		rope.draw(towed_by.get_global_transform_interpolated().origin + Vector3.UP * 1.05, top() + Vector3.DOWN * 0.35, 0.12)


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"air": bags.map(func(b: LiftBag) -> float: return snappedf(b.air, 0.01)), "from": snappedf(_from, 0.1)}


func unpack(d: Dictionary) -> void:
	for one: Variant in Saves.list(d, "air").slice(0, room):
		tie_on(clampf(float(one), 0.0, 1.0) if one is float or one is int else 0.0)
	_from = Saves.number(d, "from", 11.0, 0.5, 40.0)
