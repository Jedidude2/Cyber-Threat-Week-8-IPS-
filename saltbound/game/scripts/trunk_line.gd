class_name TrunkLine
extends RefCounted
## The middle of a trunk from one end to the other, and how thick it is on the way. "along" is metres from the ground up.

var points := PackedVector3Array()
var radii := PackedFloat32Array()
var length := 0.0

var _far := PackedFloat32Array() # how far along each point is


func _init(some: PackedVector3Array, thick: PackedFloat32Array) -> void:
	points = some
	radii = thick
	_far.append(0.0)
	for i in range(1, points.size()):
		length += points[i].distance_to(points[i - 1])
		_far.append(length)


func _find(along: float) -> int:
	return clampi(_far.bsearch(along) - 1, 0, points.size() - 2)


func at(along: float) -> Vector3:
	var i := _find(along)
	return points[i].lerp(points[i + 1], (along - _far[i]) / (_far[i + 1] - _far[i])) # past either end it carries on straight


func way(along: float) -> Vector3:
	var i := _find(along)
	return (points[i + 1] - points[i]).normalized()


func thick(along: float) -> float:
	var i := _find(along)
	return lerpf(radii[i], radii[i + 1], clampf((along - _far[i]) / (_far[i + 1] - _far[i]), 0.0, 1.0))


## The nearest place along the trunk to a point.
func nearest(p: Vector3, low := 0.0, high := INF) -> float:
	var best := 0.0
	var least := INF
	for i in points.size() - 1:
		var step := points[i + 1] - points[i]
		var t := clampf((p - points[i]).dot(step) / step.length_squared(), 0.0, 1.0)
		var d := p.distance_squared_to(points[i] + step * t)
		if d < least:
			least = d
			best = lerpf(_far[i], _far[i + 1], t)
	return clampf(best, low, high)


## Where a look from "from" along "look" meets the bark between low and high: {"far", "at", "along", "out"}, or nothing. "spare"
## makes the trunk that much fatter, so that a near miss counts.
func meet(from: Vector3, look: Vector3, reach: float, low: float, high: float, spare := 0.0) -> Dictionary:
	var best := {}
	for i in points.size() - 1:
		if _far[i + 1] < low or _far[i] > high:
			continue
		var a := points[i]
		var axis := (points[i + 1] - a).normalized()
		var r := (radii[i] + radii[i + 1]) * 0.5 + spare
		# a straight can, open at the ends
		var d := look - axis * look.dot(axis)
		var o := (from - a) - axis * (from - a).dot(axis)
		var k := d.length_squared()
		if k < 0.000001:
			continue
		var half := o.dot(d) / k
		var rest := half * half - (o.length_squared() - r * r) / k
		if rest < 0.0:
			continue
		var far := -half - sqrt(rest)
		if far < 0.0:
			far = 0.0 if o.length() < r else INF # so close that you are touching it
		if far > reach:
			continue
		var p := from + look * far
		var up := (p - a).dot(axis)
		if up < -0.02 or up > _far[i + 1] - _far[i] + 0.02:
			continue
		if best.is_empty() or far < best.far:
			var along := _far[i] + up
			if along < low or along > high:
				continue
			var out := (p - a - axis * up).normalized()
			best = {"far": far, "at": a + axis * up + out * (r - spare), "along": along, "out": out}
	return best
