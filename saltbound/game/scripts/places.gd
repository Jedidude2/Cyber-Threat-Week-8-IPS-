class_name Places
extends RefCounted
## Where the places in the world are, how big they are, and how far the calm water round each one reaches.
##
## x and z in metres. The raft starts at 0, 0. The first four shelter the water round them, see sea.gd.

## at: the middle. wide: how far land or wreckage reaches from there. calm: the waves are smallest inside this.
## open: outside this there is no shelter left. waves: how much of the waves is left in the calmest part.
const ALL: Dictionary[StringName, Dictionary] = {
	&"home": {"name": "Home island", "at": Vector2(-24, -44), "wide": 36.0, "calm": 30.0, "open": 95.0, "waves": 0.16},
	&"wreck": {"name": "The wreck", "at": Vector2(150, -78), "wide": 44.0, "calm": 40.0, "open": 105.0, "waves": 0.20},
	&"sandbar": {"name": "The sandbar", "at": Vector2(-130, 70), "wide": 36.0, "calm": 30.0, "open": 84.0, "waves": 0.18},
	&"reef": {"name": "The reef garden", "at": Vector2(75, 75), "wide": 26.0, "calm": 20.0, "open": 62.0, "waves": 0.40},
	&"rocks": {"name": "Gull rocks", "at": Vector2(30, -205), "wide": 30.0},
}
const SHELTERS: Array[StringName] = [&"home", &"wreck", &"sandbar", &"reef"] ## four, because the shader has room for four


## The place this point is nearest to.
static func nearest(x: float, z: float) -> StringName:
	var best := &"home"
	var least := INF
	for id in ALL:
		var far := far_from(id, x, z)
		if far < least:
			least = far
			best = id
	return best


## Metres from the middle of a place.
static func far_from(id: StringName, x: float, z: float) -> float:
	return Vector2(x, z).distance_to(ALL[id].at)


## Is there land or wreckage about here? "spare" widens each place by that much.
static func close_to_any(x: float, z: float, spare := 0.0) -> bool:
	for id in ALL:
		if far_from(id, x, z) < float(ALL[id].wide) + spare:
			return true
	return false
