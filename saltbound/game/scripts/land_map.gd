class_name LandMap
extends Resource
## One piece of land as a map maker sees it: how high it is, where its shore runs, what stands out on it, and what it looks
## like from the sea. workshop/build/treasure.gd makes one from the real land, so the maps in the bottles are true.
##
## Places on it are x and z in metres from its own middle, unless they say "world".

const PACE := 1.4 ## metres in one pace on a map
const FEWEST := 3 ## paces from the last mark to the spot
const MOST := 13

@export var place := &"home"
@export var middle := Vector2.ZERO ## where its middle is in the world
@export var corner := Vector2.ZERO ## the first corner of the height picture
@export var step := 0.5 ## metres between its points
@export var across := 0 ## and how many there are each way
@export var along := 0
@export var heights := PackedFloat32Array()
@export var sand := PackedByteArray() ## 1 where a spade goes in
@export var down := Vector2(0.0, 1.0) ## the way that is down on the paper: towards the spot where everybody starts
@export var shore: Array[PackedVector2Array] = [] ## where the land meets the water
@export var rises: Array[PackedVector2Array] = [] ## lines of the same height above it
@export var shoals: Array[PackedVector2Array] = [] ## and below it
@export var strokes := PackedVector2Array() ## pen strokes that run downhill, two points each
@export var skyline := PackedVector2Array() ## from the sea: how far to the right, and how high
@export var trees := PackedVector2Array()
@export var rocks := PackedVector2Array()
@export var marks: Array[Dictionary] = [] ## what you steer by: {"look": StringName, "at": Vector2, "tall": float}
@export var first := {} ## where the treasure of this place is: see spot_of()


func inside(p: Vector2) -> bool:
	var g := (p - corner) / step
	return g.x >= 0.0 and g.y >= 0.0 and g.x < across - 1 and g.y < along - 1


func height(p: Vector2) -> float:
	if not inside(p):
		return -11.0
	var g := (p - corner) / step
	var x := int(g.x)
	var z := int(g.y)
	var f := g - Vector2(x, z)
	var i := z * across + x
	return lerpf(lerpf(heights[i], heights[i + 1], f.x), lerpf(heights[i + across], heights[i + across + 1], f.x), f.y)


func height_in_world(x: float, z: float) -> float:
	return height(Vector2(x, z) - middle)


## Would a spade go in here? Not in rock, not among roots, and not where the sea would fill the hole at once.
func is_sand(p: Vector2) -> bool:
	if not inside(p):
		return false
	var g := ((p - corner) / step).round()
	return sand[int(g.y) * across + int(g.x)] == 1 and height(p) > 0.18


## The way from one place to another as it lies on the paper: x to the right and y down.
func on_paper(p: Vector2) -> Vector2:
	return Vector2(p.dot(Vector2(down.y, -down.x)), p.dot(down))


## Where a map leads: stand at mark "a", look at mark "b", go on past it for so many paces.
func spot_of(d: Dictionary) -> Vector2:
	if marks.is_empty():
		return Vector2.ZERO
	var a: Vector2 = marks[clampi(int(d.get("a", 0)), 0, marks.size() - 1)].at
	var b: Vector2 = marks[clampi(int(d.get("b", 0)), 0, marks.size() - 1)].at
	return b + (b - a).normalized() * float(d.get("paces", FEWEST)) * PACE


func fits(d: Dictionary) -> bool:
	var at := spot_of(d)
	for q: Vector2 in [Vector2.ZERO, Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.9), Vector2(0, -0.9)]:
		if not is_sand(at + q) or absf(height(at + q) - height(at)) > 0.42:
			return false
	if height(at) < 0.35:
		return false
	for m in marks:
		if at.distance_to(m.at) < float(m.get("wide", 2.2)):
			return false
	for t in trees:
		if at.distance_to(t) < 1.6:
			return false
	for r in rocks:
		if at.distance_to(r) < 1.9:
			return false
	return true


## Every spot that a map of this land could lead to.
func choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in marks.size():
		for b in marks.size():
			var far: float = (marks[a].at as Vector2).distance_to(marks[b].at)
			if a == b or far < 3.0 or marks[b].get("far", false):
				continue
			for paces in range(FEWEST, MOST + 1):
				var d := {"a": a, "b": b, "paces": paces}
				if fits(d):
					out.append(d)
	return out


## Any dry sand, for something that the sea has left there. Vector2.INF if there is none.
func some_sand(dice: RandomNumberGenerator) -> Vector2:
	for i in 60:
		var p := corner + Vector2(dice.randf() * (across - 2), dice.randf() * (along - 2)) * step
		if is_sand(p) and height(p) < 1.6 and not marks.any(func(m: Dictionary) -> bool: return p.distance_to(m.at) < 1.8):
			return p
	return Vector2.INF
