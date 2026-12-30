class_name SeaLid
extends Node3D
## A lid over a hold that only the sea can feel, so that the waves don't show inside it. Each person has a lid of their own. It lies
## at the top, and when somebody climbs down it stays just under their eyes. See shaders/sea_lid.gdshader.

@export var from := Vector3(-1, 0, -1) ## the corners of the hold, measured from the boat
@export var to := Vector3(1, 2, 1)
@export var mesh: Mesh
@export var paint: Material

var _lids: Dictionary[Player, MeshInstance3D] = {}


func _process(_delta: float) -> void:
	var people := get_tree().get_nodes_in_group(&"players")
	for who: Player in _lids.keys():
		if not is_instance_valid(who) or not people.has(who):
			if is_instance_valid(_lids[who]):
				_lids[who].queue_free()
			_lids.erase(who)
	for who: Player in people:
		if who.global_position.distance_to(global_position) > 60.0:
			if _lids.has(who):
				_lids[who].hide()
			continue
		if not _lids.has(who):
			_lids[who] = _make(who)
		var eye := to_local(who.camera.global_position)
		var down := eye.x > from.x and eye.x < to.x and eye.z > from.z and eye.z < to.z and eye.y > from.y and eye.y < to.y + 0.12
		_lids[who].position = Vector3((from.x + to.x) / 2.0, clampf(eye.y - 0.14, from.y + 0.05, to.y) if down else to.y, (from.z + to.z) / 2.0)
		_lids[who].show()


func _make(who: Player) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint
	m.scale = Vector3(to.x - from.x, 1.0, to.z - from.z)
	m.layers = who.own_layer
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	return m
