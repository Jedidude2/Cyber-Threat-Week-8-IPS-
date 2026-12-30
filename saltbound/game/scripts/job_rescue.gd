extends Job
## Rescue: somebody is adrift near a mark on your chart. Flares show the way. They get weaker, and a drink or something to eat buys
## time. Help them aboard, bring them to the town, and they stay there. Take too long and another boat gets to them first.

const READY := true
const SPOTS: Array[Vector2] = [Vector2(98, -300), Vector2(4, -396), Vector2(206, -278), Vector2(330, -250), Vector2(92, -210)]
const LASTS := 600.0 ## seconds from well to the end of their strength
const ABOARD := 0.12 ## of that rate once they sit on your raft
const DRIFTED := Vector2(38.0, 62.0) ## metres from where they were last seen
const WELL := Vector2(0.9, 1.12) ## of the pay: for somebody half dead, and for somebody well looked after
const FLOATS: Dictionary[String, String] = {"dinghy": "float_dinghy", "door": "float_door", "upturned": "float_upturned"}

var goods: Array[Node3D] = []
var them: Castaway
var raftlet: AdriftBoat ## what they float on
var found := false ## somebody has seen a flare or the person
var ashore := false

var _until_flare := 7.0
var _until_look := 0.0


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	var all := Castaway.PEOPLE.keys()
	var id: StringName = all[luck.randi() % all.size()]
	var at := SPOTS[luck.randi() % SPOTS.size()]
	var off := Vector2.from_angle(luck.randf_range(-PI, PI)) * luck.randf_range(DRIFTED.x, DRIFTED.y)
	d.person = String(id)
	d.where = [at.x, at.y]
	d.off = [roundi(off.x), roundi(off.y)]
	d.title = "Find %s" % Castaway.PEOPLE[id].name
	d.says = String(Castaway.PEOPLE[id].note)


func begin() -> void:
	var at := _two(offer.get("where"), SPOTS[0])
	site = Vector3(at.x, 0.0, at.y)
	var real := at + _two(offer.get("off"), Vector2(40, 0)).limit_length(80.0)
	Leftover.clear(real, 30.0, self)
	var id := StringName(str(offer.get("person", "joss")))
	var who: Dictionary = Castaway.PEOPLE.get(id, Castaway.PEOPLE[&"joss"])
	raftlet = (load("res://scenes/jobs/%s.tscn" % FLOATS[who.float]) as PackedScene).instantiate()
	add_child(raftlet)
	raftlet.put_at(real, real.angle())
	them = (load("res://scenes/jobs/castaway.tscn") as PackedScene).instantiate()
	them.id = id
	them.job = self
	add_child(them)
	them.sit_on(raftlet, (raftlet.get_node("Seat") as Node3D).transform)
	them.came_aboard.connect(_on_aboard)
	them.safe.connect(_on_safe)
	them.had_some.connect(func(_who: Player) -> void: jobs.changed())
	goods.assign([them])


static func _two(from: Variant, or_else: Vector2) -> Vector2:
	if from is Array and from.size() == 2 and (from[0] is float or from[0] is int) and (from[1] is float or from[1] is int):
		return Vector2(from[0], from[1])
	return or_else


func name_of() -> String:
	return them.me().name


func tick(delta: float) -> void:
	if not is_instance_valid(them):
		return
	if them.state != Castaway.State.ADRIFT:
		if not ashore and them.strength > 0.25:
			them.strength = maxf(them.strength - delta / LASTS * ABOARD, 0.25)
		return
	var far := how_far(them.global_position)
	them.strength -= delta / LASTS
	if far < 45.0:
		them.strength = maxf(them.strength, 0.06) # nobody gives up with help in sight
	if step == &"out" and far < HERE:
		found = true
		step_to(&"work")
	_until_flare -= delta
	if _until_flare <= 0.0 and far > 18.0:
		_until_flare = randf_range(26.0, 40.0) * lerpf(1.7, 1.0, smoothstep(0.1, 0.5, them.strength))
		Flare.send(self, them.global_position + Vector3.UP * 1.6)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		if not found:
			_look_out(far)
	if them.strength <= 0.0:
		fail("Another boat got to %s first. All is well, but somebody else is paid" % name_of())


## Does anybody see the flare, or the person?
func _look_out(far: float) -> void:
	var seen := far < 60.0
	for f: Flare in get_tree().get_nodes_in_group(&"flares"):
		for who in world.players:
			seen = seen or (f.is_burning() and who.camera.is_position_in_frustum(f.global_position))
	if seen:
		found = true
		tell_all("A flare! That must be %s" % name_of() if far >= 60.0 else "There is somebody out there")
		jobs.changed()


func _on_aboard(_who: Player) -> void:
	found = true
	has_got()
	step_to(&"back")


func _on_safe() -> void:
	ashore = true
	tell_all("%s is ashore" % name_of())
	jobs.changed()


func share() -> float:
	return lerpf(WELL.x, WELL.y, smoothstep(0.25, 0.85, them.strength)) if is_instance_valid(them) else 1.0


# ---------------------------------------------------------------- what they are told

func mark() -> Vector3:
	if ashore:
		return pays_at()
	if step == &"back":
		var to := jobs.spot(&"Berth").origin
		return to if to.is_finite() else pays_at()
	return them.global_position if found and is_instance_valid(them) else site


func words(who: Player) -> String:
	var it := name_of()
	if ashore:
		return "Go to %s and be paid" % JobNote.name_of(StringName(offer.from))
	if step == &"back":
		return "Bring %s to the town\n%s" % [it, "A drink would do them good" if them.strength < 0.5 else "Tie up at a berth and they step ashore"]
	var how := "Hurry. They can hardly sit up" if them.strength < 0.3 else ("They have been out there too long" if them.strength < 0.6 else "")
	if step == &"work" and who.global_position.distance_to(them.global_position) < HERE:
		return "Bring the raft close and help %s aboard\n%s" % [it, how if how != "" else "Something to drink buys time"]
	if found:
		return "Get to %s\n%s" % [it, how if how != "" else "Bring something to drink if you can"]
	return "Look for %s near the mark\n%s" % [it, how if how != "" else "Now and then a red flare goes up"]


func hands_over() -> String:
	return "%s is ashore and well" % name_of() if them.strength > 0.5 else "%s is ashore, and needs a hot meal" % name_of()


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if ashore and resident == StringName(offer.get("from", "")):
		return [{"say": hands_over(), "do": func() -> void: _be_paid(who), "first": true}]
	return []


func _be_paid(who: Player) -> void:
	var folk := get_tree().get_first_node_in_group(&"residents")
	if folk and folk.has_method(&"move_in"):
		folk.call(&"move_in", them.look())
	jobs.finish(who, share())


func clear_up() -> void:
	for f in get_tree().get_nodes_in_group(&"flares"):
		f.queue_free()
	if is_instance_valid(them) and them.state != Castaway.State.ADRIFT:
		if ashore:
			Leftover.leave(them, world)
		else: # they sit on your raft, and you have given up on them. The next boat that comes by takes them
			them.say_to_all("Never mind. That boat over there is going my way.")
			Leftover.leave(them, world, 0.0, 12.0)
	if is_instance_valid(raftlet):
		if is_instance_valid(them) and them.state == Castaway.State.ADRIFT: # whoever has come for them takes both
			them.reparent(raftlet)
		Leftover.leave(raftlet, world)


func pack() -> Dictionary:
	return {"them": them.pack(), "float": raftlet.pack() if is_instance_valid(raftlet) else {}, "found": found, "ashore": ashore} if is_instance_valid(them) else {}


func unpack(d: Dictionary) -> void:
	raftlet.unpack(Saves.part(d, "float"))
	them.unpack(Saves.part(d, "them"))
	found = Saves.yes(d, "found")
	ashore = Saves.yes(d, "ashore") and them.state == Castaway.State.THERE
