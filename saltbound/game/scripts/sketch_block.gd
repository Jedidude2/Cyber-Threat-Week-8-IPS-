class_name SketchBlock
extends Carried
## A drawing block. Hold it up and a frame lies over the view. Keep the three marks of the place in the frame, hold the button,
## and a drawing of what you really see comes onto the paper line by line. See job_survey.gd and sketches.gd.

signal drawn_up(who: Player) ## the drawing is done

const HIGH := 0.56 ## of the height of the screen, for the frame. It is four wide and three high
const TAKES := 7.0 ## seconds to draw all of it
const EVERY := 0.12 ## seconds between two looks at the marks
const SIZE := Vector2i(512, 384)
const NEAR_ENOUGH := 5.5 ## metres that something may stand in front of a mark and still belong to it
const APART := 0.10 ## the marks have to be this far from each other, as a part of the frame

var wanted_by := 0 ## the number of the note it belongs to
var id := &"" ## the place to draw
var marks: Array[Dictionary] = [] ## {"called", "at": Callable} for each thing that has to be in the picture
var near := 14.0 ## metres from the middle of the place that are too close, and too far
var far := 120.0
var allows := Callable() ## allows.call(who) gives a reason why not now, or nothing

var up := 0.0 ## 1 while it is held up
var drawn := 0.0 ## 0 to 1
var seen: Array[bool] = [false, false, false] ## which of the marks are in the frame now
var spots: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] ## and where, from -1 to 1
var trouble := "" ## what is wrong with this view, in a few words
var drawing := false

var _was_drawing := false
var _until_look := 0.0
var _until_sound := 0.0
var _view: SubViewport = null
var _eye: Camera3D = null
var _paper: ShaderMaterial = null

@onready var sheet: MeshInstance3D = $PaperPaper


func _ready() -> void:
	super()
	precious = true
	process_physics_priority = -20 # before the hands, which would put it down when you want to hold it up
	_paper = (sheet.material_override as ShaderMaterial).duplicate()
	sheet.material_override = _paper
	_paper.set_shader_parameter(&"drawn", drawn)


## The one that belongs to this note, or null.
static func for_note(near_to: Node, note: int) -> SketchBlock:
	for thing in Loose.of(near_to).all():
		if thing is SketchBlock and (thing as SketchBlock).wanted_by == note:
			return thing as SketchBlock
	return null


func held_at() -> Transform3D:
	var low := Transform3D(Basis.from_euler(Vector3(-0.95, 0.0, 0.0)), Vector3(0.02, -0.46, -0.50))
	var high := Transform3D(Basis.from_euler(Vector3(-0.62, 0.0, 0.0)), Vector3(0.0, -0.335, -0.47))
	return low.interpolate_with(high, smoothstep(0.0, 1.0, up))


func pose() -> Array[Transform3D]:
	var at := held_at()
	var t := drawn * 40.0
	var pencil := Vector3(-0.12 + 0.24 * absf(fposmod(t * 0.37, 2.0) - 1.0), 0.08 - 0.15 * drawn + 0.012 * sin(t * 3.0), 0.05) if drawing else Vector3(0.20, -0.10, 0.03)
	return [at * Hands.at(pencil, Vector3(20, 25, 0)), at * Hands.at(Vector3(-0.17, -0.12, 0.02), Vector3(20, -30, 0))]


func grips() -> Array[StringName]:
	return [&"hold", &"cradle"]


## Not a thing to throw: this button draws while it is up, and puts it down when it isn't.
func used(who: Player) -> void:
	if up < 0.5:
		who.put_down()


func words(who: Player) -> String:
	var c := who.controls
	if up < 0.5:
		return "[%s]  hold it up      [%s]  put it down" % [c.button_name(&"aim"), c.button_name(&"use_tool")]
	if drawn >= 1.0:
		return "It's done"
	if trouble != "":
		return trouble
	return "Hold [%s] to draw     %d%%" % [c.button_name(&"use_tool"), floori(drawn * 100.0)]


func _physics_process(delta: float) -> void:
	super(delta)
	if state != State.HELD or not is_instance_valid(holder):
		up = 0.0
		drawing = false
		return
	var c := holder.controls
	c.take(&"aim", 0.3) # it is ours
	up = move_toward(up, 1.0 if c.held(&"aim") else 0.0, delta * 4.5)
	drawing = false
	if up < 0.9 or marks.is_empty() or drawn >= 1.0:
		_was_drawing = false
		return
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = EVERY
		_look()
	if c.held(&"use_tool") and trouble == "":
		if not _was_drawing:
			_take_picture()
		drawing = true
		_draw(delta)
	_was_drawing = drawing


## Which marks are in the frame, and is it a good view?
func _look() -> void:
	var cam := holder.camera
	var from := cam.global_position
	var tall := tan(deg_to_rad(cam.fov * 0.5)) * HIGH
	var wide := tall * 4.0 / 3.0
	var space := get_world_3d().direct_space_state
	var in_it := 0
	for i in marks.size():
		var at: Vector3 = (marks[i].at as Callable).call()
		var p := cam.global_transform.affine_inverse() * at
		seen[i] = false
		if p.z > -1.0:
			spots[i] = Vector2(9, 9)
			continue
		spots[i] = Vector2(p.x / -p.z / wide, p.y / -p.z / tall)
		if absf(spots[i].x) > 0.97 or absf(spots[i].y) > 0.97:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1))
		seen[i] = hit.is_empty() or (hit.position as Vector3).distance_to(at) < NEAR_ENOUGH
		in_it += int(seen[i])
	var middle: Vector2 = Places.ALL[id].at if Places.ALL.has(id) else Vector2.ZERO
	var how_far := middle.distance_to(Vector2(from.x, from.z))
	var why := str(allows.call(holder)) if allows.is_valid() else ""
	trouble = ""
	if why != "":
		trouble = why
	elif how_far > far:
		trouble = "Too far off. Go closer"
	elif how_far < near:
		trouble = "Too close. Move back"
	elif in_it < marks.size():
		for i in marks.size():
			if not seen[i]:
				trouble = "Get %s into the frame" % marks[i].called
				break
	elif _least_gap() < APART:
		trouble = "They stand in line from here. Go round a bit"


func _least_gap() -> float:
	var least := INF
	for i in marks.size():
		for k in range(i + 1, marks.size()):
			least = minf(least, (spots[i] - spots[k]).length())
	return least * 0.5


## One look through an eye of its own, at exactly what is in the frame.
func _take_picture() -> void:
	if _view == null:
		_view = SubViewport.new()
		_view.size = SIZE
		_view.msaa_3d = Viewport.MSAA_DISABLED
		_view.positional_shadow_atlas_size = 0
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		_eye = Camera3D.new()
		_view.add_child(_eye)
		_paper.set_shader_parameter(&"view", _view.get_texture())
	var cam := holder.camera
	_eye.cull_mask = cam.cull_mask & ~holder.own_layer
	_eye.fov = rad_to_deg(atan(tan(deg_to_rad(cam.fov * 0.5)) * HIGH) * 2.0)
	_eye.near = 0.3
	_eye.far = cam.far
	_eye.environment = cam.environment
	_eye.current = true
	_eye.global_transform = cam.global_transform
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw(delta: float) -> void:
	drawn = minf(drawn + delta / TAKES, 1.0)
	_paper.set_shader_parameter(&"drawn", drawn)
	Feel.hold(holder, &"saw", 0.12 + 0.10 * sin(drawn * 90.0))
	_until_sound -= delta
	if _until_sound <= 0.0:
		_until_sound = randf_range(0.5, 0.9)
		holder.sounds.play("sketch", -14.0)
	if drawn >= 1.0:
		holder.sounds.play("page", -8.0)
		holder.sounds.play("done", -12.0)
		Feel.play(holder, &"latch", 0.7)
		drawn_up.emit(holder)


## The picture itself, small, for the log book. Null while there is none, or nothing to see it with.
func picture() -> Image:
	if _view == null or DisplayServer.get_name() == "headless":
		return null
	var im := _view.get_texture().get_image()
	if im == null or im.is_empty():
		return null
	im.convert(Image.FORMAT_RGB8)
	im.resize(320, 240, Image.INTERPOLATE_LANCZOS)
	return im


func pack() -> Dictionary:
	return {"wanted_by": wanted_by, "drawn": snappedf(drawn, 0.01)}


func unpack(d: Dictionary) -> void:
	wanted_by = int(Saves.number(d, "wanted_by", 0, 0, 1e9))
	drawn = Saves.number(d, "drawn", 0.0, 0.0, 1.0)
	if _paper:
		_paper.set_shader_parameter(&"drawn", drawn)
