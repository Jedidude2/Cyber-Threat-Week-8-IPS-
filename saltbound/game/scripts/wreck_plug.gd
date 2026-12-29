class_name WreckPlug
extends Find
## The end of the yellow cable that has been pulled out of its socket. It is still tied to the ship by its lead, so it can't be
## carried off. Swim it back to the socket and push it in.

const LEAD := 5.6 ## metres, by way of the door
const POINTS := 14
const DOOR := Vector3(-0.90, 7.75, -13.55) ## the lead goes through the mess door

@export var hook := Vector3.ZERO ## where the lead comes out of the wall, on the stern

var stern: Node3D = null

var _rest := Transform3D.IDENTITY
var _line := PackedVector3Array()
var _until_draw := 0.0

@onready var _lead := $Lead as MeshInstance3D


func _ready() -> void:
	super()
	remove_from_group(&"loose") # the wreck looks after it. See wreck.gd
	_lead.top_level = true
	_lead.global_transform = Transform3D.IDENTITY
	_lead.mesh = ImmediateMesh.new()
	_rest = global_transform
	lie_here(_rest)


func pose() -> Array[Transform3D]:
	return [Hands.at(Vector3(0.20, -0.20, -0.46), Vector3(24, 12, 0)), Hands.AWAY]


func grips() -> Array[StringName]:
	return [&"thick", &"none"]


func held_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.42, 0.2, 0.0)), Vector3(0.20, -0.20, -0.52))


func used(who: Player) -> void:
	who.put_down()


func words(who: Player) -> String:
	return "[%s]  let go" % who.controls.button_name(&"aim")


func _path() -> PackedVector3Array:
	var here := stern.global_transform.affine_inverse() * (global_transform * Vector3(0, 0, 0.12))
	var out := PackedVector3Array([hook])
	if here.x < DOOR.x + 0.2:
		out.append(DOOR)
	out.append(here)
	return out


func _process(delta: float) -> void:
	super(delta)
	if stern == null:
		return
	var path := _path()
	var long := 0.0
	for i in path.size() - 1:
		long += path[i].distance_to(path[i + 1])
	if state == State.HELD and long > LEAD and is_instance_valid(holder):
		var who := holder
		who.say("The cable won't reach any further", 2.5)
		who.sounds.play("tug", -10.0)
		Feel.play(who, &"bump", 0.7)
		var back := (stern.global_transform * path[path.size() - 2] - global_position).normalized()
		who.hand_over()
		let_go(global_transform.translated(back * 0.5), back * 1.5)
	elif state == State.LOOSE and long > LEAD + 1.0: # it slipped through something. Its lead pulls it home
		lie_here(_rest)
	_until_draw -= delta
	if _until_draw <= 0.0:
		_until_draw = 0.0 if state == State.HELD else 0.15
		_draw(path, maxf(LEAD - long, 0.0))


func _draw(path: PackedVector3Array, spare: float) -> void:
	var m := _lead.mesh as ImmediateMesh
	m.clear_surfaces()
	if not get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(global_position) < 40.0):
		return
	_line.clear()
	for i in path.size() - 1:
		for k in POINTS / (path.size() - 1) + 1:
			var t := float(k) / float(POINTS / (path.size() - 1))
			var p := path[i].lerp(path[i + 1], t)
			p.y = maxf(p.y - sin(t * PI) * minf(spare * 0.45, 0.9), 7.55) # it hangs, and lies on the floor
			_line.append(stern.global_transform * p)
	const R := 0.030
	const SIDES := 6
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _lead.material_override)
	for i in _line.size() - 1:
		var along := (_line[i + 1] - _line[i]).normalized() if _line[i + 1].distance_to(_line[i]) > 0.001 else Vector3.FORWARD
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		for s in SIDES + 1:
			var a := TAU * s / SIDES
			var out := side * cos(a) + up * sin(a)
			for j in 2:
				m.surface_set_normal(out)
				m.surface_set_color(Color(0.98, 0.74, 0.06, 0.35))
				m.surface_set_uv(Vector2(0.5, 0.5))
				m.surface_add_vertex(_line[i + j] + out * R)
	m.surface_end()
