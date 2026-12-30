class_name Dangers
extends Node3D
## Which animals may come, when and how many, and what they may do to you. Every number about them is in this one place.
## It also keeps what the raft's own shark thinks of you, and what the game has explained once already.
##
##   Dangers.of(node)                      finds it
##   may_attack(by, who), claim, let_go    nobody is ever attacked by two animals at once, and there is a rest after each
##   Dangers.sting(who, &"stonefish")      one call for everything that stings
##   smell(where, strength)                blood in the water, 0 to 1. Every shark has the same call

const KEPT_AS := "dangers"

const KINDS: Dictionary[StringName, Dictionary] = {
	## harm is health out of 100. cruise and fast are metres a second. rest is how long it leaves you after a bite, and away how long
	## until the next visit, least and most. after is how far into a new game it first may come. hits is how many stabs drive it off.
	&"tiger_shark": {"name": "Tiger shark", "harm": 35.0, "cruise": 2.1, "fast": 7.4, "rest": Vector2(26, 38), "stays": 170.0, "away": Vector2(150, 260), "after": 420.0, "hits": 3,
		"advice": "Tiger shark. Keep your eyes on it and it keeps its distance."},
	&"bull_shark": {"name": "Bull shark", "harm": 28.0, "bump": 5.0, "cruise": 2.4, "fast": 6.6, "rest": Vector2(14, 22), "stays": 90.0, "away": Vector2(140, 240), "after": 300.0, "hits": 3,
		"advice": "Bull shark. It bumps you first. Get out before it comes back."},
	&"hammerhead": {"name": "Great hammerhead", "harm": 32.0, "cruise": 1.9, "fast": 7.8, "rest": Vector2(30, 45), "stays": 200.0, "away": Vector2(120, 220), "after": 240.0, "hits": 3,
		"advice": "Great hammerhead. It hunts rays, not people. Drop your fish if it comes close."},
	&"barracuda": {"name": "Great barracuda", "harm": 18.0, "cruise": 3.4, "fast": 11.0, "after": 300.0, "waits": Vector2(8, 13), "away": Vector2(120, 220), "stays": 90.0,
		"advice": "A barracuda goes for what glints. Metal, glass and fish on a string all do."},
	&"moray": {"name": "Giant moray", "harm": 12.0, "each_second": 3.0, "warns_at": 2.4, "strikes_at": 1.30, "pulls": 4, "beat": 0.85, "holds": 9.0,
		"advice": "A moray eel bites when you come too close to its hole. Mesh gloves stop it."},
	&"triggerfish": {"name": "Titan triggerfish", "harm": 8.0, "cone": 38.0, "high": 9.0, "warns": 2.0, "gap": 2.4, "fast": 4.8,
		"advice": "Titan triggerfish. The water over its nest is its own. Swim out sideways, not up."},
	&"stonefish": {"name": "Stonefish", "harm": 35.0, "seconds": 10.0, "slow": 0.55, "slow_for": 14.0, "advice": "Stonefish. Boots stop their needles."},
	&"stingray": {"name": "Stingray", "harm": 22.0, "seconds": 5.0, "slow": 0.70, "slow_for": 8.0, "advice": "Stingray. Walk crouched on sand and they swim off first."},
	&"lionfish": {"name": "Lionfish", "harm": 14.0, "seconds": 6.0, "slow": 0.80, "slow_for": 7.0, "advice": "Lionfish spines sting. Look, but keep your hands off."},
	&"jellyfish": {"name": "Box jellyfish", "harm": 26.0, "seconds": 7.0, "slow": 0.65, "slow_for": 9.0, "advice": "Box jellyfish. Give those threads plenty of room."},
}

const MOST_NEAR := 2 ## big hunters near one person at once, the raft's own shark among them
const REST := 14.0 ## seconds after an attack in which nothing else may go for the same person
const TOGETHER := 3.6 ## divers this close to each other look like one big animal
const TOGETHER_HELPS := 0.45 ## and then hunters are only this bold
const SMELLS_FROM := 120.0 ## metres
const AWAKE_WITHIN := 42.0 ## animals of the reef sleep while everybody is further off than this
const CHANCE := 0.045 ## each second, that a hunter comes once everything suits it
const TOWN_CALM := 100.0 ## metres from the hull and the pontoons of Container Town. Nothing hunts there

const TRUST_FOR_FRIEND := 0.6 ## of 1. From here on the raft's shark leaves the raft alone and follows you
const TRUST_FOR_A_MEAL := 0.22
const MEALS_APART := 25.0 ## seconds. What it gets sooner than that counts for less
const GROWS_HUNGRY := 0.25 ## what a whole day, 24 minutes, without a fish takes off that again

var trust := 0.0 ## what the raft's shark thinks of you, 0 to 1
var meals := 0 ## how many fish it has had from you
var said: Array[String] = [] ## what has been explained
var asleep := false ## nothing comes by itself. For tests
var kept_for: Node = null ## a named animal is about, see named_beast.gd. Everything smaller keeps away from it

var _claims := {} # who: [the animal, until when]
var _clock := 0.0
var _until_look := 0.5
var _until_think := 1.0
var _wake: Dictionary[Node, float] = {} # when each hunter may come


static func of(node: Node) -> Dangers:
	return node.get_tree().get_first_node_in_group(&"dangers") as Dangers


func _enter_tree() -> void:
	add_to_group(&"dangers")
	add_to_group(&"kept")


func _ready() -> void:
	asleep = get_tree().get_script() != null # a test or a picture. Theirs is the say


func pack() -> Dictionary:
	return {"trust": snappedf(trust, 0.01), "meals": meals, "said": said.duplicate()}


func unpack(d: Dictionary) -> void:
	trust = Saves.number(d, "trust", 0.0, 0.0, 1.0)
	meals = int(Saves.number(d, "meals", 0.0, 0.0, 99999.0))
	said.clear()
	for w: Variant in Saves.list(d, "said"):
		if w is String and (w as String).length() < 40 and said.size() < 60:
			said.append(w)


## Says something about an animal the first time it matters.
func tell(who: Player, what: StringName, words := "") -> void:
	if who == null or String(what) in said:
		return
	said.append(String(what))
	who.say(words if words != "" else String(KINDS[what].advice), 7.0)


# ---------------------------------------------------------------- one at a time

## Nobody has two animals at them at once, and everybody gets a rest after an attack.
func may_attack(by: Node, who: Player) -> bool:
	if who == null or who.needs.health <= 0.0:
		return false
	if not _claims.has(who):
		return true
	var c: Array = _claims[who]
	return not is_instance_valid(c[0]) or c[0] == by or _clock > c[1]


func claim(by: Node, who: Player, seconds := 12.0) -> bool:
	if not may_attack(by, who):
		return false
	_claims[who] = [by, _clock + seconds]
	return true


## It has bitten, or given up. Now that person is left alone for a while, by the others too.
func let_go(by: Node, who: Player, attacked := true) -> void:
	if _claims.has(who) and _claims[who][0] == by:
		_claims[who] = [self, _clock + (REST if attacked else 2.0)]


func rested(who: Player) -> bool:
	return not _claims.has(who) or _claims[who][0] != self or _clock > _claims[who][1]


## 1 for somebody on their own, less for two side by side.
func nerve(who: Player) -> float:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p != who and p.global_position.distance_to(who.global_position) < TOGETHER:
			return TOGETHER_HELPS
	return 1.0


func is_friend() -> bool:
	return trust >= TRUST_FOR_FRIEND


## The raft's shark has had a fish from somebody.
func fed(who: Player, food: float, soon: bool) -> void:
	var before := is_friend()
	trust = minf(trust + TRUST_FOR_A_MEAL * clampf(food, 0.5, 1.5) * (0.35 if soon else 1.0), 1.0)
	meals += 1
	if who == null:
		return
	if is_friend() and not before:
		tell(who, &"friend", "The whitetip has had enough of your fish to like you. It will follow you now, and leave the raft alone.")
	else:
		tell(who, &"fed", "It took the fish and left you alone. Keep feeding it.")


func forget() -> void:
	trust = 0.0


## A friend that gets no fish for a day or two is a friend no longer.
func _grow_hungry(seconds: float) -> void:
	var before := is_friend()
	trust = maxf(trust - GROWS_HUNGRY * seconds / 1440.0, 0.0)
	if before and not is_friend():
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			p.say("The whitetip is hungry. Throw it a fish, or it goes for the raft again.", 7.0)


# ---------------------------------------------------------------- who comes, and when

func _physics_process(delta: float) -> void:
	_clock += delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		_wake_the_reef()
	_until_think -= delta
	if _until_think <= 0.0:
		_until_think = 1.0
		_fish_vanish()
		if not asleep:
			_who_comes()
			_grow_hungry(1.0)


func _wake_the_reef() -> void:
	var people := get_tree().get_nodes_in_group(&"players")
	for d: Node3D in get_tree().get_nodes_in_group(&"reef_dangers"):
		var near := false
		for p: Player in people:
			near = near or p.global_position.distance_to(d.global_position) < AWAKE_WITHIN
		if d.is_physics_processing() != near:
			d.set_physics_process(near)
			d.set_process(near)
			d.visible = near


## Small fish are gone before you see why. That is the first warning.
func _fish_vanish() -> void:
	for s: Node3D in get_tree().get_nodes_in_group(&"sharks"):
		if not s.visible:
			continue
		for f: Node in get_tree().get_nodes_in_group(&"creatures"):
			if (f is LiveFish or f is WildFish) and f.get(&"kind") != &"barracuda" and (f as Node3D).global_position.distance_to(s.global_position) < 9.0:
				f.call(&"startle")


func _who_comes() -> void:
	if is_instance_valid(kept_for):
		return
	var played: float = (get_parent() as World).shark.clock if get_parent() is World else 9999.0
	for s: Node3D in get_tree().get_nodes_in_group(&"hunters"):
		if not s.call(&"is_away") or played < float(KINDS[s.get(&"kind")].after) or _clock < _wake.get(s, 0.0):
			continue
		for who: Player in get_tree().get_nodes_in_group(&"players"):
			if suits(s.get(&"kind"), who) and near_to(who) < MOST_NEAR and randf() < CHANCE * nerve(who):
				s.call(&"come", who)
				break


## Is this the place and the hour for it?
func suits(kind: StringName, who: Player) -> bool:
	if who.mode != Player.Mode.SWIM or who.needs.health <= 0.0 or is_town_water(who.global_position):
		return false
	var hour := Weather.hour
	var here := who.global_position
	var deep := -ground_at(here)
	match kind:
		&"tiger_shark":
			return deep > 4.0 and (hour > 18.3 or hour < 6.2 or Places.far_from(&"wreck", here.x, here.z) < 70.0)
		&"bull_shark":
			return deep > 1.5 and deep < 7.5 and Places.far_from(&"home", here.x, here.z) < 75.0 and (hour > 17.7 and hour < 21.5 or hour > 4.5 and hour < 6.5)
		&"hammerhead":
			return deep > 3.4 and hour > 6.3 and hour < 17.6 and Places.far_from(&"sandbar", here.x, here.z) < 85.0
		&"barracuda":
			return deep > 3.0 and (Weather.daylight < 0.55 or here.y < -7.0) and Barracuda.glints(who)
	return false


## How many big hunters are about this person already.
func near_to(who: Player) -> int:
	var n := 0
	for s: Node3D in get_tree().get_nodes_in_group(&"sharks"):
		if s.visible and s.global_position.distance_to(who.global_position) < 50.0:
			n += 1
	return n


## It has gone, and stays away this long.
func went(who: Node, seconds: float) -> void:
	_wake[who] = _clock + seconds


## Blood brings the ones that are not here yet sooner.
func smelled(who: Node, strength: float) -> void:
	_wake[who] = _wake.get(who, _clock) - 90.0 * strength


func smell(where: Vector3, strength: float) -> void:
	for s: Node in get_tree().get_nodes_in_group(&"sharks"):
		s.call(&"smell", where, strength)


## The sea belongs to this one for now. Whatever else hunts about here goes, and so does the raft's own shark.
func leave_it_to(beast: Node) -> void:
	kept_for = beast
	for s: Node in get_tree().get_nodes_in_group(&"sharks"):
		if s != beast and s.has_method(&"leave"):
			s.call(&"leave", 60.0)


## The calm water round Container Town: this close to the long line of its hull. It lies turned by 24 degrees, 230 m long.
static func is_town_water(at: Vector3, spare := 0.0) -> bool:
	var middle: Vector2 = Places.ALL[&"town"].at
	var half := Vector2.from_angle(deg_to_rad(-24.0)) * 115.0
	var p := Vector2(at.x, at.z)
	return Geometry2D.get_closest_point_to_segment(p, middle - half, middle + half).distance_to(p) < TOWN_CALM + 28.0 + spare


func ground_at(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, minf(p.y + 1.0, 20.0), p.z), Vector3(p.x, -14.0, p.z), Player.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return -11.0 if hit.is_empty() else (hit.position as Vector3).y


## From a place in the sea towards the sandbar, until the water is only this deep.
static func up_the_beach(near: Node3D, from: Vector3, deep: float) -> Vector3:
	var middle: Vector2 = Places.ALL[&"sandbar"].at
	var in_way := Vector3(middle.x - from.x, 0.0, middle.y - from.z).normalized()
	var p := Vector3(from.x, 0.0, from.z) - in_way * 16.0
	for i in 120:
		var hit := near.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p - Vector3.UP * 14.0, Player.GROUND))
		if not hit.is_empty() and (hit.position as Vector3).y > -deep:
			return hit.position
		p += in_way * 0.3
	return from


# ---------------------------------------------------------------- what they do to you

## Everything that stings goes through here: harm at once, more over some seconds, and slow legs.
static func sting(who: Player, kind: StringName) -> void:
	var d := KINDS[kind]
	var wits := Wits.of(who)
	if wits:
		wits.stung(kind, d.harm, d.seconds, d.slow, d.slow_for)
	else:
		who.needs.harm(d.harm, &"sting")
	var all := Dangers.of(who)
	if all:
		all.tell(who, kind)


## A shark takes a fish off your string rather than a piece of you.
static func takes_a_fish(who: Player, mouth: Vector3) -> bool:
	return FishString.rip(who, mouth)
