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
var _held: Array[Key] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start.call_deferred()


func _start() -> void:
	seed(12345)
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


## Puts the player on the deck at a spot measured from the middle of the ship.
func put_on_deck(at: Vector3, facing := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y + facing), ship.to_global(at + Vector3.UP * 0.05)))
	await seconds(0.6)
	player.yaw = facing


func on_deck() -> Vector3:
	return ship.to_local(player.global_position)
