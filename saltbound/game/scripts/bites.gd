class_name Bites
extends RefCounted
## Which fish comes to a hook, and how soon. It goes by the place, the hour, the depth, the bait and whether there is a shoal.
## The fish themselves are in species.gd.

const SHALLOW := 0.6 ## metres. In less water than this nothing bites
const NEEDS: Dictionary[StringName, float] = {&"coral_trout": 1.6, &"red_emperor": 4.0, &"trevally": 2.0, &"barracuda": 2.0, &"mahi_mahi": 6.0, &"maori_wrasse": 2.5} ## metres of water
const LAGOON := Vector2(-13, -33) ## the shallows at home
const RARE: Array[float] = [1.0, 0.45, 0.17, 0.05] ## how likely, for each step of "rare"
const BITES_AT: Array[StringName] = [&"raw_fish", &"crab_meat", &"bait"] ## what goes on a hook. The last one is too good to go on by itself
const SPICED := 180.0 ## seconds that Nan's bait works on the water round it
const SPICED_WIDE := 40.0 ## and how far, in metres

static var wanted := {} ## a fish that somebody has ordered: {"kind", "at", "wide"}. It bites far better there. See job_catch.gd
static var _spice_at := Vector3.INF
static var _spice_until := 0.0 # in seconds of the game


## Seconds until something is interested.
static func wait(bait: StringName, shoal: float) -> float:
	var usual := lerpf(6.0, 25.0, pow(randf(), 1.25))
	return maxf(usual * (1.0 if bait != &"" else 1.15) * lerpf(1.0, 0.35, shoal), 2.5)


## The kind that comes. shoal is 0 to 1, and moving is how fast the hook is pulled along, in metres a second.
static func pick(at: Vector3, water: float, bait: StringName, shoal: float, moving: float, hour: float) -> StringName:
	var all := 0.0
	var chance := {}
	for kind in Species.ALL:
		chance[kind] = likely(kind, at, water, bait, shoal, moving, hour)
		all += chance[kind]
	var dice := randf() * all
	for kind: StringName in chance:
		dice -= chance[kind]
		if dice <= 0.0:
			return kind
	return &"butterflyfish"


## How likely this kind is here and now, next to the others.
static func likely(kind: StringName, at: Vector3, water: float, bait: StringName, shoal: float, moving: float, hour: float) -> float:
	var one := Species.ALL[kind]
	var small: bool = one.home == &"tank"
	var here := 0.0
	for place: StringName in one.lives:
		here = maxf(here, close_to(place, at))
	var often := pow(RARE[one.rare], (1.0 - 0.45 * shoal) * (0.4 if is_spiced(at) else 1.0))
	var need: float = NEEDS.get(kind, SHALLOW)
	var room := smoothstep(need * 0.75, need, water) if need > SHALLOW else lerpf(1.0, 0.5, smoothstep(4.0, 9.0, water))
	var likes := 1.0
	if small:
		likes = {&"raw_fish": 0.40, &"crab_meat": 1.15, &"bait": 1.6}.get(bait, 1.3) * (1.0 - clampf(moving / 0.8, 0.0, 0.9))
	else:
		likes = {&"raw_fish": 1.6, &"crab_meat": 1.0, &"bait": 1.9}.get(bait, 0.25)
		if kind == &"maori_wrasse":
			likes *= 3.0 if bait == &"crab_meat" else 0.6
		elif kind in [&"trevally", &"barracuda", &"mahi_mahi"]:
			likes *= 1.0 + 1.6 * clampf(moving, 0.0, 1.5) # they chase what swims
	var chance := maxf(here, 0.004) * often * room * likes * awake(one.when, hour)
	if not wanted.is_empty() and wanted.kind == kind and Vector2(at.x - wanted.at.x, at.z - wanted.at.z).length() < float(wanted.wide):
		chance = maxf(chance, 0.0) + 2.2
	return chance


## Some of Nan's bait has gone into the water here. Rarer fish come for a while, whatever is on the hook after that.
static func spice(at: Vector3) -> void:
	_spice_at = at
	_spice_until = Engine.get_physics_frames() / 60.0 + SPICED


static func is_spiced(at: Vector3) -> bool:
	return at.distance_to(_spice_at) < SPICED_WIDE and Engine.get_physics_frames() / 60.0 < _spice_until


## 1 in the middle of one of the places a fish lives, and 0 well away from it.
static func close_to(place: StringName, at: Vector3) -> float:
	match place:
		&"lagoon":
			return 1.0 - smoothstep(18.0, 46.0, Vector2(at.x, at.z).distance_to(LAGOON))
		&"open":
			var most := 0.0
			for id in Places.ALL:
				most = maxf(most, close_to(id, at))
			return 1.0 - most * 0.85
	return 1.0 - smoothstep(float(Places.ALL[place].wide) * 0.8, float(Places.ALL[place].wide) + 40.0, Places.far_from(place, at.x, at.z))


## Is it about at this hour? It never comes down to nothing.
static func awake(when: StringName, hour: float) -> float:
	var day := smoothstep(5.0, 7.0, hour) * (1.0 - smoothstep(18.0, 20.0, hour))
	match when:
		&"day": return lerpf(0.10, 1.0, day)
		&"night": return lerpf(1.0, 0.10, day)
		&"dusk": return maxf(0.18, 1.0 - minf(absf(hour - 18.3), absf(hour - 6.0)) / 2.6)
	return 1.0


## What it weighs. Fish for the big ones with fish.
static func weigh(kind: StringName, bait: StringName, shoal: float) -> float:
	return Species.weigh(kind, 0.25 * float(bait == &"raw_fish") + 0.2 * shoal)


## The small touches before it takes the hook: seconds from one to the next.
static func touches(kind: StringName) -> Array[float]:
	var out: Array[float] = []
	var small: bool = Species.ALL[kind].home == &"tank"
	var many := randi_range(2, 4) if small else randi_range(1, 3)
	if kind in [&"barracuda", &"mahi_mahi"]:
		many = 1 # these don't stop to think
	for i in many:
		out.append(randf_range(0.45, 0.95) if small else randf_range(0.7, 1.6))
	return out
