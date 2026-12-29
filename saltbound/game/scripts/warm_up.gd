class_name WarmUp
extends Node3D
## Draws one of everything for a moment as the game starts, too small to see and behind a black screen.
##
## The first time something new is drawn the graphics card has to get ready for it. In a browser that can stop the game
## for half a second, just as you put your first net down, so it is better to get it over with before anyone is playing.
## Each kind of paint has to be made ready four times: with the lantern's light on it and without, above water and below.
## ./test.sh hitch  shows whether anything was forgotten.

const FOLDERS: Array[String] = ["pieces", "adrift", "house", "catch", "loose", "treasure"] ## everything in these is drawn once
const PICTURES := 2 ## how many pictures to draw it in, each way
const ANYWHERE := 9999.0 ## makes it count as in view, and in the light, wherever it is
const AHEAD := 25.0 ## metres in front of the camera, well out of the lantern's light

static var _kept: Dictionary[String, Resource] = {} # or the graphics card would forget them all again

var _lit := Node3D.new()
var _unlit := Node3D.new()
var _seen := {} # kinds of paint that have had their turn

@onready var world: World = get_parent()


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not _kept.is_empty(): # nothing to draw, or it has been done
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS # in a browser the game stands still behind the title page
	world.hud.fader.modulate.a = 1.0
	await get_tree().process_frame # nothing may be added to the world while it is still being put together
	add_child(_lit)
	world.player.camera.add_child(_unlit)
	_unlit.position = Vector3(0.0, 0.0, -AHEAD)
	for home: Node3D in [_lit, _unlit]:
		home.scale = Vector3.ONE * 0.001
	_copy(world) # the island, the hands, the mast. Any of it may first be seen from somewhere darker, or brighter
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory("res://scenes/%s" % folder):
			if file.ends_with(".tscn"):
				_copy_scene("res://scenes/%s/%s" % [folder, file])
	var boards := _keep("res://assets/models/deck_a.obj") as Mesh
	for paint: String in ["ghost", "ghost_no"]:
		_show(boards, _keep("res://materials/%s.tres" % paint))
	# These are drawn many at a time, which is different again. Bursts give each bit a colour of its own.
	_show_many(_keep("res://scenes/bits/drops.res") as Mesh, null, true, true)
	_show_many(_keep("res://scenes/bits/chips.res") as Mesh, null, true, true)
	_show_many(_keep("res://scenes/bits/dust.res") as Mesh, null, true, true)
	for i in PICTURES:
		await get_tree().process_frame
	var hud := world.hud
	world.set_process(false) # they would put this back to how it should be
	hud.set_process(false)
	world.player.camera.environment = world.below
	(hud.hurt.material as ShaderMaterial).set_shader_parameter(&"amount", 0.01)
	hud.under.show()
	hud.hurt.show()
	for i in PICTURES + 1:
		await get_tree().process_frame
	world.set_process(true)
	hud.set_process(true)
	world.player.camera.environment = null
	_unlit.queue_free()
	queue_free()
	hud.fade(0.0, 0.5)


func _copy_scene(path: String) -> void:
	var real: Node = (_keep(path) as PackedScene).instantiate()
	_copy(real)
	real.free()


## Only what can be seen. A copy of the whole thing would start to work, and catch fish.
func _copy(from: Node) -> void:
	for n: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		if n.mesh and not _had(n.mesh, n, "one"):
			_show(n.mesh, n.material_override, n)
	for n: MultiMeshInstance3D in from.find_children("*", "MultiMeshInstance3D", true, false):
		var many := n.multimesh
		if many and many.mesh and not _had(many.mesh, n, "many %s %s" % [many.use_colors, many.use_custom_data]):
			_show_many(many.mesh, n.material_override, many.use_colors, many.use_custom_data, n.cast_shadow)
	for n: GeometryInstance3D in from.find_children("*", "GeometryInstance3D", true, false): # words, pictures and bursts
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) and not _had_other(n):
			for home: Node3D in [_lit, _unlit]:
				var other := n.duplicate(0) as GeometryInstance3D # without its script
				other.visible = true
				if other is CPUParticles3D or other is GPUParticles3D:
					other.set(&"emitting", true)
				_put(other, home)


func _had_other(n: GeometryInstance3D) -> bool:
	var kind := [n.get_class(), n.material_override, n.get(&"mesh"), n.get(&"draw_pass_1"), n.get(&"texture"), n.get(&"billboard"), n.get(&"shaded"), n.get(&"alpha_cut"), n.get(&"no_depth_test")]
	if _seen.has(kind):
		return true
	_seen[kind] = true
	return false


## One of each kind is enough: the same paint on the same sort of mesh.
func _had(mesh: Mesh, n: GeometryInstance3D, how: String) -> bool:
	var kind := [how, n.cast_shadow, n.material_override, n.material_overlay]
	for i in mesh.get_surface_count():
		kind.append((mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else -1)
		kind.append(mesh.surface_get_material(i))
		kind.append((n as MeshInstance3D).get_surface_override_material(i) if n is MeshInstance3D else null)
	if _seen.has(kind):
		return true
	_seen[kind] = true
	return false


static func _keep(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


func _show(mesh: Mesh, paint: Material, like: MeshInstance3D = null) -> void:
	for home: Node3D in [_lit, _unlit]:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = paint
		if like:
			m.material_overlay = like.material_overlay
			m.cast_shadow = like.cast_shadow
			for i in like.get_surface_override_material_count():
				m.set_surface_override_material(i, like.get_surface_override_material(i))
		_put(m, home)


func _show_many(mesh: Mesh, paint: Material, coloured: bool, more: bool, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> void:
	for home: Node3D in [_lit, _unlit]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = coloured
		many.use_custom_data = more
		many.mesh = mesh
		many.instance_count = 1
		many.set_instance_transform(0, Transform3D.IDENTITY)
		var m := MultiMeshInstance3D.new()
		m.multimesh = many
		m.material_override = paint
		m.cast_shadow = shadow
		_put(m, home)


func _put(m: GeometryInstance3D, home: Node3D) -> void:
	if home == _lit:
		m.extra_cull_margin = ANYWHERE
	home.add_child(m)
