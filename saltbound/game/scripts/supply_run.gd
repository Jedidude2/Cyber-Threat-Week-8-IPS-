class_name SupplyRun
extends Node3D
## The supply run. It never hangs on the board: Ines Marrow asks for it once she sees you on her bridge. The town's water filter is
## failing, and the spare lies in the hold of a supply barge that is adrift in a storm between the drowned light and the sunken plane.
## Get aboard, undo it, get it onto your raft, tie it down and bring it home. On the way a voice on the radio offers money for it.
## Whatever you do with it, the town shows it afterwards, see town_water.gd.
##
## jobs.gd asks this what to do and where to go while no job is on (Jobs.errand).

signal changed
signal called ## the voice on the radio has made its offer

enum Step { NONE, OUT, LOADED, DELIVERED, SOLD }

const KEPT_AS := "supply_run"
const BARGE_AT := Vector2(197, -266)
const BARGE_TURN := -2.64 ## her low side is turned to the wind, so that a raft beside her is pressed against her and not blown away
const IN_THE_HOLD := Vector3(0.35, 0.05, -0.55) ## where the filter stands, on the barge
const BUYER_AT := Vector2(352, -238) ## where the voice on the radio waits
const PAYS := 600
const STORM_FROM := 215.0 ## metres from the barge. Nearer than this the storm comes up
const STORM_IN := 70.0
const STORM_MOST := 900.0 ## seconds. After that it blows itself out, whatever they do
const NEAR := 24.0 ## metres: how close the raft has to be to the buyer's boat
const CALLS_FROM := 48.0 ## metres from the barge until the radio speaks
const NAMES := 24 ## letters

const ASKS: Array[String] = [
	"Our water filter is dying. It has eleven days in it, by my count, and I'm generous with days.",
	"The spare was coming on a supply barge. Her tow line broke last night. She's adrift between the drowned light and the sunken plane, nobody aboard, and there's a storm going the same way.",
	"I can't order anyone out in that. I can only stand here and look at you."]
const GOES: Array[String] = [
	"It's strapped down in her hold. It's heavy, and it floats, which is more than I can say for most heavy things.",
	"Drop your anchor beside her, or you'll come up on deck and find your raft has gone home without you. Take rope, and tie the filter down.",
	"And take this radio. It doesn't reach far, so I won't be able to worry at you."]
const THANKS: Array[String] = [
	"You have it. You have it tied down, even.",
	"I had a short speech ready for if you didn't come back. I'm going to put it in a drawer and not look at it.",
	"The end berth in the row is yours. For good. Nobody touches a raft that lies there. And this is the harbour medal. There's one of them. It's for a cabinet, not a pocket.",
	"There'll be a board over the berth. What is she called?"]
const PAID: Array[String] = [
	"Six hundred. That's what he gave you for it. I notice that.",
	"There's a trader who can have another here by morning. I'll tell them who paid for it.",
	"The end berth in the row is yours, then. There'll be a board over it. What is she called?"]
const CALL: Array[String] = [
	"...the raft with the big blue thing on deck. You hear me? Don't look round. You won't see me.",
	"That filter. Six hundred dollars, in your hand, and nobody asks where it went.",
	"I'm lying east of the sunken plane, one lamp up. Come alongside and call over. Or take it home and get your hand shaken. Out."]

var step := Step.NONE
var asked := false ## she has told them about it
var offered := false ## the radio has spoken
var storm_left := STORM_MOST
var barge: AdriftBoat = null
var filter: WaterFilter = null
var buyer: RadioBoat = null

var _until_look := 0.0
var _until_blow := 0.0
var _loaded_for := 0.0
var _gone_for := 0.0 # seconds that the filter has been nowhere
var _sank := false # the barge has gone down
var _sure := {} # who has asked the buyer once, and how long that still counts

@onready var world: World = get_parent()


static func of(node: Node) -> SupplyRun:
	return node.get_tree().get_first_node_in_group(&"supply_run") as SupplyRun


func _enter_tree() -> void:
	for group: StringName in [&"supply_run", &"kept", &"talkers", &"wants_no_storm"]:
		add_to_group(group)


## Is it on just now?
func is_on() -> bool:
	return step == Step.OUT or step == Step.LOADED


## It brings a storm of its own.
func wants_no_storm() -> bool:
	return is_on()


func _changed() -> void:
	var jobs := Jobs.of(self)
	jobs.errand = self if is_on() else null
	jobs.moved_on.emit(jobs.current)
	changed.emit()
	world.saves.soon()


func _tell(text: String, seconds := 5.0) -> void:
	for who in world.players:
		who.say(text, seconds)


# ---------------------------------------------------------------- the barge and what is in it

func start() -> void:
	step = Step.OUT
	offered = false
	storm_left = STORM_MOST
	_put_out_barge()
	_put_in_filter()
	_changed()


func _put_out_barge() -> void:
	_sank = false
	barge = (load("res://scenes/jobs/barge.tscn") as PackedScene).instantiate()
	add_child(barge)
	barge.put_at(BARGE_AT, BARGE_TURN)
	barge.hold_here()
	Sea.lee(BARGE_AT, 15.0, 50.0, 0.5)


func _put_in_filter(many := 2) -> void:
	filter = Loose.of(self).drop(&"cargo_filter", barge.global_transform) as WaterFilter
	filter.global_transform = barge.global_transform * Transform3D(Basis(Vector3.UP, 0.12), IN_THE_HOLD + Vector3.UP * (filter.size.y * 0.5 + 0.005))
	filter.settle_on(barge)
	filter.strap_down(many)


func _clear() -> void:
	if is_instance_valid(filter):
		if filter.holder:
			filter.holder.hand_over()
		filter.queue_free()
	if is_instance_valid(barge):
		barge.queue_free()
	if is_instance_valid(buyer):
		buyer.queue_free()
	filter = null
	barge = null
	buyer = null
	Sea.no_lee()


func _is_aboard_raft() -> bool:
	return is_instance_valid(filter) and filter.aboard == world.ship


func _nearest_to(at: Vector2) -> float:
	var least := INF
	for who in world.players:
		least = minf(least, Vector2(who.global_position.x, who.global_position.z).distance_to(at))
	return least


func _process(delta: float) -> void:
	for who: Variant in _sure.keys():
		_sure[who] -= delta
		if _sure[who] <= 0.0:
			_sure.erase(who)
	if not is_on():
		return
	_blow(delta)
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 0.25
	if not is_instance_valid(filter):
		_gone_for += 0.25
		if _gone_for > 1.0:
			_find_it_again()
		return
	_gone_for = 0.0
	if step == Step.OUT and _is_aboard_raft():
		step = Step.LOADED
		_loaded_for = 0.0
		_changed()
	if step == Step.LOADED:
		_on_the_way(0.25)


## It should never get lost. If it did all the same, there is another in the barge, or it comes up by the raft.
func _find_it_again() -> void:
	_gone_for = 0.0
	if is_instance_valid(barge) and not barge.going_down:
		_put_in_filter(0)
		_tell("The filter has got away from you. There is a second one in the barge's hold")
		return
	var at := world.ship.to_global(Vector3(world.ship.deck.half.x + 5.0, 0.0, 0.0))
	filter = Loose.of(self).drop(&"cargo_filter", Transform3D(Basis.IDENTITY, Vector3(at.x, Sea.height_at(at.x, at.z), at.z))) as WaterFilter
	_tell("The filter has come up again beside the raft. Fetch it with the hook")


## The storm comes up when they get near her, stays with them until they are home, and gives up in the end.
func _blow(delta: float) -> void:
	if Weather.storm > 0.3:
		storm_left -= delta
	_until_blow -= delta
	if _until_blow > 0.0 or storm_left <= 0.0:
		return
	_until_blow = 5.0
	var near := _nearest_to(BARGE_AT) < STORM_FROM
	var town := Places.ALL[&"town"].at as Vector2
	if Weather.storm_in == INF:
		if near or step == Step.LOADED:
			Weather.bring_storm(STORM_IN, minf(150.0, storm_left), town - BARGE_AT)
	elif Weather.storm > 0.3 and (near or step == Step.LOADED):
		Weather.bring_storm(0.0, minf(60.0, storm_left))


## Once it is on the raft: the barge goes down behind them, and the radio speaks.
func _on_the_way(delta: float) -> void:
	_loaded_for += delta
	var from_barge := _nearest_to(BARGE_AT)
	if not offered and _is_aboard_raft() and (from_barge > CALLS_FROM or _loaded_for > 60.0) and from_barge > 20.0:
		offered = true
		for who in world.players:
			if Radio.of(who):
				Radio.of(who).hear(CALL)
		_put_out_buyer()
		called.emit()
		_changed()
	if is_instance_valid(barge) and not _sank and from_barge > 62.0 and not barge.going_down and filter.aboard != barge:
		_sank = true
		barge.sink()
		barge.has_gone.connect(func() -> void:
			if is_instance_valid(barge):
				barge.queue_free()
			barge = null
			Sea.no_lee())
		_tell("Behind you the barge goes down", 4.0)


func _put_out_buyer() -> void:
	if is_instance_valid(buyer):
		return
	buyer = (load("res://scenes/jobs/radio_boat.tscn") as PackedScene).instantiate()
	buyer.run = self
	buyer.position = Vector3(BUYER_AT.x, 0.0, BUYER_AT.y)
	add_child(buyer)


# ---------------------------------------------------------------- what to do now

## For the compass and the chart. INF for nowhere.
func mark() -> Vector3:
	if not is_on():
		return Vector3.INF
	if not is_instance_valid(filter):
		return Vector3(BARGE_AT.x, 0.0, BARGE_AT.y)
	if _is_aboard_raft() or (filter.holder and filter.holder.ship == world.ship):
		return Jobs.of(self).place_of(&"marrow")
	if filter.state == Carried.State.HELD:
		return world.ship.global_position
	return filter.global_position


## The other way out of it, once there is one: where the voice on the radio waits.
func other_mark() -> Vector3:
	return buyer.global_position if step == Step.LOADED and is_instance_valid(buyer) and not buyer.leaving else Vector3.INF


func words(who: Player) -> String:
	if not is_on() or not is_instance_valid(filter):
		return ""
	var use_it := who.controls.button_name(&"interact")
	if filter.state == Carried.State.HELD:
		var mine := filter.holder == who or filter.helper == who
		if who.ship == world.ship:
			return "Put the filter down on the raft\nThen tie it down with a rope"
		return "Get the filter onto your raft\n%s" % ("If it goes in the water it floats, and the hook can fetch it" if mine else "Look at it and press [%s] to take the other end" % use_it)
	if _is_aboard_raft():
		if not filter.lashed:
			return "Tie the filter down\nHold [%s] on it. It takes one rope" % use_it
		if is_in_town():
			return "Tell Ines Marrow that you have it\nShe is up on the bridge of the ship"
		return "Take the filter to Ines Marrow\n%s" % ("Or sell it. The coin on the compass is the voice on the radio" if offered else StormDeck.advice(who))
	if filter.aboard == barge and is_instance_valid(barge):
		if who.ship == barge:
			if filter.straps > 0:
				var below := barge.to_local(who.global_position).y < 0.9
				return "Undo the two straps on the filter" if below else "Find a way into the hold\nThe cover near the stern has been thrown aside"
			return "Get the filter onto your raft\nIt is heavy. Two can carry it faster"
		if Vector2(who.global_position.x - BARGE_AT.x, who.global_position.z - BARGE_AT.y).length() > 60.0:
			return "Sail to the supply barge\nShe is adrift between the drowned light and the sunken plane"
		if who.ship == world.ship and not world.ship.anchored:
			return "Come alongside the barge and drop your anchor\nHer right side lies low, and there is a ramp at the stern"
		return "Get aboard the barge\nJump across where she lies low, or swim to the ramp at the stern"
	if filter.aboard is AdriftBoat:
		return "Get the filter onto your raft"
	return "The filter is in the water\nPull it in with the hook, or swim to it"


func is_in_town() -> bool:
	if not is_instance_valid(filter):
		return false
	var place := get_tree().get_first_node_in_group(&"town_place")
	if place and place.has_method(&"how_far"):
		return place.call(&"how_far", filter.global_position) < 26.0
	return Places.far_from(&"town", filter.global_position.x, filter.global_position.z) < 130.0


# ---------------------------------------------------------------- Ines Marrow

func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	var town := Town.of(self)
	if resident != &"marrow" or town == null:
		return []
	match step:
		Step.NONE:
			if not town.bridge_is_open():
				return []
			if not asked:
				return [{"say": "You look worried", "first": true, "do": func() -> Array:
					asked = true
					world.saves.soon()
					return ASKS}]
			if Jobs.of(self).current:
				return [{"say": "About that filter", "answer": "One thing at a time. Finish the job you have. The filter has days in it. I've counted them."}]
			return [{"say": "We'll get your filter", "first": true, "do": func() -> Array:
				start()
				return GOES}]
		Step.OUT:
			return [{"say": "Where was that barge?", "first": true, "answer": "Between the light and the plane. Look for something big that isn't where it should be."}]
		Step.LOADED:
			if is_in_town():
				return [{"say": "We have your filter", "first": true, "do": func() -> Array:
					deliver()
					return THANKS}]
			if offered:
				return [{"say": "Somebody on the radio wants to buy it", "first": true, "answer": "Six hundred dollars. I know. He tried to sell me my own bell once. I can't match it. I have thanks, and a place to tie up."}]
		Step.DELIVERED:
			var them := _marrow()
			var names := func() -> void: NamePage.open_for(who, them, self)
			if town.ship_name == "":
				return [{"say": "She's called...", "first": true, "do": names}]
			return [{"say": "We want another name on the board", "do": names}]
		Step.SOLD:
			if town.sold_out:
				return [{"say": "About the filter", "answer": "I hear it fetched six hundred. We're paying two dollars a cup down here. You'll excuse me if I do the sum out loud."}]
			return [{"say": "We want to pay for a new filter. $%d" % PAYS, "first": true, "do": func() -> Array:
				if not Crew.of(self).spend(PAYS):
					return ["It costs six hundred. I'd rather you had it than said it."]
				step = Step.DELIVERED
				town.give_berth()
				_changed()
				return PAID}]
	return []


func _marrow() -> Node3D:
	var folk := Residents.of(self)
	return folk.resident(&"marrow") if folk else null


## The filter is where it belongs, and so are they.
func deliver() -> void:
	if step != Step.LOADED:
		return
	step = Step.DELIVERED
	_clear()
	Weather.end_storm()
	Town.of(self).give_berth()
	WorldSounds.play_at(&"ship_bell", Jobs.of(self).place_of(&"marrow") + Vector3.UP, -8.0, 1.0)
	_tell("Your own berth, and the harbour medal for your cabinet", 6.0)
	_changed()


func name_her(called: String) -> void:
	var town := Town.of(self)
	town.ship_name = called.strip_edges().left(NAMES)
	WorldSounds.play_at(&"thatch", _marrow().global_position + Vector3.UP if _marrow() else global_position, -12.0, 1.2)
	_changed()


# ---------------------------------------------------------------- the voice on the radio

## Somebody calls over to the boat with the lamp. The first time they are asked whether they mean it.
func call_over(who: Player) -> void:
	if step != Step.LOADED or not is_instance_valid(filter) or not is_instance_valid(buyer):
		return
	if not _is_aboard_raft() or filter.global_position.distance_to(buyer.global_position) > NEAR:
		who.say("\"That's not it. Bring the filter alongside, on your raft. I'm not swimming for it\"", 5.0)
	elif not _sure.has(who):
		_sure[who] = 14.0
		who.say("\"Six hundred, as I said. Once it's over here it's mine. Call again, and we have a deal\"", 6.0)
	else:
		sell()


func sell() -> void:
	step = Step.SOLD
	var jobs := Jobs.of(self)
	if jobs.current and jobs.current.offer.get("from") == "marrow": # nobody can go up to her any more, so nobody could be paid
		jobs.fail("Ines Marrow has given it to somebody else")
	for note in jobs.offers:
		if note.get("from") == "marrow":
			note.from = "nan"
	Crew.of(self).earn(PAYS)
	Town.of(self).betray()
	var it := filter
	filter = null
	if it.holder:
		it.holder.hand_over()
	it.leave_ship()
	it.set_physics_process(false)
	it.collision_layer = 0
	it.collision_mask = 0
	it.freeze = true
	var from := it.global_transform
	var boat := buyer
	var over := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	over.tween_method(func(t: float) -> void: # across on a rope, in one swing
		var to := boat.global_transform * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.62, -0.75)) if is_instance_valid(boat) else from
		var at := from.origin.lerp(to.origin, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(t * PI) * 1.5
		it.global_transform = Transform3D(from.basis.orthonormalized().slerp(to.basis.orthonormalized(), t), at), 0.0, 1.0, 2.2)
	over.tween_callback(func() -> void:
		if is_instance_valid(boat):
			it.reparent(boat)
			boat.leave()
		else:
			it.queue_free())
	WorldSounds.play_at(&"coins_bag" if WorldSounds.versions(&"coins_bag") else &"coins", world.ship.global_position + Vector3.UP, -8.0)
	_tell("Six hundred dollars. Container Town will hear about it", 6.0)
	Weather.end_storm()
	if is_instance_valid(barge):
		barge.queue_free()
		barge = null
	Sea.no_lee()
	_changed()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var d := {"step": int(step), "asked": asked, "offered": offered, "storm": snappedf(storm_left, 0.1), "sank": _sank}
	if not is_on():
		return d
	if is_instance_valid(barge) and not barge.going_down:
		d.barge = barge.pack()
	if is_instance_valid(filter):
		var on: Ship = filter.aboard
		var at := filter.global_transform
		if filter.state == Carried.State.HELD:
			on = filter.holder.ship
			at = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), filter.holder.global_position + Vector3.UP * (filter.size.y * 0.5 + 0.02))
		var where := "raft" if on == world.ship else ("barge" if on != null and on == barge else "sea")
		d.filter = {"on": where, "at": Loose._numbers(on.global_transform.affine_inverse() * at if where != "sea" else at), "lashed": filter.lashed and filter.straps == 0, "holds": filter.pack()}
	return d


func unpack(d: Dictionary) -> void:
	_clear()
	step = int(Saves.number(d, "step", 0, 0, Step.size() - 1)) as Step
	asked = Saves.yes(d, "asked")
	offered = Saves.yes(d, "offered")
	storm_left = Saves.number(d, "storm", STORM_MOST, 0.0, STORM_MOST)
	_sank = Saves.yes(d, "sank")
	_loaded_for = 0.0
	Jobs.of(self).errand = self if is_on() else null
	if is_on():
		_put_back.call_deferred(d.duplicate(true)) # once the raft and everything else is in its place
	changed.emit()


func _put_back(d: Dictionary) -> void:
	if not is_on() or is_instance_valid(filter):
		return
	if not _sank or step == Step.OUT:
		_put_out_barge()
		if d.has("barge"):
			barge.unpack(Saves.part(d, "barge"))
			Sea.lee(Vector2(barge.place().x, barge.place().y), 15.0, 50.0, 0.5)
	var f := Saves.part(d, "filter")
	var on := Saves.word(f, "on")
	var ship: Ship = world.ship if on == "raft" else (barge if on == "barge" else null)
	if offered and step == Step.LOADED:
		_put_out_buyer()
	if f.is_empty() or (on == "barge" and ship == null):
		if is_instance_valid(barge):
			_put_in_filter()
		return
	var at := Loose._place(Saves.list(f, "at"), 900.0)
	filter = Loose.of(self).drop(&"cargo_filter", ship.global_transform * at if ship else at, Vector3.ZERO, Saves.part(f, "holds")) as WaterFilter
	if ship and ship.deck.covers(at.origin, 0.1):
		filter.settle_on(ship)
		if filter.straps > 0:
			filter.strap_down(filter.straps)
		elif Saves.yes(f, "lashed"):
			StormDeck.of(self).tie_again(filter)
	_changed()
