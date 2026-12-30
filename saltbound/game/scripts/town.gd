class_name Town
extends Node
## How you stand with Container Town, and how it has grown because of you. The place itself is town_place.gd and the people
## are residents.gd. This only remembers. Get it from anywhere with  Town.of(node)

signal trust_changed(now: int, by: int)
signal grew(what: StringName) ## something new to see. Its name is one of those in GROWS
signal opened(door: StringName) ## a door that was shut to you: &"bridge" or &"berth"
signal cross(why: String) ## you are off the docks until morning

const KEPT_AS := "town"
const TO_THE_BRIDGE := 2 ## jobs before Ines Marrow sees you
const TO_BE_FORGIVEN := 3 ## and before the town forgets that you sold its filter
const DEAR := 2.0 ## what things cost here until then
const MORNING := 6.0 ## the hour a ban ends

## What each kind of job adds to the town, one thing each time, and then something from ALWAYS.
const GROWS: Dictionary[StringName, Array] = {
	&"catch": [&"smokehouse", &"fish_tubs"], &"salvage": [&"scrap_arch", &"bell_post"], &"delivery": [&"tea_stall", &"parcel_shelf"],
	&"rescue": [&"new_home", &"washing_lines"], &"hunt": [&"jaw_gate"], &"repair": [&"crane_lights", &"water_wheel"],
	&"tow": [&"boat_cafe"], &"stakeout": [&"night_watch"], &"survey": [&"wall_chart"],
}
const ALWAYS: Array[StringName] = [&"garden_1", &"stack_lights_1", &"bunting", &"garden_2", &"stack_lights_2", &"garden_3", &"stack_lights_3", &"garden_4"]

var seen := false ## somebody from the crew has been here
var trust := 0 ## jobs done since they last had a reason to be cross with you
var jobs_done := 0
var grown: Array[StringName] = []
var banned_until := 0.0 ## in hours since the first midnight, like now()
var sold_out := false ## the filter went to the voice on the radio
var berth := false ## you have one of your own
var ship_name := ""

var _until_look := 0.0


static func of(node: Node) -> Town:
	return node.get_tree().get_first_node_in_group(&"town") as Town


func _enter_tree() -> void:
	add_to_group(&"town")
	add_to_group(&"kept")


## Remembers when somebody gets there for the first time.
func _process(delta: float) -> void:
	_until_look -= delta
	if seen or _until_look > 0.0:
		return
	_until_look = 1.0
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if Places.far_from(&"town", who.global_position.x, who.global_position.z) < float(Places.ALL[&"town"].wide):
			seen = true


## Hours since the first midnight.
static func now() -> float:
	return Weather.day * 24.0 + Weather.hour


func is_banned() -> bool:
	return now() < banned_until


## Somebody started a fight. Nobody deals with you until the sun is up.
func ban(why: String) -> void:
	var midnight := Weather.day * 24.0
	banned_until = midnight + MORNING if Weather.hour < MORNING else midnight + 24.0 + MORNING
	cross.emit(why)


func bridge_is_open() -> bool:
	return trust >= TO_THE_BRIDGE and not sold_out


## Will the gate to her stairs open for you? It also does for a stranger whose job ends on her desk.
func lets_you_up() -> bool:
	var jobs := Jobs.of(self)
	return bridge_is_open() or (jobs != null and jobs.leads_to(&"marrow"))


## What things cost here just now, times this.
func dearer() -> float:
	return DEAR if sold_out else 1.0


## A job is done. jobs.gd calls this.
func did_a_job(kind: StringName) -> void:
	jobs_done += 1
	like(1)
	grow(_next_for(kind))


func like(by: int) -> void:
	var was := bridge_is_open()
	trust = maxi(trust + by, 0)
	if sold_out and trust >= TO_BE_FORGIVEN:
		sold_out = false
	trust_changed.emit(trust, by)
	if bridge_is_open() and not was:
		opened.emit(&"bridge")


## You sold what they trusted you to bring.
func betray() -> void:
	sold_out = true
	like(-trust)


func give_berth() -> void:
	if not berth:
		berth = true
		opened.emit(&"berth")


func grow(what: StringName) -> void:
	if what != &"" and not grown.has(what):
		grown.append(what)
		grew.emit(what)


func _next_for(kind: StringName) -> StringName:
	for some: Array in [GROWS.get(kind, []), ALWAYS]:
		for what: StringName in some:
			if not grown.has(what):
				return what
	return &""


static func _all_that_grows() -> Array[StringName]:
	var out := ALWAYS.duplicate()
	for some: Array in GROWS.values():
		out.append_array(some)
	return out


func pack() -> Dictionary:
	return {"seen": seen, "trust": trust, "jobs_done": jobs_done, "grown": grown.duplicate(), "banned_until": banned_until, "sold_out": sold_out, "berth": berth, "ship_name": ship_name}


func unpack(d: Dictionary) -> void:
	seen = Saves.yes(d, "seen")
	trust = int(Saves.number(d, "trust", 0, 0, 1000))
	jobs_done = int(Saves.number(d, "jobs_done", 0, 0, 1e5))
	banned_until = minf(Saves.number(d, "banned_until", 0, 0, 1e7), now() + 24.0 + MORNING)
	sold_out = Saves.yes(d, "sold_out")
	berth = Saves.yes(d, "berth")
	ship_name = Saves.word(d, "ship_name").left(24)
	grown.clear()
	var all := _all_that_grows()
	for what: Variant in Saves.list(d, "grown"):
		if what is String and all.has(StringName(what)) and not grown.has(StringName(what)):
			grown.append(StringName(what))
