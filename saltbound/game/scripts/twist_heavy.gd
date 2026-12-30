extends Twist
## Too heavy for one trip. Once they have it, it turns out to be only half. The other half waits, tied to a buoy or back on the dock.
## Whoever wanted it pays for half, and they choose: call it a day, or go back for the rest while the weather gets worse.

const READY := true
const HALF := 0.5
const EXTRA := 1.2 ## the second half pays this much of the first, for the weather
const BLOWS_IN := 150.0 ## seconds until the weather is bad
const BLOWS_FOR := 200.0

## what: the cargo that is left. called: its name. why: how they find out.
const REST: Dictionary[StringName, Dictionary] = {
	&"catch": {"what": "tub", "called": "tub of live crabs", "why": "There's a tag on the buoy: \"And the crabs.\" That's the other half of the order, and it weighs as much as you do."},
	&"salvage": {"what": "crate", "called": "second crate", "why": "It comes in two halves, and this is one. The other won't fit on the same trip. It's tied to the buoy."},
	&"delivery": {"what": "crate", "called": "second crate", "why": "There are two of these. One is all your raft can take in this. The other stays on the dock for now."},
	&"rescue": {"what": "chest", "called": "sea chest", "why": "\"My chest! Everything I own is in it.\" It's tied to a buoy, and it weighs more than its owner. Not on this trip."},
	&"hunt": {"what": "drum", "called": "drum of oil and teeth", "why": "There's a lot of it. Teeth, skin and oil. You leave half of it tied to a buoy, or you'd go under."},
	&"repair": {"what": "drum", "called": "worn out parts", "why": "The old parts are worth money too. They weigh a ton, so they wait on a buoy."},
	&"tow": {"what": "chest", "called": "boat's gear", "why": "They threw everything heavy over the side to stay afloat, and tied it to a buoy. It's worth as much as the boat."},
	&"stakeout": {"what": "sack", "called": "second sack", "why": "That's only one sack. He gave up the other as well: it's out at sea, tied to a buoy."},
	&"survey": {"what": "crate", "called": "crate of rocks", "why": "\"And bring me the rocks,\" it says on the back. A whole crate of them stands ready on the buoy. Not on this trip."},
}

var knows := false ## they have heard that there is more
var going_back := false
var left_at := Vector3.INF ## where the rest is

var _until := -1.0
var _buoy: Node3D = null


static func fits(kind: StringName) -> bool:
	return REST.has(kind)


func begin() -> void:
	job.got.connect(func() -> void: _until = 2.5)


func rest() -> Dictionary:
	return REST.get(StringName(str(job.offer.get("kind", ""))), REST[&"salvage"])


func tick(delta: float) -> void:
	if _until < 0.0:
		return
	_until -= delta
	if _until < 0.0:
		knows = true
		_leave_it()
		for who in job.world.players:
			PaperCard.show_to(who, {"title": "That's only half", "says": rest().why, "hand": &"plain"})
			who.sounds.play("log_drop", -14.0)
		job.jobs.changed()


## A buoy with the rest tied to it, near where they got the first half. A parcel's other half stays on the dock.
func _leave_it() -> void:
	if job.offer.get("kind") == "delivery":
		left_at = job.jobs.spot(&"DropOff").origin
		return
	var at := Vector2(job.site.x, job.site.z)
	if job.offer.get("kind") == "stakeout": # he hid it out at sea
		at = Landing.out_from(&"pump", 0.6)
	elif Places.close_to_any(at.x, at.y, 6.0):
		at = Landing.out_from(Places.nearest(at.x, at.y), 0.9)
	left_at = Vector3(at.x, 0.0, at.y)
	_show()


func _show() -> void:
	if _buoy or not left_at.is_finite() or job.offer.get("kind") == "delivery":
		return
	_buoy = (load("res://scenes/jobs/tied_buoy.tscn") as PackedScene).instantiate()
	_buoy.set("what", StringName("cargo_" + String(rest().what)))
	_buoy.set("called", rest().called)
	_buoy.position = left_at # first, because a buoy stays where it starts
	add_child(_buoy)


func words(line: String, _who: Player) -> String:
	if not knows or job.step != &"back":
		return line
	return "%s\nThis is half of it. The rest won't fit on this trip" % line.get_slice("\n", 0)


## The two ways to hand over the first half.
func rework(options: Array[Dictionary], resident: StringName, _who: Player) -> Array[Dictionary]:
	if not knows or resident != StringName(job.offer.get("from", "")):
		return options
	var out: Array[Dictionary] = []
	for one in options:
		if not one.get("first", false) or not out.is_empty():
			out.append(one)
			continue
		var again := one.duplicate()
		again.say = "Here's half of it. I'll go back for the rest"
		again.answer = "In this? The sky's going black. Well, it's your neck. Half now, and more when I see it."
		again["do"] = func() -> void:
			going_back = true
			(one["do"] as Callable).call()
			going_back = false
		var enough := one.duplicate()
		enough.say = "Here's half of it. That's all you're getting"
		enough.answer = "Half a job, half the money. Fair's fair."
		out.append(again)
		out.append(enough)
	return out


func pays(share: float) -> float:
	return share * HALF if knows else share


func what_next() -> Dictionary:
	if not going_back or not left_at.is_finite():
		return {}
	if Weather.has_method(&"bring_storm"):
		Weather.call(&"bring_storm", BLOWS_IN, BLOWS_FOR)
	var d := job.offer.duplicate(true)
	d.id = job.jobs.next_id()
	d.second = true
	d.twist = ""
	d.pays = roundi(int(job.offer.pays) * HALF * EXTRA / 5.0) * 5
	d.erase("hint")
	if job.offer.get("kind") != "delivery": # the second half of a parcel is a delivery like the first
		d.kind = "rest"
		d["for"] = job.offer.kind
		d.what = String(rest().what)
		d.called = rest().called
		d.where = [snappedf(left_at.x, 0.1), snappedf(left_at.z, 0.1)]
		d.title = String(rest().called).capitalize()
	d.says = "The other half. Before the weather gets here, if you can."
	return d


func pack() -> Dictionary:
	return {"knows": knows or _until >= 0.0, "left_at": [left_at.x, left_at.z] if left_at.is_finite() else []}


func unpack(d: Dictionary) -> void:
	knows = Saves.yes(d, "knows")
	if knows:
		_leave_it()
