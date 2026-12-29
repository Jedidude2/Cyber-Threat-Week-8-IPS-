class_name SeaFloor
extends Node3D
## Rocks, weed and coral all over the open sea bed. They are laid out round whoever is under water, out of a small stock of
## patches, and always the same way in the same place.

const CELL := 13.0 ## metres between patches
const SIGHT := 40.0 ## how far off they still show
const DOWN := -11.0
const BARE := 0.20 ## this part of the bottom stays plain sand
const SPARE := 7.0 ## how far patches keep from the places in the world

@export var patches: Array[PackedScene]

var _stock: Array[Array] = [] # for each kind, the patches that are not in use
var _laid: Dictionary[Vector2i, Node3D] = {}
var _kinds: Dictionary[Vector2i, int] = {}
var _around: Array[Vector2i] = [] # where the players were when we last looked
var _wait := 0.0


func _ready() -> void:
	for i in patches.size():
		_stock.append([])


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var around: Array[Vector2i] = []
	for p: Node3D in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.y < 0.6: # from up on deck the bottom can't be seen
			around.append(cell_of(p.global_position.x, p.global_position.z))
	if around == _around:
		return
	_around = around
	lay_out()


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Puts out the patches that anybody could see and takes in the rest.
func lay_out() -> void:
	var wanted: Dictionary[Vector2i, bool] = {}
	var reach := ceili(SIGHT / CELL)
	for me in _around:
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				if Vector2(x, z).length() * CELL < SIGHT + CELL * 0.5:
					wanted[me + Vector2i(x, z)] = true
	for cell: Vector2i in _laid.keys():
		if not wanted.has(cell):
			var old := _laid[cell]
			_laid.erase(cell)
			old.hide()
			_stock[old.get_meta(&"kind")].append(old)
	for cell in wanted:
		if _laid.has(cell):
			continue
		var kind := kind_at(cell)
		if kind < 0:
			continue
		var patch: Node3D = _stock[kind].pop_back()
		if patch == null:
			patch = patches[kind].instantiate()
			patch.set_meta(&"kind", kind)
			add_child(patch)
		var how := _dice(cell, 7)
		patch.transform = Transform3D(Basis(Vector3.UP, how.randf() * TAU).scaled(Vector3.ONE * how.randf_range(0.85, 1.12)), middle(cell))
		patch.show()
		_laid[cell] = patch


## Where the patch of a cell lies.
static func middle(cell: Vector2i) -> Vector3:
	var how := _dice(cell, 3)
	return Vector3((cell.x + how.randf_range(0.32, 0.68)) * CELL, DOWN, (cell.y + how.randf_range(0.32, 0.68)) * CELL)


## Which patch belongs here, or -1 for bare sand.
func kind_at(cell: Vector2i) -> int:
	if _kinds.has(cell):
		return _kinds[cell]
	var kind := -1
	var how := _dice(cell, 1)
	var at := middle(cell)
	if how.randf() > BARE and not Places.close_to_any(at.x, at.z, SPARE) and _is_flat(at):
		kind = how.randi() % patches.size()
	_kinds[cell] = kind
	return kind


## Nothing on slopes that belong to an island or a reef.
func _is_flat(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for a in 6:
		var p := at + (Vector3.ZERO if a == 5 else Vector3(cos(a * TAU / 5.0), 0.0, sin(a * TAU / 5.0)) * 6.5)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 0.0, p.z), Vector3(p.x, DOWN - 1.0, p.z), 16)
		var hit := space.intersect_ray(ray)
		if hit and (hit.position as Vector3).y > DOWN + 0.25:
			return false
	return true


static func _dice(cell: Vector2i, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(cell.x, cell.y, salt))
	return r
