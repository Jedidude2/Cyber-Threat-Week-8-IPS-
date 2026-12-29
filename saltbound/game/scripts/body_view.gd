class_name BodyView
extends Control
## Your own body from the front, turning slowly, dressed in what you have on. The body itself is scenes/body.tscn, and it
## is drawn in a little room of its own, only while you look at it.

const SCENE := "res://scenes/body.tscn"
const TALL := 1.86 ## metres that fit in the picture
const TURN := 0.35 ## radians a second
const SHAPE: Array[Vector2] = [ # one half of a plain figure, from the neck down, for when there is no body
	Vector2(0.035, 0.800), Vector2(0.040, 0.780), Vector2(0.120, 0.762), Vector2(0.150, 0.735), Vector2(0.170, 0.640), Vector2(0.195, 0.520), Vector2(0.200, 0.455),
	Vector2(0.180, 0.440), Vector2(0.160, 0.460), Vector2(0.140, 0.560), Vector2(0.115, 0.660), Vector2(0.100, 0.560), Vector2(0.105, 0.470), Vector2(0.115, 0.400),
	Vector2(0.100, 0.240), Vector2(0.080, 0.050), Vector2(0.115, 0.015), Vector2(0.040, 0.010), Vector2(0.040, 0.060), Vector2(0.035, 0.240), Vector2(0.010, 0.420)]

var who: Player ## whose body it is

var _room: SubViewport
var _body: Body
var _worn := {}
var _turn := 0.0
var _asked := false


func _ready() -> void:
	resized.connect(_fit)
	visibility_changed.connect(_wake)
	_wake()


## worn: slot -> kind, as in Outfit.
func dress(worn: Dictionary) -> void:
	if worn != _worn:
		_worn = worn.duplicate()
		if _body:
			_body.dress(_worn)
		queue_redraw()


func _wake() -> void:
	var seen := is_visible_in_tree()
	if seen and not _asked and ResourceLoader.exists(SCENE) and DisplayServer.get_name() != "headless":
		_asked = true
		ResourceLoader.load_threaded_request(SCENE) # it is big, and the game must not stop for it
	if _room:
		_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
		_body.process_mode = Node.PROCESS_MODE_INHERIT if seen else Node.PROCESS_MODE_DISABLED
	set_process(seen)


func _make_room() -> void:
	_room = SubViewport.new()
	_room.own_world_3d = true
	_room.transparent_bg = true
	_room.msaa_3d = Viewport.MSAA_4X
	add_child(_room)
	_body = (ResourceLoader.load_threaded_get(SCENE) as PackedScene).instantiate() as Body
	_body.look = Looks.PLAYERS[who.number % Looks.PLAYERS.size()]
	_room.add_child(_body)
	_body.dress(_worn)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = TALL
	eye.position = Vector3(0.0, TALL * 0.485, -6.0) # it looks along -z, so this is in front of it
	eye.rotation.y = PI
	eye.near = 0.5
	eye.far = 12.0
	_room.add_child(eye)
	eye.current = true
	var sun := DirectionalLight3D.new() # a light of its own, so that you see it at night as well
	sun.light_color = Color(1.0, 0.90, 0.76)
	sun.light_energy = 1.3
	sun.rotation = Vector3(-0.60, PI + 0.65, 0.0)
	_room.add_child(sun)
	var pen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	pen.mesh = quad
	pen.material_override = load("res://materials/ink_outline.tres")
	pen.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
	_room.add_child(pen)
	var picture := TextureRect.new()
	picture.texture = _room.get_texture()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	_fit()
	_wake()


func _fit() -> void:
	if _room:
		var dots := get_tree().root.get_final_transform().get_scale().y * get_global_transform().get_scale().y
		_room.size = Vector2i((size * clampf(dots, 0.5, 2.0)).max(Vector2(8, 8)))
	queue_redraw()


func _process(delta: float) -> void:
	if _room == null and _asked and ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_LOADED:
		_make_room()
	_turn += TURN * delta
	if _body:
		_body.rotation.y = sin(_turn) * 1.1 # from side to side, so that you mostly see the front


func _draw() -> void:
	draw_style_box(_pocket(), Rect2(Vector2.ZERO, size))
	if _body:
		return
	var tall := size.y * 0.92
	var foot := Vector2(size.x * 0.5, size.y * 0.96)
	var line: PackedVector2Array = []
	for p in SHAPE:
		line.append(foot + Vector2(p.x, -p.y) * tall)
	for i in range(SHAPE.size() - 1, -1, -1):
		line.append(foot + Vector2(-SHAPE[i].x, -SHAPE[i].y) * tall)
	draw_colored_polygon(line, Color(Letters.PAPER, 0.16))
	line.append(line[0])
	draw_polyline(line, Letters.PAPER, 3.0, true)
	draw_circle(foot + Vector2(0, -0.880) * tall, tall * 0.072, Color(Letters.PAPER, 0.16))
	draw_arc(foot + Vector2(0, -0.880) * tall, tall * 0.072, 0.0, TAU, 40, Letters.PAPER, 3.0, true)
	var spots := {&"head": Vector2(0, 0.965), &"face": Vector2(0, 0.885), &"body": Vector2(0, 0.660), &"legs": Vector2(0, 0.330), &"feet": Vector2(0, 0.045), &"hands": Vector2(0.17, 0.450), &"back": Vector2(-0.13, 0.700), &"light": Vector2(0.11, 0.965)}
	for part: StringName in spots:
		if _worn.has(part):
			var big := tall * (0.20 if part in [&"body", &"legs"] else 0.13)
			var at := foot + Vector2(spots[part].x, -spots[part].y) * tall
			draw_texture_rect(Letters.picture(_worn[part]), Rect2(at - Vector2(big, big) * 0.5, Vector2(big, big)), false)


static var _dark: StyleBoxTexture

static func _pocket() -> StyleBoxTexture:
	if _dark == null:
		_dark = StyleBoxTexture.new()
		_dark.texture = Letters.sheet(&"ui_slot")
		_dark.set_texture_margin_all(30)
	return _dark
