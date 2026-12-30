extends Job
## Survey: a place that is blank on Pip's chart. Take a drawing block out there, find somewhere to stand from which you can see
## three things that nobody will miss, and draw what is really there. The drawing stays in the log book, and Pip gets the block.

const READY := true

## For each place the three things that have to be in the picture: what they are called, and a marked spot or a point measured
## from the middle of the place. Then how near and how far off you can draw it from, in metres.
const PLACES: Dictionary[StringName, Dictionary] = {
	&"light": {"marks": [["the lamp room", "Lens"], ["the mast", "Mast", 7.0], ["the keeper's roof", "Ridge"]], "near": 14.0, "far": 95.0},
	&"pump": {"marks": [["the tank", "Tank"], ["the end of the crane", Vector3(7.4, 9.4, -3.2)], ["the landing", "Landing"]], "near": 13.0, "far": 85.0},
	&"arch": {"marks": [["the tall leg", Vector3(-15.0, 12.0, 4.5)], ["the middle of the span", Vector3(2.0, 14.6, 3.4)], ["the lone stack", Vector3(20.8, 5.5, 5.0)]], "near": 24.0, "far": 130.0},
	&"vanishing": {"marks": [["the stump of the mast", "Rag"], ["the bow of the wreck", "Stem"], ["the last of her ribs", "Stern"]], "near": 9.0, "far": 70.0},
	&"plane": {"marks": [["the tail fin", "FinTip"], ["the left wing of the tail", "TailLeft"], ["the right wing of the tail", "TailRight"]], "near": 5.0, "far": 34.0},
}
const TITLES := {
	&"light": ["Draw the drowned light", "I've got a red blob on my chart where the light should be. Go and look, and draw me what you see. Three things in the picture, or it's no use to anybody."],
	&"pump": ["Draw the pump platform", "Everybody drinks from it and nobody can say what it looks like. Draw it. Take the block from the drop-off, and bring it back dry."],
	&"arch": ["Draw the arch", "Some say a raft fits through it. Some say it fell down. I want a drawing, with the lone stack in it, so I know which side you stood."],
	&"vanishing": ["Draw the sand that comes and goes", "There is a bank north of the arch that isn't always there. Catch it with the tide out, round eleven, and draw it."],
	&"plane": ["Draw the tail of the plane", "There's an orange tail sticking out of the sea south of the light. I want to know how it stands. All three wings of the tail, please."],
}

var goods: Array[Node3D] = []
var where := &"light"
var drawn := false

var _made := false
var _without := 0.0


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, from: Jobs) -> void:
	var some: Array[StringName] = PLACES.keys()
	var sketches := Sketches.of(from)
	if str(d.get("twist", "")) == "night": # the sand only lies bare for a part of it
		some.erase(&"vanishing")
	var new: Array[StringName] = some.filter(func(id: StringName) -> bool: return sketches == null or not sketches.has(id))
	describe(d, (new if not new.is_empty() else some)[luck.randi() % (new.size() if not new.is_empty() else some.size())], luck)


static func describe(d: Dictionary, place: StringName, _luck: RandomNumberGenerator) -> void:
	d.what = String(place)
	d.where = String(place)
	d.title = TITLES[place][0]
	d.says = TITLES[place][1]
	if str(d.get("twist", "")) == "wrong": # in words that would fit any place, because the note names another
		d.title = "Draw %s" % JobNote.the(place)
		d.says = "My chart has a hole in it at %s. Go and look, and draw me what you see. Three things in the picture, or it's no use to anybody." % JobNote.the(place)


func begin() -> void:
	where = StringName(str(offer.get("what", "light")))
	if not PLACES.has(where):
		where = &"light"


func _look_after(block: SketchBlock) -> void:
	block.id = where
	block.near = PLACES[where].near
	block.far = PLACES[where].far
	block.marks.clear()
	for one: Array in PLACES[where].marks:
		block.marks.append({"called": one[0], "at": _finder(one)})
	block.allows = _may_start
	if not block.drawn_up.is_connected(_on_drawn):
		block.drawn_up.connect(_on_drawn)
	goods.assign([block])


func _finder(one: Array) -> Callable:
	var sites := Sites.of(self)
	if one[1] is Vector3:
		return func() -> Vector3: return sites.place(where).to_global(one[1])
	var up: float = one[2] if one.size() > 2 else 0.0
	return func() -> Vector3: return sites.spot(where, one[1]).translated_local(Vector3.UP * up).origin


func _is_under() -> bool:
	return where == &"vanishing" and not SiteTide.is_bare(Weather.hour)


func _is_too_dark() -> bool:
	return Weather.is_night() and Weather.daylight < 0.12 and str(offer.get("twist", "")) != "night"


## By eight the sun is up and the sand lies bare, so a bunk wakes you then.
func wake_at() -> float:
	return 8.0 if where == &"vanishing" and step != &"back" and (_is_under() or _is_too_dark()) else -1.0


func _may_start(who: Player) -> String:
	if _is_under():
		return "Nothing to draw while it's under water. The tide is out round eleven, twice a day"
	if _is_too_dark():
		return "Too dark to see what you draw"
	return twist.why_not() if twist and not twist.allows(who) else ""


func _put_out() -> void:
	_made = true
	_without = 0.0
	var at := jobs.spot(&"DropOff")
	if not at.origin.is_finite():
		at = Transform3D(Basis.IDENTITY, pays_at())
	_look_after(Loose.of(self).drop(&"sketch_block", at.translated(Vector3.UP * 0.4), Vector3.ZERO, {"wanted_by": int(offer.id)}) as SketchBlock)
	jobs.changed()


func tick(delta: float) -> void:
	goods = goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion())
	if goods.is_empty():
		var block := SketchBlock.for_note(self, int(offer.id))
		if block:
			_look_after(block)
			return
		_without += delta
		if not _made or _without > 1.0:
			if _made:
				tell_all("The sea has your drawing block. Pip left another at the drop-off")
				drawn = false
				if step == &"back":
					step_to(&"out")
			_put_out()
		return
	_without = 0.0
	if step == &"out" and is_there:
		step_to(&"work")


func _on_drawn(who: Player) -> void:
	if drawn:
		return
	drawn = true
	var block := goods[0] as SketchBlock
	Sketches.of(self).add(where, block.picture())
	var chart := get_tree().get_first_node_in_group(&"chart")
	if chart and chart.has_method(&"learn"):
		chart.call(&"learn", where)
	who.say("That's a good likeness. It is in your log book as well", 4.0)
	has_got()
	step_to(&"back")


func mark() -> Vector3:
	if step == &"back":
		return pays_at()
	var block := goods[0] as SketchBlock if not goods.is_empty() and is_instance_valid(goods[0]) else null
	if block == null:
		return jobs.spot(&"DropOff").origin
	return site if block.state == Carried.State.HELD or block.aboard else block.global_position


func words(who: Player) -> String:
	if step == &"back":
		return "Take the drawing to %s" % JobNote.name_of(StringName(offer.from))
	var block := goods[0] as SketchBlock if not goods.is_empty() and is_instance_valid(goods[0]) else null
	if block == null or block.state == Carried.State.LOOSE and block.global_position.distance_to(jobs.spot(&"DropOff").origin) < 12.0:
		return "Fetch the drawing block\nIt lies at the drop-off on the dock"
	if block.state == Carried.State.LOOSE:
		return "Pick up the drawing block\nThe mark shows where it is"
	if who.global_position.distance_to(site) > PLACES[where].far + 15.0:
		return "Sail to %s" % _the(where)
	if _is_under():
		return "Wait for the tide\nThe sand lies bare round eleven in the morning. A bunk passes the time"
	if _is_too_dark():
		return "Wait for the light\nNobody can draw this in the dark. A bunk passes the time"
	var three: Array = PLACES[where].marks
	return "Draw what is there\n%s, %s and %s, all in one picture" % [String(three[0][0]).left(1).to_upper() + String(three[0][0]).substr(1), three[1][0], three[2][0]]


static func _the(place: StringName) -> String:
	var called := String(Places.ALL[place].name)
	return called.left(1).to_lower() + called.substr(1)


func hands_over() -> String:
	return "Here is %s, as it really is" % _the(where)


func clear_up() -> void:
	var block := SketchBlock.for_note(self, int(offer.id))
	if block:
		if block.holder:
			block.holder.hand_over()
		block.queue_free()


func pack() -> Dictionary:
	return {"made": _made, "drawn": drawn}


func unpack(d: Dictionary) -> void:
	_made = Saves.yes(d, "made")
	drawn = Saves.yes(d, "drawn")
