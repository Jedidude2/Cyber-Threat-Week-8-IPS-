class_name Castaway
extends Node3D
## Somebody adrift on something that was never meant to float. They wave, send up flares and get weaker. Bring your raft close and
## help them aboard. There they sit, talk a little and hold on when it gets rough, and in the town they step ashore and stay.
##
## It moves with whatever it sits on, but it stays a child of the job. job_rescue.gd looks after the rest.

signal came_aboard(who: Player)
signal safe ## with both feet in the town
signal had_some(who: Player) ## food or drink

enum State { ADRIFT, CROSSES, ABOARD, LANDS, WALKS, THERE }

const REACH := 2.7 ## metres from the edge of your raft to them
const ASHORE := 4.6 ## and from the edge of your raft to a place on a pontoon
const CROSSING := 1.25 ## seconds
const SEAT := 0.42 ## metres from the feet to what they sit on
const WALKS_AT := 1.25 ## metres a second
const NEAR := 26.0 ## metres that a shout carries

## What does them good, and how much of a full strength it is worth.
const GIVES: Dictionary[StringName, float] = {
	&"coconut": 0.5, &"stew": 0.65, &"grilled_fish": 0.4, &"smoked_fish": 0.4, &"grilled_crab": 0.4, &"dried_fish": 0.3, &"egg": 0.2, &"dried_seaweed": 0.15,
}

## Who they are. "found" is shouted across the water, "aboard" is the first thing they say on your raft, and "talk" goes round.
const PEOPLE: Dictionary[StringName, Dictionary] = {
	&"joss": {"name": "Joss", "body": &"b", "skin": Color(0.66, 0.46, 0.34), "hair": Color(0.20, 0.12, 0.08), "shirt": Color(0.78, 0.52, 0.20), "leather": Color(0.40, 0.28, 0.18), "trousers": Color(0.22, 0.27, 0.34), "wears": {}, "float": "dinghy",
		"note": "Joss went out for squid on Tuesday. It's Thursday. She took a dinghy, a torch and half a sandwich.",
		"found": "Over here! I was about to start rowing with my shoe!", "drink": "Best thing I ever drank. Don't tell my mum.", "aboard": "Planks. Actual planks. I could kiss them.",
		"talk": ["The squid were laughing at me by the end. You can tell with squid.", "I sang every song I know. Twice. There are four.", "Is that your bed? It looks so dry."],
		"rough": "Hold on, hold on, hold on...", "ashore": "I'm staying here. Boats are for people with patience."},
	&"pell": {"name": "Mr Penny", "body": &"a", "skin": Color(0.86, 0.66, 0.54), "hair": Color(0.78, 0.77, 0.74), "shirt": Color(0.24, 0.32, 0.50), "leather": Color(0.24, 0.17, 0.12), "trousers": Color(0.25, 0.25, 0.28), "wears": {&"head": &"cap", &"body": &"work_shirt", &"legs": &"work_trousers"}, "float": "door",
		"note": "Old Mr Penny took the mail out himself. The boat came back. He didn't. Look for a door on two drums, he's done it before.",
		"found": "Good day! I'm afraid the post is late!", "drink": "Most kind. I'll put it in the book.", "aboard": "Forty one years a postman. This is my third shipwreck.",
		"talk": ["I still have one letter. It's wet, but it's addressed.", "The door was from the post office. I did ask it first.", "A shark had my satchel. I hope it can read."],
		"rough": "Neither rain, nor waves, nor... oh dear.", "ashore": "I believe I'll open a post office here. Good day to you."},
	&"odile": {"name": "Odile", "body": &"b", "skin": Color(0.48, 0.32, 0.23), "hair": Color(0.09, 0.07, 0.06), "shirt": Color(0.86, 0.82, 0.74), "leather": Color(0.45, 0.20, 0.14), "trousers": Color(0.40, 0.18, 0.18), "wears": {&"body": &"work_shirt"}, "float": "door",
		"note": "My cook floated off. On her own kitchen door. There's soup still on the stove and nobody else knows what's in it.",
		"found": "Finally! Is the soup still on?", "drink": "Needs salt. No, wait. I've had enough salt.", "aboard": "Thank you. I'll cook you something that isn't raw.",
		"talk": ["Two days on a kitchen door. I've never been so bored of a door.", "I talked to a gull. He had opinions about garlic.", "Never go shopping by sea. That's all I'll say."],
		"rough": "Like a pot on the boil. I hate it.", "ashore": "I smell somebody burning onions. I'm needed here."},
	&"reg": {"name": "Big Reg", "body": &"a", "skin": Color(0.74, 0.52, 0.40), "hair": Color(0.46, 0.22, 0.10), "shirt": Color(0.30, 0.40, 0.26), "leather": Color(0.30, 0.22, 0.15), "trousers": Color(0.34, 0.30, 0.24), "wears": {&"hands": &"work_gloves"}, "float": "upturned",
		"note": "Reg took a skiff out to prove he isn't scared of water. He is. Look for the skiff, probably the wrong way up.",
		"found": "Is it deep here? Don't tell me!", "drink": "Ta. I'm not crying. It's spray.", "aboard": "Lovely raft. How thick is it? No. Don't say.",
		"talk": ["Something touched my foot out there. I've named it Colin.", "I can lift an engine. I can't look over that edge.", "Tell them I was brave. Leave out the screaming."],
		"rough": "Is it meant to do that? Is it?", "ashore": "I'm never leaving this dock. I mean that. Bring me things."},
	&"wren": {"name": "Robin", "body": &"b", "skin": Color(0.93, 0.74, 0.62), "hair": Color(0.74, 0.44, 0.20), "shirt": Color(0.36, 0.48, 0.46), "leather": Color(0.36, 0.30, 0.20), "trousers": Color(0.44, 0.40, 0.30), "wears": {&"head": &"cap", &"body": &"work_shirt"}, "float": "upturned",
		"note": "Robin was counting birds. She'll have leaned over to see one better. Skiff's upside down somewhere out there, with her on it.",
		"found": "Shh! You'll scare the terns! No, wait, come back!", "drink": "Thank you. I ate a page of my notebook. Page nine. Gulls.", "aboard": "Four hundred and twelve birds, and none of them went for help.",
		"talk": ["That's a noddy. It isn't a joke, that's its name.", "I had binoculars. Now a fish has binoculars.", "If a tern looks at you sideways, it's thinking about your lunch."],
		"rough": "The birds have all gone. That's never good.", "ashore": "There's a nest on that crane. I'm not going anywhere."},
	&"tomas": {"name": "Tomas", "body": &"a", "skin": Color(0.58, 0.40, 0.28), "hair": Color(0.12, 0.10, 0.09), "shirt": Color(0.62, 0.20, 0.24), "leather": Color(0.18, 0.14, 0.12), "trousers": Color(0.20, 0.20, 0.24), "wears": {&"body": &"work_shirt", &"legs": &"work_trousers"}, "float": "dinghy",
		"note": "Tomas was playing at a wedding on a boat. It went well, then it went down. Everybody else is home. He went back for the accordion.",
		"found": "Hey! You missed a great wedding!", "drink": "To the happy couple. Wherever they swam to.", "aboard": "No accordion. It floats worse than me.",
		"talk": ["They danced until the floor was wet. Then they danced faster.", "Low notes bring sharks. That's a fact I have now.", "Do you know any songs about land? I want to hear one."],
		"rough": "This was the fast part of the wedding too.", "ashore": "A town with no band. I think I live here now."},
}

var id := &"joss"
var job: Job
var state := State.ADRIFT
var strength := 1.0 ## 1 is well, 0 is as far as anybody can go. The job lets it run down
var on: Node3D ## what they sit on
var seat := Transform3D.IDENTITY ## where on that, and which way they face

var _t := 0.0
var _from := Transform3D.IDENTITY
var _to_on: Node3D = null
var _to := Transform3D.IDENTITY
var _next_talk := 0
var _until_wave := 2.0
var _waves := 0.0
var _until_talk := 9.0
var _until_look := 0.0
var _shouted := false
var _rough := 0.0
var _said_rough := false
var _way: PackedVector3Array = []

@onready var body: Body = $Body
@onready var box: Node3D = $Box
@onready var spot: Area3D = $Spot


func _ready() -> void:
	process_priority = 12
	add_to_group(&"castaways")
	box.top_level = true
	box.visible = false
	be(id)


func be(who: StringName) -> void:
	id = who if PEOPLE.has(who) else &"joss"
	var it := me()
	body.wear(it)
	body.dress(it.wears)


func me() -> Dictionary:
	return PEOPLE[id]


func sit_on(what: Node3D, at: Transform3D) -> void:
	on = what
	seat = at
	global_transform = what.global_transform * at


## How a new face in the town looks. See Residents.move_in.
func look() -> Dictionary:
	var out := {}
	for part: String in ["name", "body", "skin", "hair", "shirt", "leather", "trousers"]:
		out[part] = me()[part]
	return out


# ---------------------------------------------------------------- hands on

func raft() -> Ship:
	return Drift.of(self).ship


## Is the raft close enough to step across?
func in_reach() -> bool:
	return state == State.ADRIFT and gap() < REACH


## Metres of water between the raft and them, or some other place.
func gap(to := Vector3.INF) -> float:
	var here := raft().to_local(to if to.is_finite() else global_position)
	var least := INF
	for cell in raft().deck.floors:
		var mid := Deck.centre_of(cell)
		least = minf(least, Vector2(maxf(absf(here.x - mid.x) - Deck.CELL * 0.5, 0.0), maxf(absf(here.z - mid.z) - Deck.CELL * 0.5, 0.0)).length())
	return least


## The job is over and they have not gone yet. There is nothing more to do for them.
func _is_over() -> bool:
	return not is_instance_valid(job) or job.is_queued_for_deletion()


func _food_of(who: Player) -> StringName:
	for good: StringName in GIVES:
		if who.pockets.have(good) > 0:
			return good
	return &""


func prompt(who: Player) -> String:
	if _is_over():
		return ""
	var it := String(me().name)
	match state:
		State.ADRIFT:
			if job.twist and not job.twist.allows(who):
				return job.twist.why_not()
			if in_reach():
				return "Help %s aboard" % it
			var food := _food_of(who)
			if food != &"" and strength < 0.9:
				return "Give %s to %s" % [String(Catalogue.GOODS[food]).to_lower(), it]
			return "Bring your raft closer"
		State.ABOARD:
			var food := _food_of(who)
			if food != &"" and strength < 0.75:
				return "Give %s to %s" % [String(Catalogue.GOODS[food]).to_lower(), it]
			return "Talk to %s" % it
		State.THERE:
			return "Say goodbye to %s" % it
	return ""


func use(who: Player) -> void:
	if _is_over():
		return
	match state:
		State.ADRIFT:
			if job.twist and not job.twist.allows(who):
				who.sounds.play("cant", -20.0)
			elif in_reach():
				come_aboard(who)
			elif not _give(who, 0.9):
				who.sounds.play("cant", -20.0)
		State.ABOARD:
			if not _give(who, 0.75):
				_chat(who)
		State.THERE:
			_say(who, me().ashore)


func _give(who: Player, below: float) -> bool:
	var food := _food_of(who)
	if food == &"" or strength >= below or not who.pockets.pay({food: 1}):
		return false
	strength = minf(strength + GIVES[food], 1.0)
	WorldSounds.play_at(&"drink" if food in [&"coconut", &"stew"] else &"eat", global_position + Vector3.UP, -8.0)
	Feel.play(who, &"latch", 0.5)
	_say(who, me().drink)
	_waves = 1.4
	had_some.emit(who)
	return true


func _chat(who: Player) -> void:
	var talk: Array = me().talk
	_say(who, talk[_next_talk % talk.size()])
	_next_talk += 1
	_until_talk = randf_range(28.0, 45.0)


func _say(who: Player, line: String, seconds := 5.0) -> void:
	var card := SpeechCard.of(who)
	if card:
		card.show_line(me().name, line, seconds)


func say_to_all(line: String, within := NEAR, seconds := 5.0) -> void:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.global_position.distance_to(global_position) < within:
			_say(who, line, seconds)


# ---------------------------------------------------------------- from one thing to another

func come_aboard(who: Player) -> void:
	var to := raft()
	_cross(to, _seat_on(to), State.CROSSES)
	WorldSounds.play_at(&"splash_small", global_position, -14.0, 1.2)
	Feel.play(who, &"bump", 0.4)
	came_aboard.emit(who)


func _cross(to: Node3D, at: Transform3D, how: State) -> void:
	_from = global_transform
	_to_on = to
	_to = at
	_t = 0.0
	state = how


## A free place on the raft, the nearest one that nobody has built on, looking to the middle.
func _seat_on(to: Ship) -> Transform3D:
	var here := to.to_local(global_position)
	var best := Vector3(0.4, 0.0, 0.4)
	var least := INF
	for cell in to.deck.floors:
		var p := to.deck.floors[cell]
		if not to.deck.is_solid(cell) or p.kind != &"floor" or p.thing != null:
			continue
		var at := Deck.centre_of(cell)
		var far := at.distance_to(here)
		if far < least:
			least = far
			best = at
	var in_ := Vector2(-best.x, -best.z)
	if in_.length() < 0.3:
		in_ = Vector2(0, -1)
	var out := Vector3(best.x, 0.0, best.z).limit_length(0.25)
	return Transform3D(Basis(Vector3.UP, atan2(-in_.x, -in_.y)), best + out)


## Is their place still there? Somebody may build on it, or a shark may take it.
func _mind_the_seat() -> void:
	var to := on as Ship
	if to == null:
		return
	var cell := Deck.cell_at(seat.origin)
	if not to.deck.is_solid(cell) or to.deck.floors[cell].thing != null:
		_cross(to, _seat_on(to), State.CROSSES)


# ---------------------------------------------------------------- the town

## Once the raft lies still beside a pontoon, they step across to it.
func _look_for_land() -> void:
	var town := TownPlace.of(self)
	if town == null or raft().speed() > 0.8:
		return
	var here := town.to_local(global_position)
	var best := Vector3.INF
	var least := INF
	for f in town.floors: # the nearest place that the raft is close to, wherever on the raft they sit
		var in_ := f.grow(-0.7)
		var p := Vector2(here.x, here.z).clamp(in_.position, in_.end)
		var at := town.to_global(Vector3(p.x, 0.0, p.y))
		var far := p.distance_to(Vector2(here.x, here.z))
		if far < least and gap(at) < ASHORE:
			least = far
			best = at
	if not best.is_finite():
		return
	var ray := PhysicsRayQueryParameters3D.create(best + Vector3.UP * 3.0, best + Vector3.DOWN * 0.5, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	best = hit.position
	var to := best - global_position
	_cross(null, Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), best), State.LANDS)
	safe.emit()


## They walk to the drop-off, out of everybody's way.
func _set_off() -> void:
	state = State.WALKS
	var town := TownPlace.of(self)
	var to: Vector3 = Jobs.of(self).spot(&"DropOff").origin
	_way = town.path(global_position, to + Vector3(0.9, 0, 0.9)) if town and to.is_finite() else PackedVector3Array()


func _walk(delta: float) -> void:
	if _way.is_empty():
		state = State.THERE
		body.act = &"stand"
		return
	var to := _way[0] - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() < 0.15:
		_way.remove_at(0)
		return
	var step := minf(WALKS_AT * delta, flat.length())
	global_position += flat.normalized() * step + Vector3.UP * to.y * minf(step / maxf(flat.length(), 0.01), 1.0)
	rotation = Vector3(0.0, lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-9.0 * delta)), 0.0)
	body.act = &"walk"
	body.speed = WALKS_AT


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	_until_look -= delta
	match state:
		State.ADRIFT, State.ABOARD:
			if is_instance_valid(on):
				global_transform = on.get_global_transform_interpolated() * seat
			_sit(delta)
			if _until_look <= 0.0:
				_until_look = 0.6
				if state == State.ABOARD:
					_mind_the_seat()
					if state == State.ABOARD:
						_look_for_land()
		State.CROSSES, State.LANDS:
			_t = minf(_t + delta / CROSSING, 1.0)
			var to := (_to_on.get_global_transform_interpolated() if is_instance_valid(_to_on) else Transform3D.IDENTITY) * _to
			var k := smoothstep(0.0, 1.0, _t)
			var at := _from.origin.lerp(to.origin, k) + Vector3.UP * sin(k * PI) * 0.45
			var way := to.origin - _from.origin
			global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.2 and _t < 0.85 else to.basis.get_euler().y), at)
			body.act = &"carry"
			body.also = &""
			if _t >= 1.0:
				if state == State.LANDS:
					say_to_all(me().ashore)
					_set_off()
				else:
					sit_on(_to_on, _to)
					state = State.ABOARD
					_until_talk = randf_range(18.0, 26.0)
					say_to_all(me().aboard)
		State.WALKS:
			_walk(delta)
		State.THERE:
			_be_there(delta)
	box.visible = state == State.ABOARD
	if box.visible:
		box.global_transform = global_transform.translated_local(Vector3(0, 0, 0.02))


## Sitting. How well they are shows in how they hold themselves and how often they wave.
func _sit(delta: float) -> void:
	body.act = &"sit"
	var near := _nearest()
	var far := near.global_position.distance_to(global_position) if near else INF
	var weak := 1.0 - smoothstep(0.12, 0.5, strength)
	_until_wave -= delta
	_waves = maxf(_waves - delta, 0.0)
	var calls := state == State.ADRIFT and far < 140.0
	if calls and _until_wave <= 0.0:
		_waves = lerpf(3.2, 1.3, weak)
		_until_wave = _waves + lerpf(1.6, 9.0, weak)
	body.also = &"wave" if _waves > 0.0 else &""
	if near and far < 40.0 and (weak < 0.8 or _waves > 0.0):
		body.look_at_spot(near.camera.global_position)
	else: # the head hangs down
		body.look_at_spot(global_transform * Vector3(0, lerpf(1.2, -1.2, weak), -1.6))
	if state == State.ADRIFT:
		if not _shouted and far < NEAR:
			_shouted = true
			say_to_all(me().found, NEAR + 6.0)
		return
	# aboard your raft
	var tilt := rad_to_deg((on as Node3D).global_basis.y.angle_to(Vector3.UP)) if is_instance_valid(on) else 0.0
	_rough = lerpf(_rough, tilt, 1.0 - exp(-0.8 * delta))
	if _rough > 6.5:
		body.act = &"sit"
		body.also = &"lean" # both hands on whatever there is
		if not _said_rough:
			_said_rough = true
			say_to_all(me().rough, 7.0)
	elif _rough < 3.5:
		_said_rough = false
	_until_talk -= delta
	if _until_talk <= 0.0 and near and far < 6.0 and not near.controls.asleep:
		_chat(near)


func _be_there(delta: float) -> void:
	body.act = &"stand"
	var near := _nearest()
	if near == null:
		return
	var to := near.global_position - global_position
	if to.length() < 9.0:
		body.look_at_spot(near.camera.global_position)
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-3.0 * delta))
		_until_wave -= delta
		if _until_wave <= 0.0:
			_until_wave = 7.0
			_waves = 2.2
	_waves = maxf(_waves - delta, 0.0)
	body.also = &"wave" if _waves > 0.0 else &""


func _nearest() -> Player:
	var best: Player = null
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if best == null or who.global_position.distance_squared_to(global_position) < best.global_position.distance_squared_to(global_position):
			best = who
	return best


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var how := "adrift" if state == State.ADRIFT else ("aboard" if state in [State.CROSSES, State.ABOARD] else "ashore")
	return {"strength": snappedf(strength, 0.001), "how": how, "talk": _next_talk}


func unpack(d: Dictionary) -> void:
	strength = Saves.number(d, "strength", 1.0, 0.02, 1.0)
	_next_talk = int(Saves.number(d, "talk", 0, 0, 99))
	match str(d.get("how", "adrift")):
		"aboard":
			sit_on(raft(), _seat_on(raft()))
			state = State.ABOARD
			_shouted = true
		"ashore":
			var to: Transform3D = Jobs.of(self).spot(&"DropOff")
			global_position = (to.origin if to.origin.is_finite() else global_position) + Vector3(0.9, 0, 0.9)
			state = State.THERE
			_shouted = true
