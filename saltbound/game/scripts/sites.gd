class_name Sites
extends Node3D
## The five new places at sea, two more wrecks and the bell buoys, and what has been done at them: lockers that were emptied, the
## radio mast that was put up, how long the lamp of the drowned light will burn. Each place is a child named after its name in
## places.gd, such as Light. Its marked spots are under Spots.  Sites.of(node).spot(&"light", "Gallery")

signal changed
signal carried_on ## a saved game has been put back

const KEPT_AS := "sites"

var taken: Array[String] = [] ## lockers, tins and chests that somebody has been at
var mast_up := false ## the radio mast on the drowned light stands again
var lamp_until := -1.0 ## hours since the first midnight. The lamp of the drowned light burns until then
var washed_on := -1 ## the last day that the sea left something on the vanishing sandbar

var _until_air := 3.0


## The note of this job names the wrong place, and nobody has found out yet. Then what we know about the right one is not for telling.
static func told_wrong(job: Job) -> bool:
	return str(job.offer.get("twist", "")) == "wrong" and job.twist != null and not job.twist.get(&"known")


static func of(node: Node) -> Sites:
	return node.get_tree().get_first_node_in_group(&"sites") as Sites


func _enter_tree() -> void:
	add_to_group(&"sites")
	add_to_group(&"kept")


## Air still comes up out of the plane now and then, so that you know there is more of her under the tail.
func _physics_process(delta: float) -> void:
	_until_air -= delta
	if _until_air > 0.0:
		return
	_until_air = randf_range(4.0, 9.0)
	var at := spot(&"plane", "Cabin").origin
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(at) < 60.0:
			Bubbles.let_out(self, at + Vector3(randf_range(-0.6, 0.6), 0.6, randf_range(-0.6, 0.6)), randf_range(0.3, 0.9))
			return


## The place itself, or null.
func place(id: StringName) -> Node3D:
	return get_node_or_null(NodePath(String(id).to_pascal_case())) as Node3D


## Where a marked spot is just now. Its z points out from the wall and its y up.
func spot(id: StringName, title: String) -> Transform3D:
	var m := mark(id, title)
	if m:
		return m.global_transform
	var it := place(id)
	return it.global_transform if it else Transform3D.IDENTITY


func mark(id: StringName, title: String) -> Node3D:
	var it := place(id)
	return it.find_child(title, true, false) as Node3D if it else null


## Hours since the first midnight.
static func now() -> float:
	return Weather.day * 24.0 + Weather.hour


func lamp_burns() -> bool:
	return now() < lamp_until


func take(what: String) -> void:
	if not taken.has(what):
		taken.append(what)
	keep()


func keep() -> void:
	changed.emit()
	var world := get_parent() as World
	if world:
		world.saves.soon()


func pack() -> Dictionary:
	return {"taken": taken.duplicate(), "mast_up": mast_up, "lamp_until": snappedf(lamp_until, 0.01), "washed_on": washed_on}


func unpack(d: Dictionary) -> void:
	taken.clear()
	for one: Variant in Saves.list(d, "taken").slice(0, 60):
		if one is String:
			taken.append(one)
	mast_up = Saves.yes(d, "mast_up")
	lamp_until = Saves.number(d, "lamp_until", -1.0, -1.0, 1e7)
	washed_on = int(Saves.number(d, "washed_on", -1, -1, 1e6))
	changed.emit()
	carried_on.emit()
