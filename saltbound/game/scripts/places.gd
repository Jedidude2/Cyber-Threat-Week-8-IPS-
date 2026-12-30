class_name Places
extends RefCounted
## Where the places in the world are, how big they are, and how far the calm water round each one reaches.
##
## x and z in metres. The raft starts at 0, 0. The ones in SHELTERS calm the water round them, see sea.gd.

## at: the middle. wide: how far land or wreckage reaches from there. calm: the waves are smallest inside this.
## open: outside this there is no shelter left. waves: how much of the waves is left in the calmest part.
const ALL: Dictionary[StringName, Dictionary] = {
	&"home": {"name": "Home island", "at": Vector2(-24, -44), "wide": 36.0, "calm": 30.0, "open": 95.0, "waves": 0.16},
	&"wreck": {"name": "The wreck", "at": Vector2(150, -78), "wide": 44.0, "calm": 40.0, "open": 105.0, "waves": 0.20},
	&"sandbar": {"name": "The sandbar", "at": Vector2(-130, 70), "wide": 36.0, "calm": 30.0, "open": 84.0, "waves": 0.18},
	&"reef": {"name": "The reef garden", "at": Vector2(75, 75), "wide": 26.0, "calm": 20.0, "open": 62.0, "waves": 0.40},
	&"rocks": {"name": "Gull rocks", "at": Vector2(30, -205), "wide": 30.0},
	&"town": {"name": "Container Town", "at": Vector2(262, -476), "wide": 140.0, "calm": 95.0, "open": 190.0, "waves": 0.14},
	&"light": {"name": "The drowned light", "at": Vector2(158, -318), "wide": 14.0, "calm": 13.0, "open": 50.0, "waves": 0.42},
	&"plane": {"name": "The sunken plane", "at": Vector2(236, -214), "wide": 16.0},
	&"pump": {"name": "The pump platform", "at": Vector2(64, -372), "wide": 12.0},
	&"arch": {"name": "The arch", "at": Vector2(-118, -236), "wide": 18.0},
	&"vanishing": {"name": "The vanishing sandbar", "at": Vector2(-58, -424), "wide": 20.0, "calm": 18.0, "open": 58.0, "waves": 0.35},
}
## The sea ends this far from the line between where you start and the town. The current turns the raft back there.
const END := 330.0
const FAR_END := Vector2(262, -476)
const SHELTERS: Array[StringName] = [&"home", &"wreck", &"sandbar", &"reef", &"town", &"light", &"vanishing"] ## seven at the most: the shader has room for eight, and Sea.lee() wants one


## How much a raft is in the harbour of the town: 1 in front of the berths, 0 out at sea. No current carries it off in there.
static func harbour(at: Vector2) -> float:
	return 1.0 - smoothstep(130.0, 185.0, at.distance_to(ALL[&"town"].at))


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


## From the middle line of the sea to this point. Longer than END and there is nothing more to find out there.
static func off_middle(at: Vector2) -> Vector2:
	return at - Geometry2D.get_closest_point_to_segment(at, Vector2.ZERO, FAR_END)


## The same point, brought back inside the sea if it is out of it.
static func inside(at: Vector2, spare := 0.0) -> Vector2:
	var off := off_middle(at)
	return at - off + off.limit_length(END + spare)
