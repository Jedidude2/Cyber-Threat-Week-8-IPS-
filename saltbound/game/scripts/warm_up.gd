class_name WarmUp
extends Node3D
## Draws one of everything for a moment as the game starts, too small to see and behind a black screen.
##
## The first time something new is drawn the graphics card has to get ready for it. In a browser that can stop the game
## for half a second, just as you put your first net down, so it is better to get it over with before anyone is playing.
## Each kind of paint has to be made ready four times: with the lantern's light on it and without, above water and below.
## There are hundreds of them, so it goes in small lots with a line of words that says how far it is. The lots get bigger by
## themselves on a quick computer, or when the graphics card still knows them all from last time. Somebody who has watched
## that for a while may start without the rest.
## ./test.sh hitch  shows whether anything was forgotten.

const FOLDERS: Array[String] = ["pieces", "adrift", "house", "catch", "loose", "treasure", "jobs"] ## everything in these is drawn once
const PICTURES := 2 ## how many pictures to draw it in, each way
const LOT := 6 ## how many things to draw in the first lot
const QUICK := 110 ## milliseconds longer than with nothing new. After a quicker lot than this, the next one is twice as big
const SLOW := 380 ## and after a slower one it is half as big, or the words on the screen would hardly move
const PATIENCE := 20.0 ## seconds that somebody watches the words before any button starts the game without the rest
const ANYWHERE := 9999.0 ## makes it count as in view, and in the light, wherever it is
const AHEAD := 25.0 ## metres in front of the camera, well out of the lantern's light

static var at_work := false ## the screen is still black, so nothing should happen yet
static var _kept: Dictionary[String, Resource] = {} # or the graphics card would forget them all again

var _lit := Node3D.new()
var _unlit := Node3D.new()
var _seen := {} # kinds of paint that have had their turn
var _waiting: Array[Array] = [] # what is still to be drawn: the thing, and whose child it becomes
var _words := Label.new()
var _watched := 0.0 # for how many seconds somebody has been able to see the words
var _enough := false

@onready var world: World = get_parent()


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not _kept.is_empty(): # nothing to draw, or it has been done
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS # in a browser the game stands still behind the title page
	at_work = true
	var hud := world.hud
	hud.fader.modulate.a = 1.0
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_size_override(&"font_size", 30)
	_words.add_theme_color_override(&"font_color", Color(0.93, 0.88, 0.76))
	hud.fader.add_child(_words)
	_say(0.0)
	await get_tree().process_frame # nothing may be added to the world while it is still being put together
	add_child(_lit)
	world.player.camera.add_child(_unlit)
	_unlit.position = Vector3(0.0, 0.0, -AHEAD)
	for home: Node3D in [_lit, _unlit]:
		home.scale = Vector3.ONE * 0.001
	_copy(world) # the island, the hands, the mast. Any of it may first be seen from somewhere darker, or brighter
	var since := Time.get_ticks_msec()
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory("res://scenes/%s" % folder):
			if file.ends_with(".tscn"):
				_copy_scene("res://scenes/%s/%s" % [folder, file])
				if Time.get_ticks_msec() - since > QUICK:
					await get_tree().process_frame
					since = Time.get_ticks_msec()
	var boards := _keep("res://assets/models/deck_a.obj") as Mesh
	for paint: String in ["ghost", "ghost_no"]:
		_show(boards, _keep("res://materials/%s.tres" % paint))
	# These are drawn many at a time, which is different again. Bursts give each bit a colour of its own.
	_show_many(_keep("res://scenes/bits/drops.res") as Mesh, null, true, true)
	_show_many(_keep("res://scenes/bits/chips.res") as Mesh, null, true, true)
	_show_many(_keep("res://scenes/bits/dust.res") as Mesh, null, true, true)
	_show_many(_keep("res://scenes/bits/air_bubble.res") as Mesh, null, true, true)
	world.set_process(false) # they would put the light back to how it should be
	hud.set_process(false)
	(hud.hurt.material as ShaderMaterial).set_shader_parameter(&"amount", 0.01)
	await _draw([])
	var usual := await _draw([]) # how long it takes on this computer with nothing new in it
	var all := _waiting.size()
	_waiting.reverse() # lots are taken off the end. What you see first, the sea, your hands and the island, goes first
	var lot := LOT
	var page: Variant = JavaScriptBridge.get_interface("document") if OS.has_feature("web") else null
	while not _waiting.is_empty() and not _enough:
		var now := _waiting.slice(maxi(0, _waiting.size() - lot))
		_waiting.resize(_waiting.size() - now.size())
		var took := await _draw(now)
		var longer := took - usual
		if page == null or page.body.className == "playing": # the title page is not in front of it any more
			_watched += took / 1000.0
		if longer < maxi(QUICK, usual):
			lot *= 2
		elif longer > maxi(SLOW, usual * 2):
			lot = maxi(lot / 2, 4)
		_say(1.0 - float(_waiting.size()) / all)
	world.player.camera.environment = null
	hud.under.hide()
	hud.hurt.hide()
	if not _enough:
		await _open_the_bag()
	world.set_process(true)
	hud.set_process(true)
	_words.queue_free()
	_unlit.queue_free()
	queue_free()
	at_work = false
	hud.fade(0.0, 0.5)


func _input(event: InputEvent) -> void:
	if _watched > PATIENCE and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		_enough = true
		get_viewport().set_input_as_handled()


## The person on the page for clothes stands in a light of their own. Nobody sees or hears this.
func _open_the_bag() -> void:
	var bag := BagScreen.of(world.player)
	var page_before := bag.now
	var quiet := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	bag.process_mode = Node.PROCESS_MODE_ALWAYS
	bag.modulate.a = 0.02
	for page in BagScreen.PAGES:
		bag.open_at(page)
		for i in 150: # until the person has been read from the disk
			await get_tree().process_frame
			if bag.find_children("*", "BodyView", true, false).all(func(v: Node) -> bool: return not (v as Control).is_visible_in_tree() or v.get(&"_body") != null):
				break
		for i in PICTURES * 2:
			await get_tree().process_frame
	bag.close()
	bag.now = page_before
	bag.modulate.a = 1.0
	bag.process_mode = Node.PROCESS_MODE_INHERIT
	AudioServer.set_bus_mute(0, quiet)


func _exit_tree() -> void:
	at_work = false
	for one in _waiting:
		(one[0] as Node).free()
	_waiting.clear()


## Draws these for a moment, above water and below. Gives back how many milliseconds that took.
func _draw(things: Array) -> int:
	var from := Time.get_ticks_msec()
	for one: Array in things:
		(one[1] as Node3D).add_child(one[0])
		if one[0] is CPUParticles3D or one[0] is GPUParticles3D:
			(one[0] as Node).set(&"emitting", true)
	for under: bool in [false, true]:
		world.player.camera.environment = world.below if under else null
		world.hud.under.visible = under
		world.hud.hurt.visible = under
		for i in PICTURES:
			await get_tree().process_frame
	for one: Array in things:
		(one[0] as Node).queue_free()
	return Time.get_ticks_msec() - from


func _say(part: float) -> void:
	_words.text = "Getting everything ready, %d%%\nThis takes longest the first time" % roundi(part * 100.0)
	if _watched > PATIENCE:
		_words.text += "\n\nPress any button to start now\nNew things may stutter the first time you see them"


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
				if other is Label3D and (other as Label3D).text.strip_edges() == "":
					(other as Label3D).text = "Aa" # a name that nobody has yet. Without a letter in it nothing is drawn
				_put(other, home)


func _had_other(n: GeometryInstance3D) -> bool:
	var kind := [n.get_class(), n.material_override, n.get(&"mesh"), n.get(&"draw_pass_1"), n.get(&"texture"), n.get(&"billboard"), n.get(&"shaded"), n.get(&"alpha_cut"), n.get(&"no_depth_test"),
		n.get(&"double_sided"), n.get(&"fixed_size"), n.get(&"transparent"), n.get(&"texture_filter"), n.get(&"alpha_antialiasing_mode")]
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
	_waiting.append([m, home])
