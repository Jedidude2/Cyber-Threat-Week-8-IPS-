extends Job
## Delivery: fetch something from the dock, take it to a place at sea in one piece, and come back to be paid. There is nothing extra
## in it, but the most money. What you get follows how it looks when it is handed over.

const READY := true
const SEND := 0.35 ## of the pay for a box of bits
const PLACES: Array[StringName] = [&"light", &"pump", &"arch", &"rocks", &"sandbar", &"wreck"]

## What wants taking, and what the note says about it. "to" is who waits for it, if it is not just anybody.
const WHAT: Dictionary[StringName, Dictionary] = {
	&"cups": {"title": "Tea cups for %s", "says": "Two dozen good cups, going to %s. They were my mum's. Walk, don't run."},
	&"stew": {"title": "Hot stew for %s", "says": "They haven't had a hot meal at %s in a week. Keep the lid on and don't slosh it."},
	&"lamps": {"title": "Lamp glass for %s", "says": "Glass for the lamps at %s. If it rattles, it's too late."},
	&"battery": {"title": "A battery for %s", "says": "Big one, for %s. Weighs what I weigh. Bring a friend."},
}

var goods: Array[Node3D] = []
var landing: Landing = null
var keeper: Keeper ## whoever waits for it there
var share := 1.0

var _made := false # the goods have been put out
var _without := 0.0 # seconds that they have been nowhere to be found
var _said := false


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	var what: StringName = WHAT.keys()[luck.randi() % WHAT.size()]
	var place := PLACES[luck.randi() % PLACES.size()]
	d.what = String(what)
	d.where = String(place)
	d.turn = snappedf(luck.randf_range(-0.7, 0.7), 0.01)
	d.title = String(WHAT[what].title) % JobNote.the(place)
	d.says = String(WHAT[what].says) % JobNote.the(place)


func begin() -> void:
	var stand := Landing.beside(StringName(str(offer.get("where", "rocks"))), Saves.number(offer, "turn", 0.0, -2.0, 2.0))
	site = stand.origin
	landing = (load("res://scenes/jobs/landing.tscn") as PackedScene).instantiate()
	add_child(landing)
	landing.global_transform = stand
	landing.reset_physics_interpolation()
	keeper = (load("res://scenes/jobs/keeper.tscn") as PackedScene).instantiate()
	keeper.position = Vector3(0.95, Landing.DECK, 0.9)
	landing.add_child(keeper)
	keeper.be(int(offer.get("seed", 0)))
	keeper.comes = func() -> bool: return not goods.is_empty() and is_instance_valid(goods[0]) and goods[0].global_position.distance_to(site) < 40.0


func tick(delta: float) -> void:
	keeper.visible = step == &"back" or twist == null or twist.allows(nearest(site)) # asleep by day, if it is one of those
	goods.assign(goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion()))
	if goods.is_empty() and step != &"back":
		goods.assign(Cargo.for_note(self, int(offer.id)))
		_without += delta
		if goods.is_empty() and (not _made or _without > 1.0):
			if _made:
				tell_all("The sea has your %s. There is another at the drop-off" % String(offer.get("what", "crate")))
			_put_out()
		return
	_without = 0.0
	if goods.is_empty() or step == &"back":
		return
	var it := goods[0] as Cargo
	if it.state == Carried.State.HELD and not has_it:
		has_got()
		jobs.changed()
	if landing.open and landing.lies_here(it) and (twist == null or twist.allows(nearest(it.global_position))):
		hand_in(it)
	elif step == &"out" and is_there:
		step_to(&"work")


## Puts the thing out on the dock.
func _put_out() -> void:
	_made = true
	_without = 0.0
	var at := drop_off()
	var it := Loose.of(self).drop(StringName("cargo_" + String(offer.get("what", "cups"))), at.translated(Vector3.UP * 0.5), Vector3.ZERO, {"wanted_by": int(offer.id)}) as Cargo
	it.stand_at(at)
	goods.assign([it])
	jobs.changed()


func drop_off() -> Transform3D:
	return jobs.spot(&"DropOff")


## It stands where it should. Somebody takes it in, and you get a slip for it.
func hand_in(it: Cargo) -> void:
	share = lerpf(SEND, 1.0, it.condition)
	goods.clear()
	keeper.take(it)
	WorldSounds.play_at(&"ship_bell", landing.global_position + Vector3.UP * 2.0, -14.0, 1.4)
	tell_all("Delivered, %s" % it.how_it_is())
	step_to(&"back")


func mark() -> Vector3:
	if step == &"back":
		return pays_at()
	if goods.is_empty():
		return drop_off().origin
	var it := goods[0] as Cargo
	if it.state == Carried.State.HELD or (it.aboard and how_far(it.global_position) < 25.0):
		return site
	return it.global_position


func words(who: Player) -> String:
	if step == &"back":
		return "Go back to %s and be paid" % JobNote.name_of(StringName(offer.from))
	var place := JobNote.the(StringName(str(offer.where)))
	if goods.is_empty():
		return "Fetch the goods from the drop-off"
	var it := goods[0] as Cargo
	var how := "It is %s" % it.how_it_is() if it.fragile else ("Two can carry it faster" if it.heavy else "")
	if not has_it:
		return "Fetch the %s\nIt stands at the drop-off on the dock" % it.title
	if it.state != Carried.State.HELD and it.aboard == null:
		return "Pick up the %s\nThe mark shows where it is" % it.title
	if who.global_position.distance_to(site) < 30.0:
		return "Put the %s down on the landing\n%s" % [it.title, how]
	if it.aboard == null:
		return "Put the %s on your raft\n%s" % [it.title, how]
	return "Take the %s to %s\n%s" % [it.title, place, how]


func hands_over() -> String:
	return "Your parcel got there. Here is the slip"


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step == &"back" and resident == StringName(offer.get("from", "")):
		return [{"say": hands_over(), "do": func() -> void: jobs.finish(who, share), "first": true}]
	return []


func clear_up() -> void:
	for g in Cargo.for_note(self, int(offer.id)):
		if g.holder:
			g.holder.hand_over()
		g.queue_free()


func pack() -> Dictionary:
	return {"made": _made, "share": snappedf(share, 0.001)}


func unpack(d: Dictionary) -> void:
	_made = Saves.yes(d, "made")
	keeper.waits = step != &"back"
	share = Saves.number(d, "share", 1.0, 0.0, 2.0)
