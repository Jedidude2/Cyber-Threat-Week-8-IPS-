extends Twist
## A storm comes up in the middle of it. For most jobs it breaks once they have what they came for, so everything they have won
## stands loose on the deck on the way home. A parcel is caught on its way out. Work that takes a while is caught in the middle of it.

const READY := true
## When it is seen, and in how many seconds it breaks after that.
const COMES: Dictionary[StringName, Array] = {
	&"catch": [&"got", 80.0], &"salvage": [&"got", 90.0], &"delivery": [&"way", 60.0], &"rescue": [&"got", 80.0], &"hunt": [&"got", 75.0],
	&"repair": [&"there", 95.0], &"tow": [&"got", 85.0], &"stakeout": [&"there", 50.0], &"survey": [&"there", 120.0],
}
const OUT := 85.0 ## metres that the raft goes with a parcel before the storm shows
const PACE := 2.6 ## metres a second, for how long it has to last
const LASTS := Vector2(170.0, 330.0)

enum { WAITS, COMING, ON, OVER }

var stage := WAITS

var _from := Vector3.INF # where the raft lay when they had the parcel


## Not for a crew that has only just set out.
static func is_fair_now() -> bool:
	return (Weather.day - 1) * 24.0 + Weather.hour > Weather.START + 12.0 and Weather.storm_in == INF


static func on_the_board() -> String:
	return "The glass is falling. Take some rope"


func begin() -> void:
	job.arrived.connect(_on_there)
	job.got.connect(_on_got)


func _comes() -> Array:
	return COMES.get(StringName(str(job.offer.get("kind", ""))), COMES[&"catch"])


func _on_there() -> void:
	if _comes()[0] == &"there":
		_bring()


func _on_got() -> void:
	if _comes()[0] == &"way":
		_from = job.world.ship.global_position # the raft takes it there, so the storm waits until that is on its way
	else: # it is also there for whoever had it before they had been to the place
		_bring()


func _bring() -> void:
	if stage != WAITS:
		return
	stage = COMING
	var who := job.nearest(job.site)
	var home := job.pays_at() if _comes()[0] != &"way" else job.site
	var way := Vector2(home.x - who.global_position.x, home.z - who.global_position.z) if who else Vector2.RIGHT
	Weather.bring_storm(_comes()[1], clampf(way.length() / PACE + 70.0, LASTS.x, LASTS.y), way)
	job.jobs.changed()


func tick(_delta: float) -> void:
	match stage:
		WAITS:
			if _from != Vector3.INF and Vector2(job.world.ship.global_position.x - _from.x, job.world.ship.global_position.z - _from.z).length() > OUT:
				_bring()
		COMING:
			if Weather.storm > 0.3:
				stage = ON
				job.jobs.changed()
			elif Weather.storm_in == INF: # it has blown over in the meantime
				stage = OVER
		ON:
			if Weather.storm < 0.05:
				stage = OVER
				job.jobs.changed()


## While it is about, the second line is about the storm.
func words(line: String, who: Player) -> String:
	if stage != COMING and stage != ON:
		return line
	var goal := line.get_slice("\n", 0)
	if stage == COMING:
		return goal + "\nA storm is coming. Tie down what you want to keep"
	return goal + "\n" + StormDeck.advice(who, line)


func pack() -> Dictionary:
	return {"stage": stage, "from": [snappedf(_from.x, 0.1), snappedf(_from.z, 0.1)] if _from != Vector3.INF else []}


func unpack(d: Dictionary) -> void:
	stage = int(Saves.number(d, "stage", WAITS, WAITS, OVER))
	var from := Saves.list(d, "from")
	if from.size() == 2 and from.all(func(n: Variant) -> bool: return n is float or n is int):
		_from = Vector3(from[0], 0.0, from[1])
