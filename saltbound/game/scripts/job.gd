class_name Job
extends Node3D
## A job somebody has taken on. The nine kinds each have a script of their own that extends this: job_<kind>.gd, with
## const READY := true  once it works. jobs.gd makes it, saves it and clears it away.
##
## It goes in three steps, and step_to() moves it along:  &"out"  on the way there    &"work"  at the place    &"back"  on the way to
## whoever pays. Things it puts into the world are its children, or are made with Loose, Drift and so on and taken away in clear_up().

signal arrived ## one of the crew is at the place, for the first time
signal got ## they have what they came for, or have done it. Send it with has_got()
signal moved_on ## the words or the mark have changed

const STEPS: Array[StringName] = [&"out", &"work", &"back"]
const HERE := 45.0 ## metres from the place that count as being there

var offer := {} ## the note off the board, see Jobs.offers
var step := &"out"
var twist: Twist = null
var site := Vector3.ZERO ## where it really is
var jobs: Jobs
var world: World
var is_there := false ## arrived has been sent
var has_it := false ## got has been sent


# ---------------------------------------------------------------- what each kind may change

## Fills in a note for the board: "title", "says", "where" (a name in Places, or [x, z]) and anything of its own. Only plain
## things, because it is saved. "luck" is a RandomNumberGenerator, so the same seed always makes the same job.
static func make_offer(_d: Dictionary, _luck: RandomNumberGenerator, _from: Jobs) -> void:
	pass


## Can it be done just now? For example, a fish that this crew has never seen would not be fair.
static func is_fair(_from: Jobs) -> bool:
	return true


## Put things into the world. After a saved game this comes first and then unpack().
func begin() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Where to go now, for the compass and the chart. INF for nowhere.
func mark() -> Vector3:
	return pays_at() if step == &"back" else site


## What to do now, in one short line.
func words(_who: Player) -> String:
	return ""


## What somebody can say to a resident about it: [{"say": "Here is your crate", "do": Callable, "first": true}]
## "first" puts it above everything else they can talk about. residents.gd asks.
func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step == &"back" and resident == StringName(offer.get("from", "")):
		return [{"say": hands_over(), "do": func() -> void: jobs.finish(who), "first": true}]
	return []


## What you say when you hand it over.
func hands_over() -> String:
	return "It's done"


## The hour a bunk should wake them at because this can't be done before, or -1.
func wake_at() -> float:
	return -1.0


## Take everything out of the world again. The children go by themselves.
func clear_up() -> void:
	pass


func pack() -> Dictionary:
	return {}


func unpack(_d: Dictionary) -> void:
	pass


# ---------------------------------------------------------------- for them to use

func step_to(what: StringName) -> void:
	step = what
	moved_on.emit()
	jobs.changed()


## They have it. The twist hears of this.
func has_got() -> void:
	if not has_it:
		has_it = true
		got.emit()


func fail(why: String) -> void:
	jobs.fail(why)


## The place of whoever pays, from the marks in the town.
func pays_at() -> Vector3:
	return jobs.place_of(StringName(offer.get("from", "board")))


## The nearest of the crew to a point, or null.
func nearest(to: Vector3) -> Player:
	var best: Player = null
	for who in world.players:
		if best == null or who.global_position.distance_squared_to(to) < best.global_position.distance_squared_to(to):
			best = who
	return best


func how_far(to: Vector3) -> float:
	var who := nearest(to)
	return Vector2(who.global_position.x - to.x, who.global_position.z - to.z).length() if who else INF


func tell_all(text: String, seconds := 5.0) -> void:
	for who in world.players:
		who.say(text, seconds)
