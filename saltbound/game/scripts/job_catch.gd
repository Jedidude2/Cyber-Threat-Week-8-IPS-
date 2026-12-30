extends Job
## Catch to order: Nan wants one kind of fish, alive. It bites far better at the spot she marked than anywhere else. Bring it to her
## in a tub, in a live well or in your arms, as long as it is breathing. She pays by weight, and with a jar of her own bait.

const READY := true
const GROUND := 26.0 ## metres round the spot where it bites
const REACH := 45.0 ## how far a tub or a well may be from her when you hand it over
const BAIT := 3 ## jars of it

## Fish that want rock or wreckage under them, and where else there is some. All of these are nearer to the town than home is.
const GROUNDS: Dictionary[StringName, Array] = {
	&"rocks": [&"rocks", &"light", &"arch", &"pump"], &"wreck": [&"wreck", &"plane"], &"sandbar": [&"sandbar", &"vanishing"], &"reef": [&"reef"], &"open": [&"pump", &"arch", &"plane"], &"lagoon": [&"home"],
}
const SAYS: Array[String] = [
	"One %s. Alive, or it goes back on your bill. They like it off %s.",
	"A lady on the third level wants a %s for her birthday. Swimming, not fried. Try off %s.",
	"I need a %s, still kicking. My mother saw them off %s. She doesn't see much, but she sees fish.",
]

var goods: Array[Node3D] = []
var kind := &"" ## the fish

var _until_look := 0.0
var _until_birds := 0.0
var _where_it_is := "" # what it swims in, in words
var _which := -1 # its place in a live well


static func is_fair(from: Jobs) -> bool:
	return not _reachable(from).is_empty()


## Fish that this crew can bring in alive. A big one needs a live well to keep it in.
static func _reachable(from: Jobs) -> Array[StringName]:
	var well := Land.all_things(from).any(func(t: Thing) -> bool: return t is LiveWell)
	var out: Array[StringName] = []
	for one in Species.ALL:
		if Species.ALL[one].rare < 3 and (Species.ALL[one].home == &"tank" or well):
			out.append(one)
	return out


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, from: Jobs) -> void:
	var some := _reachable(from)
	var what := some[luck.randi() % some.size()] if not some.is_empty() else &"butterflyfish"
	var lives: Array = Species.ALL[what].lives
	var near: Array = GROUNDS[lives[luck.randi() % lives.size()]]
	var place: StringName = near[luck.randi() % near.size()]
	var called := String(Species.ALL[what].name).to_lower()
	var at := ground_off(place, luck.randf_range(-1.0, 1.0))
	d.what = String(what)
	d.where = [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]
	d.near = String(place)
	d.title = String(Species.ALL[what].name) + ", alive"
	d.says = SAYS[luck.randi() % SAYS.size()] % [called, JobNote.the(place)]
	d.pays = int(d.pays) + int(roundf(float(Species.ALL[what].pays) * 0.8 / 5.0)) * 5


## Deep water beside a place, on the side the town lies.
static func ground_off(place: StringName, turn: float) -> Vector2:
	var it: Dictionary = Places.ALL[place]
	var out: Vector2 = ((Places.ALL[&"town"].at as Vector2) - (it.at as Vector2)).normalized().rotated(turn)
	return (it.at as Vector2) + out * (float(it.wide) + 20.0)


func begin() -> void:
	kind = StringName(str(offer.get("what", "butterflyfish")))
	if not Species.ALL.has(kind):
		kind = &"butterflyfish"


func tick(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.35
		_look()
	var near := how_far(site)
	var may := twist == null or twist.allows(nearest(site))
	if not has_it and near < 160.0 and may:
		Bites.wanted = {"kind": kind, "at": site, "wide": GROUND}
		_until_birds -= delta
		var shoals := Shoals.of(self)
		if _until_birds <= 0.0 and shoals:
			_until_birds = 25.0
			if shoals.left < 30.0 or shoals.where.distance_to(site) > GROUND * 0.6:
				shoals.gather(site, 200.0)
			Birds.of(self).circle_over(site + Vector3.UP * 9.0, 30.0)
	elif not Bites.wanted.is_empty():
		Bites.wanted = {}


## Is there a living one somewhere with the crew?
func _look() -> void:
	goods.assign(goods.filter(func(g: Variant) -> bool: return is_instance_valid(g)))
	var it := _find()
	if it:
		goods.assign([it])
		if not has_it or step != &"back":
			step_to(&"back")
			has_got()
	else:
		goods.clear()
		if step == &"back":
			step_to(&"work" if is_there else &"out")
			tell_all("The %s is gone. She wants a living one" % _called())
		elif step == &"out" and is_there:
			step_to(&"work")


## The tub, the well or the fish in somebody's arms, whichever is nearest to one of the crew.
func _find() -> Node3D:
	_which = -1
	for thing in Loose.of(self).all():
		if thing is FishBucket and (thing as FishBucket).fish.get("kind", &"") == kind:
			_where_it_is = "in the tub"
			return thing
		if thing is BigFish and (thing as BigFish).fish.get("kind", &"") == kind:
			_where_it_is = "out of the water. Find it some, quickly"
			return thing
	for t in Land.all_things(self):
		if t is LiveWell:
			for i in (t as LiveWell).fish.size():
				if (t as LiveWell).fish[i].kind == kind:
					_which = i
					_where_it_is = "in the live well"
					return t
	return null


func _called() -> String:
	return String(Species.ALL[kind].name).to_lower()


func words(who: Player) -> String:
	var small: bool = Species.ALL[kind].home == &"tank"
	match step:
		&"back":
			return "Bring the %s to %s, alive\nIt is %s" % [_called(), JobNote.name_of(StringName(offer.from)), _where_it_is]
		&"work":
			var keep := "Keep it in a tub of sea water" if small else "Have a live well ready for it"
			return "Catch a %s here with the rod\n%s" % [_called(), keep if who.hands.has(&"rod") else "You need a fishing rod. " + keep]
	return "Go where the %s bites\n%s" % [_called(), "It is on your compass, off %s" % JobNote.the(StringName(str(offer.get("near", "rocks"))))]


func hands_over() -> String:
	return "One %s, and it's cross about it" % _called()


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step != &"back" or resident != StringName(offer.get("from", "")) or goods.is_empty() or not is_instance_valid(goods[0]):
		return []
	var far := goods[0].global_position.distance_to(jobs.place_of(resident))
	if far > REACH and who.carrying != goods[0]:
		return []
	return [{"say": hands_over() if who.carrying == goods[0] else "Your %s is %s, over there" % [_called(), _where_it_is], "do": func() -> void: _hand_in(who), "first": true}]


func _hand_in(who: Player) -> void:
	var one := take_it()
	if one.is_empty():
		return
	var ordinary: float = (Species.ALL[kind].kilos as Vector3).y
	jobs.finish(who, clampf(0.85 + 0.15 * float(one.kilos) / ordinary, 0.9, 1.35))
	who.pockets.add_or_drop({&"bait": BAIT})
	who.say("%s of %s. And %d jars of Nan's bait" % [Species.in_words(float(one.kilos)), _called(), BAIT], 5.0)


## Takes the living fish out of whatever it is in. Nothing if there is none.
func take_it() -> Dictionary:
	var it := _find()
	if it is FishBucket:
		return (it as FishBucket).take_fish()
	if it is BigFish:
		var holder := (it as BigFish).holder
		if holder:
			holder.hand_over()
		return (it as BigFish).take_fish()
	if it is LiveWell:
		return (it as LiveWell).take_fish(_which)
	return {}


func clear_up() -> void:
	Bites.wanted = {}
