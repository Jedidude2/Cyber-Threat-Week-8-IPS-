extends Job
## Towing: a fishing boat with a dead motor is adrift out there. Take the line off its bow, make it fast on your raft and bring it to
## the tow berth. It leaks, more so when you hurry or the sea is rough, and there is a pump aboard. Too much water and it is gone.

const READY := true
const SPOTS: Array[Vector2] = [Vector2(96, -286), Vector2(12, -436), Vector2(196, -262), Vector2(322, -262), Vector2(92, -206)]
const BERTH_REACH := 12.0 ## metres from the berth, and the hands ashore do the rest
const DRIFTS := 18.0 ## seconds without a line until its drogue holds it again
const WET := 0.25 ## of the pay is lost for a boat that comes in full

const BOATS: Array[Dictionary] = [
	{"name": "Marjorie", "says": "Motor's dead. Her crew came in on fish boxes, soaked and swearing. She's still floating, last I heard. Slow and steady, or the sea gets in."},
	{"name": "Second Wind", "says": "Third time this year. Motor's scrap and she leaks like a basket. Put a line on her, keep the pump going, don't rush her."},
	{"name": "Lucky Dip", "says": "Good hull, bad luck. Get a line on her and bring her to the tow berth. If she fills up you've brought me a reef."},
	{"name": "Aunty Bev", "says": "Bev left her adrift and walked off in a huff. The boat didn't do anything wrong. Tow her in, and mind the leak."},
]

var goods: Array[Node3D] = []
var boat: AdriftBoat
var line: TowLine
var in_port := false

var _loose := 0.0 # seconds that nobody has had a line on it
var _sunk := 0.0
var _warned := 0


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	var it: Dictionary = BOATS[luck.randi() % BOATS.size()]
	var at := SPOTS[luck.randi() % SPOTS.size()] + Vector2(luck.randf_range(-9, 9), luck.randf_range(-9, 9)).round()
	d.boat = String(it.name)
	d.where = [at.x, at.y]
	d.turn = snappedf(luck.randf_range(-PI, PI), 0.01)
	d.title = "Tow in the %s" % it.name
	d.says = String(it.says)


func begin() -> void:
	var at := Saves.list(offer, "where")
	site = Vector3(float(at[0]), 0.0, float(at[1])) if at.size() == 2 else Vector3(SPOTS[0].x, 0.0, SPOTS[0].y)
	Leftover.clear(Vector2(site.x, site.z), 30.0, self)
	boat = (load("res://scenes/jobs/workboat.tscn") as PackedScene).instantiate()
	boat.title = name_of()
	(boat.get_node("NameBoard") as Label3D).text = name_of()
	add_child(boat)
	boat.put_at(Vector2(site.x, site.z), Saves.number(offer, "turn", 0.0, -TAU, TAU))
	boat.water = 0.22
	boat.low.connect(_on_low)
	boat.went_down.connect(_on_went_down)
	line = (load("res://scenes/jobs/tow_line.tscn") as PackedScene).instantiate()
	boat.add_child(line)
	line.position = boat.bow
	line.may = func(who: Player) -> String: return "" if twist == null or twist.allows(who) else twist.why_not()
	line.made_fast.connect(_on_made_fast)
	line.let_go.connect(func(_who: Player) -> void: jobs.changed())
	goods.assign([boat])


func name_of() -> String:
	return String(offer.get("boat", "Marjorie"))


func berth() -> Transform3D:
	return jobs.spot(&"TowIn")


func tick(delta: float) -> void:
	if boat == null or not is_instance_valid(boat):
		return
	if boat.going_down:
		_sunk += delta
		if _sunk > 6.0:
			fail("The sea has the %s" % name_of())
		return
	if in_port:
		return
	if step == &"out" and is_there:
		step_to(&"work")
	if line.fast:
		_loose = 0.0
		var to := berth()
		if to.origin.is_finite() and Vector2(boat.global_position.x - to.origin.x, boat.global_position.z - to.origin.z).length() < BERTH_REACH:
			_bring_in(to)
	elif not boat.anchored:
		_loose += delta
		if _loose > DRIFTS:
			boat.hold_here()


func _on_made_fast(_who: Player) -> void:
	has_got()
	if step != &"back":
		step_to(&"back")
		tell_all("Now pull away gently until the line is tight", 5.0)
	else:
		jobs.changed()


## Somebody ashore has caught it. The line comes off, and it is warped in to where it belongs.
func _bring_in(to: Transform3D) -> void:
	in_port = true
	line.slip()
	line.may = func(_who: Player) -> String: return "It is tied up"
	boat.lie_in(Vector2(to.origin.x, to.origin.z), to.basis.get_euler().y)
	WorldSounds.play_at(&"ship_bell", to.origin + Vector3.UP * 2.0, -10.0, 1.2)
	tell_all("The %s is in. Tug has the line" % name_of() if boat.water < 0.6 else "The %s is in, and half the sea with it" % name_of())
	jobs.changed()


func _on_low(how: int) -> void:
	if how <= _warned or in_port:
		return
	_warned = how
	for who in world.players:
		if who.ship == boat or line.fast:
			who.say("The %s is half full. Stop and pump" % name_of() if how == 1 else "The %s is going under. Pump!" % name_of(), 4.0)


func _on_went_down() -> void:
	line.slip()
	tell_all("The %s is going down" % name_of())
	jobs.changed()


## Between 1 for a dry boat and a bit less for a wet one.
func share() -> float:
	return 1.0 - WET * smoothstep(0.45, 0.95, boat.water) if is_instance_valid(boat) else 1.0


# ---------------------------------------------------------------- what they are told

func mark() -> Vector3:
	if in_port:
		return pays_at()
	if boat == null:
		return site
	if line.fast:
		var to := berth().origin
		return to if to.is_finite() else pays_at()
	return boat.global_position


func words(who: Player) -> String:
	var it := name_of()
	if in_port:
		return "Go to %s and be paid" % JobNote.name_of(StringName(offer.from))
	if boat.going_down:
		return "The %s is going down" % it
	var button := who.controls.button_name(&"interact")
	if line.fast:
		if boat.water > 0.5:
			if who.ship == boat:
				return "Pump the water out\nPress [%s] at the pump each time the handle comes up" % button
			return "Stop, and pump out the %s\nThe pump stands at the back of it" % it
		return "Tow the %s to the town\nEasy does it. If you hurry, the sea comes in" % it
	if is_instance_valid(line.end) and line.end.state == Carried.State.HELD:
		if line.end.holder == who:
			return "Make the line fast on your raft\nStand near its edge and press [%s]" % button
		return "Bring the raft up to the %s\nThe line is only %d metres long" % [it, roundi(TowLine.LONG)]
	if has_it:
		return "Take the line again\nIt hangs on the bow of the %s" % it
	if how_far(boat.global_position) < HERE:
		return "Take the line off the bow of the %s\nThen make it fast on your raft" % it
	return "Find the %s\nA fishing boat with a dead motor, adrift" % it


func hands_over() -> String:
	return "The %s is at your tow berth" % name_of()


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if in_port and resident == StringName(offer.get("from", "")):
		return [{"say": hands_over(), "do": func() -> void: jobs.finish(who, share()), "first": true}]
	return []


func clear_up() -> void:
	if is_instance_valid(line):
		line.queue_free()
	if is_instance_valid(boat):
		if boat.gone:
			boat.queue_free()
		else:
			if not in_port and not boat.going_down:
				boat.hold_here()
			Leftover.leave(boat, world)


func pack() -> Dictionary:
	return {"boat": boat.pack(), "line": line.pack(), "in_port": in_port} if is_instance_valid(boat) else {}


func unpack(d: Dictionary) -> void:
	boat.unpack(Saves.part(d, "boat"))
	in_port = Saves.yes(d, "in_port")
	_warned = 2 if boat.water > 0.75 else (1 if boat.water > 0.5 else 0)
	if in_port:
		var to := berth()
		if to.origin.is_finite():
			boat.lie_in(Vector2(to.origin.x, to.origin.z), to.basis.get_euler().y)
		line.may = func(_who: Player) -> String: return "It is tied up"
	else:
		line.unpack(Saves.part(d, "line"))
