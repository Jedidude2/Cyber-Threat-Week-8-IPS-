extends Node
## Shared pieces for the automatic tests. Each test plays the real game with pretend key presses.
## Run one:  ./test.sh deck        Run all:  ./test.sh

var world: World
var player: Player
var ship: Ship
var controls: PlayerInput
var sea: Node
var failed := 0
var passed := 0
var peaceful := false ## a test that is not about flotsam, thirst or the shark can leave them out: set this in _init()
var has_a_pad := true ## controller 0 belongs to the first player from the start. Any other one is nobody's, and Start on it joins
var _held: Array[Key] = []
var _held_buttons: Array[MouseButton] = []
var _pulled := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start.call_deferred()


func _start() -> void:
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 12345)
	var settings := get_node("/root/Settings")
	settings.set("mouse_speed", 1.0)
	settings.set("stick_speed", 1.0)
	settings.set("invert_look", false)
	await open_world()
	await seconds(1.0)
	await run()
	print("%s: %d passed, %d failed" % [(get_script() as Script).resource_path.get_file().get_basename(), passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## Starts the game from the beginning. held_still: freeze it before its first step, the way a slow browser can.
func open_world(held_still := false) -> void:
	get_tree().paused = held_still
	if get_tree().current_scene is World:
		get_tree().current_scene.free()
	get_tree().change_scene_to_file("res://scenes/world.tscn")
	while not get_tree().current_scene is World:
		await get_tree().process_frame
	while WarmUp.at_work: # only when there is a picture
		await get_tree().process_frame
	await get_tree().process_frame
	if held_still:
		for i in 20:
			await get_tree().process_frame
		get_tree().paused = false
	sea = get_node("/root/Sea")
	world = get_tree().current_scene
	player = world.player
	ship = world.ship
	controls = player.controls
	if has_a_pad:
		controls.claim(0)
	if peaceful:
		quiet()


## Clears the sea and stops the current, the shark and thirst.
func quiet() -> void:
	clear_the_sea()
	world.drift.process_mode = Node.PROCESS_MODE_DISABLED
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	world.shark.hide()
	player.needs.health = 100.0
	player.needs.water = 100.0
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED


func clear_the_sea() -> void:
	for f in world.drift.all:
		if is_instance_valid(f):
			f.free()
	world.drift.all.clear()


func run() -> void:
	pass


func check(what: String, ok: bool, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("  %s  %s%s" % ["ok  " if ok else "FAIL", what, "   (" + detail + ")" if detail != "" else ""])


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func seconds(s: float) -> void:
	await ticks(roundi(s * Engine.physics_ticks_per_second))


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	if down and not _held.has(code):
		_held.append(code)
	elif not down:
		_held.erase(code)


func tap(code: Key) -> void:
	key(code, true)
	await ticks(3)
	key(code, false)


func let_go() -> void:
	for k in _held.duplicate():
		key(k, false)
	for b in _held_buttons.duplicate():
		mouse(b, false)


func mouse(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	if down and not _held_buttons.has(b):
		_held_buttons.append(b)
	elif not down:
		_held_buttons.erase(b)


func click(b := MOUSE_BUTTON_LEFT) -> void:
	mouse(b, true)
	await ticks(3)
	mouse(b, false)
	await ticks(1)


## The triggers on a controller. They move like sticks do, in small steps, so send them that way.
func trigger(axis: JoyAxis, value: float, pad := 0) -> void:
	for part: float in [0.35, 0.7, 1.0]:
		stick(axis, lerpf(_pulled.get(axis, 0.0), value, part), pad)
	_pulled[axis] = value


func stick(axis: JoyAxis, value: float, pad := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = pad
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func button(b: JoyButton, down: bool, pad := 0) -> void:
	var e := InputEventJoypadButton.new()
	e.device = pad
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


## Turns the player to face a spot in the world.
func face(spot: Vector3) -> void:
	var d := spot - player.global_position
	player.yaw = atan2(-d.x, -d.z) - (player.ship.global_rotation.y if player.ship else 0.0)


## Turns the player's eyes to a point in the world, from where they stand now.
func look_at_spot(spot: Vector3) -> void:
	var d := spot - player.camera.global_position
	player.yaw = atan2(-d.x, -d.z) - (player.ship.global_rotation.y if player.ship else 0.0)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Fills the player's pockets, for tests that are not about collecting.
func give(goods: Dictionary) -> void:
	player.pockets.add_all(goods, true)


## Fills every slot of the player's bag with timber, plastic, rope and so on, a full pile of each, but for this many of some.
func full_bag(less := {}) -> void:
	player.pockets.goods.clear()
	for good: StringName in Catalogue.GOODS.keys().slice(0, Pockets.SLOTS):
		player.pockets.goods[good] = Pockets.PILE - int(less.get(good, 0))
	player.pockets.changed.emit()


## Swaps the raft for one this many pieces wide and long with the mast near the middle, or for a list of cells.
## The first four pieces are always there.
func raft(wide: Variant, long := 0) -> void:
	var cells: Array[Vector2i] = []
	if wide is Array:
		cells.assign(wide)
	else:
		for x: int in wide:
			for y in long:
				cells.append(Vector2i(x - int(wide) / 2, y - long / 2))
	var list := []
	for c in cells:
		list.append({"x": c.x, "y": c.y, "kind": "floor"})
	ship.deck.unpack(list)
	await ticks(3)


## Puts the player on the deck at a spot measured from the mast.
func put_on_deck(at: Vector3, facing := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y + facing), ship.to_global(at + Vector3.UP * 0.05)))
	await seconds(0.6)
	player.yaw = facing


func on_deck() -> Vector3:
	return ship.to_local(player.global_position)
