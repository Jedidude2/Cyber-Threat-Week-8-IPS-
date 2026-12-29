extends "res://workshop/build_scenes.gd"
## Draws the icons from the game's own models, with its own light and pen, into assets/icons.
## Run:  ./build.sh icons      (needs a picture, so no --headless)
## or for a few of them:  godot --path game --script res://workshop/make_icons.gd -- rope axe
##
## Any script in workshop/build can add its own. Give it  static func icons() -> Dictionary  that looks like ICONS below.
## The thing can be a name from things.gd, a list of parts like the ones there, or a scene such as "res://scenes/pieces/grill.tscn".
## Parts that only an icon needs are models called icon_something in workshop/models.

const Things := preload("res://workshop/things.gd")
const FOLDER := "res://assets/icons/"
const BIG := 768 ## drawn this large, then shrunk
const SIZE := 128

const LINE := 0.030 ## how thick the ink round the whole shape is, as a part of the icon's width
const EDGE := 0.016 ## and the paper outside it

## name: [thing, turn, tilt, roll, how thick the pen is], and then the size of the thing if it needs to be fatter to read when small
const ICONS := {
	"timber": ["icon_timber", 28.0, 34.0, 0.0, 5.0],
	"plastic": ["icon_plastic", 24.0, 20.0, 0.0, 4.0],
	"rope": ["icon_rope", 20.0, 48.0, 0.0, 5.0],
	"scrap": ["icon_scrap", 14.0, 16.0, 0.0, 5.0],
	"floor": ["floor", 32.0, 26.0, 0.0, 4.0],
	"still": ["still", 26.0, 14.0, 0.0, 4.0],
	"spear": ["spear", 90.0, 62.0, -46.0, 4.0, Vector3(3.4, 3.4, 0.72)],
	"net": ["net", 32.0, 40.0, 0.0, 1.0],
	"guard": ["guard", 28.0, 8.0, 0.0, 4.0],
	"locker": ["locker", 28.0, 22.0, 0.0, 4.0],
	"bunk": ["bunk", 28.0, 22.0, 0.0, 4.0],
	"hook": ["hook", 62.0, 12.0, -44.0, 4.0, Vector3(1.25, 1.25, 1.0)],
	"hammer": ["hammer", 90.0, 6.0, -42.0, 4.0, Vector3(1.3, 1.3, 1.0)],
	"water": ["icon_drop", 0.0, 4.0, 0.0, 4.0],
	"health": ["icon_heart", 14.0, 6.0, 0.0, 4.0],
}

var _room: SubViewport
var _eye: Camera3D
var _sun: DirectionalLight3D
var _pen: ShaderMaterial
var _desk: SubViewport
var _finish: ShaderMaterial


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	sky_turn = 0.0
	find_parts()
	make_paint()
	ask(&"paint", [self])
	# Dark things are lost at this size, so these are a shade brighter here.
	for change: Array in [["iron", Color(0.92, 0.92, 0.92)], ["tyre", Color(3.2, 3.2, 3.3)], ["wood", Color(1.35, 1.3, 1.2)], ["rope", Color(1.2, 1.2, 1.15)]]:
		(paint[change[0]] as ShaderMaterial).set_shader_parameter("tint", change[1])
	_run.call_deferred()


func _run() -> void:
	_set_up()
	var all := ICONS.duplicate()
	for part in parts:
		if part.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == &"icons"):
			all.merge(part.call(&"icons"))
	var only := OS.get_cmdline_user_args()
	for title: String in all:
		if not only.is_empty() and title not in only:
			continue
		var plan: Array = all[title]
		var thing := _make(plan[0])
		if plan.size() > 5:
			thing.scale = plan[5]
		_pen.set_shader_parameter("width", plan[4])
		var holes := title == "net" # paper shows through the holes of a net, not ink
		_finish.set_shader_parameter("line", 0.009 if holes else LINE)
		_finish.set_shader_parameter("edge", 0.034 if holes else EDGE)
		_room.add_child(thing)
		_frame(thing, plan[1], plan[2], plan[3])
		for i in 3:
			await RenderingServer.frame_post_draw
		var picture := _desk.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.save_png(FOLDER + title + ".png")
		thing.free()
	print("icons drawn: ", all.size() if only.is_empty() else only.size())
	quit()


func _make(what: Variant) -> Node3D:
	if what is String and (what as String).begins_with("worn:"):
		return _worn((what as String).trim_prefix("worn:"))
	if what is String and (what as String).begins_with("res://"):
		var scene: Node3D = (load(what) as PackedScene).instantiate()
		for n: Node in scene.find_children("*", "", true, false) + [scene]:
			n.set_script(null) # it only has to look like itself
		return scene
	return Things.make(self, what)


## Something to wear, without anybody in it. Of gloves there is only one, so that it is not two dots far apart.
func _worn(kind: String) -> Node3D:
	var body: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
	body.call(&"wear", Looks.PLAYERS[0])
	var bones: Node = body.get("bones")
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var title := String(m.name).trim_suffix("_R").trim_suffix("_L")
		if m.get_parent() != bones or not title.begins_with(kind) or (kind.ends_with("gloves") and String(m.name).ends_with("_L")):
			m.free()
		else:
			m.show()
	body.set_script(null)
	return body


func _set_up() -> void:
	root.get_node(^"Weather").process_mode = Node.PROCESS_MODE_DISABLED # or it would put the sun back where it is at this hour
	_room = SubViewport.new()
	_room.size = Vector2i(BIG, BIG)
	_room.own_world_3d = true
	_room.transparent_bg = true
	_room.msaa_3d = Viewport.MSAA_4X
	_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_room)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.88, 0.70)
	_sun.light_energy = pow(1.7, 1.0 / 2.2)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 40.0
	_room.add_child(_sun)
	_eye = Camera3D.new()
	_eye.fov = 22.0
	_eye.near = 0.2
	_eye.far = 200.0
	_room.add_child(_eye)
	_eye.make_current()
	var pen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	pen.mesh = quad
	_pen = (paint["ink"] as ShaderMaterial).duplicate() as ShaderMaterial
	pen.material_override = _pen
	pen.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	_room.add_child(pen)
	_desk = SubViewport.new()
	_desk.size = Vector2i(SIZE, SIZE)
	_desk.transparent_bg = true
	_desk.disable_3d = true
	_desk.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_desk)
	var sheet := ColorRect.new()
	sheet.size = Vector2(SIZE, SIZE)
	_finish = ShaderMaterial.new()
	_finish.shader = load("res://workshop/icon.gdshader")
	_finish.set_shader_parameter("picture", _room.get_texture())
	sheet.material = _finish
	_desk.add_child(sheet)


## Points the camera at the thing and backs off until all of it fits.
func _frame(thing: Node3D, turn: float, tilt: float, roll: float) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(-tilt), deg_to_rad(turn), 0)) * Basis(Vector3.BACK, deg_to_rad(roll))
	var points := PackedVector3Array()
	for m: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree():
			continue
		var to_room := m.global_transform
		for p in m.mesh.get_faces():
			points.append(b.inverse() * (to_room * p)) # as the camera sees it
	var low := points[0]
	var high := points[0]
	for p in points:
		low = low.min(p)
		high = high.max(p)
	var middle := (low + high) * 0.5
	var room := tan(deg_to_rad(_eye.fov * 0.5)) * 0.87 # the rest is for the ink line
	var back := 0.0
	for p in points:
		back = maxf(back, p.z + maxf(absf(p.x - middle.x), absf(p.y - middle.y)) / room)
	_eye.global_transform = Transform3D(b, b * Vector3(middle.x, middle.y, back))
	# the light always comes over your left shoulder, whichever way the thing is turned
	var level := b * Basis(Vector3.BACK, deg_to_rad(-roll))
	var from := (level * Vector3(-0.45, 0.62, 0.64)).normalized()
	_sun.basis = Basis.looking_at(-from)
	RenderingServer.global_shader_parameter_set(&"sun_direction", from)
