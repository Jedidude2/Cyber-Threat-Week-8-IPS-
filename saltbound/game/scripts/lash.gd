class_name Lash
extends MultiMeshInstance3D
## One rope over something big that lies on a raft: up one side, across the top and down to the boards, along them and back over
## again. storm_deck.gd ties it and unties it. The scene is scenes/jobs/lashing.tscn, and it hangs on the thing itself.

const BITS := 20
const BESIDE := 0.13 ## metres from the thing to where the rope is made fast
const THICK := 0.0125 ## of the rope itself


## Lays the rope over this thing, the way it lies just now.
func fit(thing: Carried) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = multimesh.mesh
	many.instance_count = BITS
	multimesh = many
	var up := (thing.transform.basis.inverse() * Vector3.UP).normalized()
	var high := up.abs().max_axis_index()
	var some: Array[int] = [0, 1, 2]
	some.erase(high)
	var long := some[0] if thing.size[some[0]] > thing.size[some[1]] else some[1]
	var wide := 3 - high - long
	var half := thing.size * 0.5
	var v := Vector3.ZERO
	v[high] = signf(up[high])
	var l := Vector3.ZERO
	l[long] = 1.0
	var a := Vector3.ZERO
	a[wide] = 1.0
	var top := half[high] + THICK
	var out := half[wide] + THICK
	var foot := half[wide] + BESIDE
	var low := -half[high] + THICK
	var apart := minf(half[long] * 0.56, maxf(half[long] - 0.07, 0.03))
	var is_round := absf(thing.size[high] - thing.size[wide]) < thing.size[wide] * 0.12 and thing.size[long] > thing.size[wide] * 1.8
	var over: Array[Vector2] = [Vector2(-foot, low), Vector2(-out, top), Vector2(out, top), Vector2(foot, low)]
	if is_round:
		over = [Vector2(-foot, low), Vector2(-out * 0.93, top * 0.42), Vector2(-out * 0.5, top * 0.9), Vector2(out * 0.5, top * 0.9), Vector2(out * 0.93, top * 0.42), Vector2(foot, low)]
	var path: Array[Vector3] = []
	for p in over:
		path.append(a * p.x + v * p.y + l * apart)
	over.reverse()
	for p in over:
		path.append(a * p.x + v * p.y - l * apart)
	var n := 0
	for i in path.size() - 1:
		_bit(n, path[i], path[i + 1], 1.0)
		n += 1
	for foot_at: Vector3 in [path[0], path[over.size() - 1], path[over.size()], path[-1]]: # it goes round a cleat at each corner
		_bit(n, foot_at - v * THICK * 0.6 - l * 0.035, foot_at - v * THICK * 0.6 + l * 0.035, 1.9)
		n += 1
	for i in range(n, BITS):
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), path[0]))


## How much of it is there, while somebody ties it. 1 is all of it.
func show_part(done: float) -> void:
	multimesh.visible_instance_count = -1 if done >= 1.0 else clampi(ceili(done * BITS), 1, BITS)


func _bit(i: int, from: Vector3, to: Vector3, thick: float) -> void:
	var along := to - from
	var far := maxf(along.length(), 0.001)
	along /= far
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	multimesh.set_instance_transform(i, Transform3D(Basis(side * thick, along * (far + THICK), side.cross(along) * thick), (from + to) * 0.5))
