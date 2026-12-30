class_name Twist
extends Node3D
## What makes a job go differently from what was on the board. Each one has a script of its own that extends this:
## twist_<name>.gd, with  const READY := true  once it works. It is a child of its job and hears  job.arrived  and  job.got

var job: Job


## Does it go with this kind of job? The whole plan is that they all do.
static func fits(_kind: StringName) -> bool:
	return true


## Is this a fair hour to offer it?
static func is_fair_now() -> bool:
	return true


## What the board says about it, or nothing if it should come as a surprise.
static func on_the_board() -> String:
	return ""


## Changes the note before it goes up on the board, such as the place it names. Only plain things, because it is saved.
static func change_offer(_d: Dictionary, _luck: RandomNumberGenerator, _from: Jobs) -> void:
	pass


## Called once the job has put its own things into the world, when it is taken on and again when a game is carried on.
func begin() -> void:
	pass


## Every frame while the job is on.
func tick(_delta: float) -> void:
	pass


## The job says that this is where to go. Say something else if they were told wrong.
func mark(at: Vector3) -> Vector3:
	return at


## The job says that this is what to do now. Say something else, or add to it.
func words(line: String, _who: Player) -> String:
	return line


## False while what they came for can't be found or done, for example by day. The job asks before it lets anyone begin.
func allows(_who: Player) -> bool:
	return true


## And why not, in a few words.
func why_not() -> String:
	return ""


## The hour a bunk should wake them at because the job waits for it, or -1.
func wake_at() -> float:
	return -1.0


## More to say to somebody, like Job.options_for.
func options_for(_resident: StringName, _who: Player) -> Array[Dictionary]:
	return []


## What they can say to whoever wanted it, after the job has had its say. Change a line, add one or leave it as it is.
func rework(options: Array[Dictionary], _resident: StringName, _who: Player) -> Array[Dictionary]:
	return options


## What the twist makes of the share of the pay they are about to get.
func pays(share: float) -> float:
	return share


## Another note that starts as soon as this job is paid, or nothing.
func what_next() -> Dictionary:
	return {}


## Somebody else that they could go to, for a second mark. INF for nobody.
func other_mark() -> Vector3:
	return Vector3.INF


## Could they take it to this one now, as well as to whoever asked for it?
func leads_to(_resident: StringName) -> bool:
	return false


## Take everything out of the world again.
func clear_up() -> void:
	pass


func pack() -> Dictionary:
	return {}


func unpack(_d: Dictionary) -> void:
	pass
