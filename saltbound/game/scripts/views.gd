class_name Views
extends Node
## Two people on one screen: a picture for each, side by side or one above the other, with a line of ink between them.
##
## This is there only while two people play. With one player there is nothing here at all, and the game draws straight to
## the window as it always did. Whichever way it is drawn, who.camera is the camera of that person's own picture, and
## who.camera.unproject_position() gives a place on that person's own screen, which is who.hud.
##
## Anything that has to follow a camera, such as rain, needs one for each person, on who.own_layer.

const LINE := 6.0 ## how wide the line of ink is, on a screen 1080 lines high
const SMALLER := 0.82 ## how big things look side by side, next to one player on the whole screen. It shows more to the left and right
const SHADOWS := 50.0 ## metres that shadows reach, instead of the usual 90. How they are drawn stays the same, or every kind of
	## paint would have to be made ready again just as somebody joins, and the picture would stop for that

var world: World

var _seats: Array[Dictionary] = [] # for each person: who, view, eye, sea
var _sheet: Control
var _inks: Array[ShaderMaterial] = []
var _shadows_were := 0.0
var _lift := 0.0 # how much higher your hands are held, so that a low picture doesn't cut them off


func _ready() -> void:
	name = "Views"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 30 # after the hands
	var root := get_tree().root
	_sheet = Control.new()
	_sheet.name = "Pictures"
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # each dot of a picture is a dot of the screen
	_sheet.draw.connect(_draw_pictures)
	world.get_node(^"Screen").add_child(_sheet)
	world.get_node(^"Screen").move_child(_sheet, 0)
	for who in world.players:
		_seats.append(_seat(who))
	for pen: String in ["InkOutline", "InkLeaves"]:
		_inks.append((world.get_node(pen) as MeshInstance3D).material_override as ShaderMaterial)
	var sun := world.sun
	_shadows_were = sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = SHADOWS
	root.disable_3d = true
	root.audio_listener_enable_3d = false # each picture has its own ears. A sound is as loud as it is to whoever is closer
	root.size_changed.connect(_fit)
	Settings.changed.connect(_fit)
	Settings.apply() # with two pictures to draw, each is a little simpler


func _exit_tree() -> void:
	var root := get_tree().root
	root.disable_3d = false
	root.audio_listener_enable_3d = true
	for ink in _inks:
		ink.set_shader_parameter(&"part", 1.0)
	if is_instance_valid(world.sun) and _shadows_were > 0.0:
		world.sun.directional_shadow_max_distance = _shadows_were
	for seat in _seats:
		if is_instance_valid(seat.who):
			(seat.who as Player).look_through(null)
			if is_instance_valid((seat.who as Player).hud):
				(seat.who as Player).hud.fill(Rect2())
		if is_instance_valid(seat.sea):
			(seat.sea as Ocean).belong_to(null)
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	Settings.apply.call_deferred() # once these pictures are gone


func _seat(who: Player) -> Dictionary:
	var view := SubViewport.new()
	view.name = "View%d" % (who.number + 1)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.gui_disable_input = true
	view.handle_input_locally = false
	view.audio_listener_enable_3d = true
	view.add_to_group(&"views")
	var eye := Camera3D.new()
	eye.name = "Eye"
	view.add_child(eye)
	add_child(view)
	eye.make_current()
	who.look_through(eye)
	var sea := world.get_node(^"Ocean") as Ocean
	if who.number > 0: # the water follows a camera, so there is a sheet of it for each
		sea = sea.twin()
		world.add_child(sea)
	sea.belong_to(who)
	return {"who": who, "view": view, "eye": eye, "sea": sea}


## Cuts the window in two.
func _fit() -> void:
	var root := get_tree().root
	var dots := root.size # of the screen
	var room := root.get_visible_rect().size # the same in the units that the HUD is laid out in
	var unit := dots.x / maxf(room.x, 1.0)
	var line := maxi(roundi(LINE * unit), 2)
	var low := Settings.split == Settings.STACKED
	for i in _seats.size():
		var part := Rect2i(Vector2i.ZERO, dots)
		if low:
			part.size.y = maxi((dots.y - line) / 2, 2)
			part.position.y = i * (dots.y - part.size.y)
		else:
			part.size.x = maxi((dots.x - line) / 2, 2)
			part.position.x = i * (dots.x - part.size.x)
		var place := Rect2(Vector2(part.position) / unit, Vector2(part.size) / unit)
		var view := _seats[i].view as SubViewport
		view.size = part.size
		view.size_2d_override = Vector2i(place.size.round())
		_seats[i]["place"] = place
		var who := _seats[i].who as Player
		var part_of_it := float(part.size.y) / dots.y
		(_seats[i].eye as Camera3D).fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(who.head.fov * 0.5)) * (part_of_it if low else 1.0 / SMALLER)))
		if who.hud:
			who.hud.fill(place)
	for ink in _inks:
		ink.set_shader_parameter(&"part", 0.5 if low else 1.0)
	_lift = 0.06 if low else 0.0
	_sheet.queue_redraw()


func _process(_delta: float) -> void:
	if _lift > 0.0 and not get_tree().paused:
		for seat in _seats:
			(seat.who as Player).hands.position.y += _lift


func _draw_pictures() -> void:
	_sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Hud.INK) # what is left between the pictures is the line
	for seat in _seats:
		if seat.has("place"):
			_sheet.draw_texture_rect((seat.view as SubViewport).get_texture(), seat.place, false)
