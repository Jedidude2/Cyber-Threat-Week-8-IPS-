class_name Ghost
extends Node3D
## A drawing of a piece, hung in the air where it would go. Teal when it can go there, orange when it can't.
## It copies the look of the real thing from its scene, so new pieces need nothing extra.

var kind := &""
var seen_by := 1 ## the picture layer it is on. The drawing is only for whoever is building

var _sides: Array[Node3D] = [] # an edge guard hangs on every open side, so there is one copy for each
var _good := true


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Which piece to draw. "open" is the sides with no neighbour. Only a kind that hangs on them takes any notice.
func draw(what: StringName, open: Array[Vector2i]) -> void:
	if what != kind:
		kind = what
		for n in get_children():
			n.free()
		_sides.clear()
		var around: bool = Catalogue.RECIPES.get(what, {}).get("goes", &"") == &"round"
		for i in 4 if around else 1:
			var home := Node3D.new()
			add_child(home)
			_sides.append(home)
			_copy(what, home)
		_paint()
	if _sides.size() == 4:
		for i in 4:
			_sides[i].visible = i < open.size()
			if i < open.size():
				_sides[i].rotation.y = atan2(open[i].x, open[i].y)


## good: it can go here.
func colour(good: bool) -> void:
	if good != _good:
		_good = good
		_paint()


func _copy(what: StringName, home: Node3D) -> void:
	var parts: Array = Crowd.looks_of(what)[0].duplicate()
	if what.begins_with("doorway"): # with its door in it
		for one: Array in Crowd.looks_of(StringName("door" + what.trim_prefix("doorway")))[0]:
			parts.append([one[0], one[1], Transform3D(Basis.IDENTITY, Vector3(-Door.WIDE * 0.5, 0, 0)) * (one[2] as Transform3D)])
	for one: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = one[0]
		m.transform = one[2]
		m.layers = seen_by
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		home.add_child(m)


func _paint() -> void:
	var paint: ShaderMaterial = load("res://materials/%s.tres" % ("ghost" if _good else "ghost_no"))
	if _sides.size() == 4: # these hang below the edge, where the deck would hide them
		paint = paint.duplicate()
		paint.set_shader_parameter(&"nearer", 0.4)
	for home in _sides:
		for m: MeshInstance3D in home.get_children():
			m.material_override = paint
