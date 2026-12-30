class_name Keeper
extends Node3D
## Whoever waits for a parcel on its landing. They wave you in, watch how you carry it, and tell you what they think of its state when
## they take it off you.

const HEARS := 26.0 ## metres that a shout carries
const SEES := 95.0 ## further off than this they needn't move
const TURNS := 2.6 ## radians a second

const PEOPLE: Array[Dictionary] = [
	{"name": "Hattie", "look": {"body": &"b", "skin": Color(0.88, 0.68, 0.56), "hair": Color(0.72, 0.70, 0.66), "shirt": Color(0.20, 0.44, 0.46), "leather": Color(0.42, 0.28, 0.18), "trousers": Color(0.30, 0.26, 0.22)}, "wears": {&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots"}},
	{"name": "Dov", "look": {"body": &"a", "skin": Color(0.46, 0.30, 0.21), "hair": Color(0.09, 0.07, 0.06), "shirt": Color(0.84, 0.62, 0.22), "leather": Color(0.26, 0.20, 0.16), "trousers": Color(0.22, 0.28, 0.34)}, "wears": {&"body": &"work_shirt", &"legs": &"shorts", &"feet": &"boots", &"head": &"cap"}},
	{"name": "Sister Bea", "look": {"body": &"b", "skin": Color(0.66, 0.46, 0.34), "hair": Color(0.18, 0.11, 0.08), "shirt": Color(0.62, 0.22, 0.20), "leather": Color(0.34, 0.24, 0.18), "trousers": Color(0.18, 0.22, 0.26)}, "wears": {&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots", &"hands": &"work_gloves"}},
]
const CALLS: Array[String] = ["Over here! That's my parcel!", "Round this side! Mind the step, there isn't one!", "Is that it? Is that IT?", "Put it down on the boards! Gently! GENTLY!"]
const NOT_YET: Array[String] = ["Is that my parcel? No? Then what are you doing out here?", "I'm waiting for something from the town. It isn't you, is it?", "They said it would come by raft. They didn't say when."]
## What they say when they have it, for each of the states in cargo.gd, best first.
const THANKS: Array[Array] = [
	["Not a scratch on it. I'd marry you if I weren't so busy.", "Good as new! I'm telling everybody.", "Look at that. You carried it like an egg."],
	["It rattles a bit. So do I. Thank you.", "Nearly perfect. Like my teeth."],
	["Did you row with it?", "Some of it is still the right shape. I'll take it."],
	["Half of it, then. The other half was always going to be trouble.", "I can glue this. I've got glue. I've got all winter."],
	["Ah. A puzzle. I like puzzles.", "I was hoping for fewer pieces."],
]

var who_is := {}
var parcel: Cargo = null
var waits := true ## nobody has brought it yet
var comes := func() -> bool: return true ## is it here with them?

var _called := 0 # 1 when they saw you come without it, 2 when they have called you over
var _waves := 0.0
var _talks := 0.0
var _until_look := 0.0
var _guest: Player = null
var _far := INF
var _posed := 0

@onready var body: Body = $Body


## Which one of them it is. The same note always has the same one.
func be(luck: int) -> void:
	who_is = PEOPLE[posmod(luck, PEOPLE.size())]
	body.wear(who_is.look)
	body.dress(who_is.wears)


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.3
		_posed += 1
		_look_about()
	body.visible = _far < SEES * 2.0
	body.set_process(_far < SEES or _posed < 4) # a few times at the start, so that they stand and don't hold their arms out
	if _far >= SEES or _guest == null:
		return
	_waves -= delta
	_talks -= delta
	var by := _guest.global_position - global_position
	var home := (get_parent() as Node3D).global_rotation.y
	var want := atan2(-by.x, -by.z) if _far < 40.0 else home
	global_rotation.y = rotate_toward(global_rotation.y, want, TURNS * delta)
	body.look_at_spot(_guest.camera.global_position if _far < 14.0 else null)
	body.act = &"carry" if parcel else (&"offer" if _talks > 0.0 else &"stand")
	body.also = &"wave" if _waves > 0.0 and not parcel else &""


func _look_about() -> void:
	_far = INF
	_guest = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var far := p.global_position.distance_to(global_position)
		if far < _far:
			_far = far
			_guest = p
	if _far < SEES and waits and _far > 12.0 and _waves < -2.5:
		_waves = 1.6
	if _far < HEARS and waits and visible and _called != (2 if comes.call() else 1) and _called < 2:
		_called = 2 if comes.call() else 1
		_waves = 2.4
		say((CALLS if _called == 2 else NOT_YET).pick_random())


func say(line: String) -> void:
	_talks = clampf(line.length() * 0.05, 1.0, 4.0)
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(global_position) < HEARS + 4.0 and SpeechCard.of(p):
			SpeechCard.of(p).show_line(who_is.get("name", "Hattie"), line, 4.5)


## They pick it up and keep it. It is only something to look at from now on.
func take(it: Cargo) -> void:
	parcel = it
	waits = false
	it.wanted_by = 0
	it.remove_from_group(&"cargo")
	it.remove_from_group(&"loose") # so that nobody saves it
	it.process_mode = Node.PROCESS_MODE_DISABLED
	it.freeze = true
	it.collision_layer = 0
	it.collision_mask = 0
	it.reparent(self)
	var across := PI * 0.5 if it.size.z > it.size.x else 0.0
	it.transform = Transform3D(Basis(Vector3.UP, across), Vector3(0.0, 1.0 + it.size.y * 0.5, -0.20 - minf(it.size.x, it.size.z) * 0.5))
	var how := 0
	while how < THANKS.size() - 1 and it.condition <= float(Cargo.WORDS[how][0]):
		how += 1
	say(THANKS[how].pick_random())
