class_name CatchNet
extends FloorPiece
## A floor piece made of net. Things that drift into it stay there until someone empties it. You can walk on it.

const ROOM := 6

var held: Array[Flotsam] = []

var _until_look := 0.0


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0 or held.size() >= ROOM:
		return
	_until_look = 0.2
	var drift := Drift.of(self)
	if drift == null:
		return
	for f in drift.near(global_position, 1.4):
		if f.state == Flotsam.State.ADRIFT and not f.is_bag() and Deck.cell_at(deck.to_local(f.global_position)) == cell:
			_catch(f)
			return


func _catch(f: Flotsam, quietly := false) -> void:
	var at := to_local(f.global_position)
	f.state = Flotsam.State.NETTED
	f.collision_layer = 0 # you empty the net, so it must not get in the way of looking at the net
	f.reparent(self)
	f.position = Vector3(clampf(at.x, -0.38, 0.38), -0.30 - f.sits_at * 0.3, clampf(at.z, -0.38, 0.38))
	f.reset_physics_interpolation()
	held.append(f)
	if not quietly:
		jolt(0.25)
		WorldSounds.play_at(&"catch", global_position, -17.0)


func prompt(_who: Player) -> String:
	return "Empty the net   (%d in it)" % held.size() if not held.is_empty() else "Nothing in the net yet"


func use(who: Player) -> void:
	if held.is_empty():
		return
	var room := who.pockets.spare()
	var left: Array[Flotsam] = []
	for f in held:
		if f.fits(room):
			f.give_to(who, held.find(f))
		else:
			f.refuse(who)
			left.append(f)
	held = left


func leaving() -> void:
	set_physics_process(false) # or it could catch one of them again on its way out and take it along
	var drift := Drift.of(self)
	for f in held:
		f.reparent(drift)
		f.let_go()
	held.clear()


## Resting lets time go by, so something may have drifted in.
func time_passes() -> void:
	var drift := Drift.of(self)
	for i in randi_range(1, 3):
		if drift and held.size() < ROOM:
			var f := drift.make()
			f.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
			_catch(f, true)


func pack() -> Dictionary:
	var out := []
	for f in held:
		out.append({"kind": f.kind, "loot": f.loot, "x": snappedf(f.position.x, 0.01), "z": snappedf(f.position.z, 0.01)})
	return {"held": out}


func unpack(d: Dictionary) -> void:
	var drift := Drift.of(self)
	for one: Dictionary in d.get("held", []):
		if drift and held.size() < ROOM:
			var f := drift.make_from(one)
			if f:
				f.global_position = to_global(Vector3(float(one.get("x", 0.0)), 0.0, float(one.get("z", 0.0))))
				_catch(f, true)
