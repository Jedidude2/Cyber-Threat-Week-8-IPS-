class_name World
extends Node3D
## Puts everything together and looks after starting, pausing, resting, passing out and getting lost.

const EDGE := 150.0 ## metres from the ship, and from every place, before the current turns you round
const CALM_START := 60.0 ## seconds without a shark after you come back to a raft
const CALM_REST := 100.0 ## and after a rest
const CALM_WAKE := 45.0 ## and after passing out
const REST_THIRST := 10.0 ## how much water a rest uses up

@export var player: Player
@export var ship: Ship
@export var hud: Hud
@export var menu: PauseMenu
@export var drift: Drift
@export var shark: Shark
@export var saves: Saves
@export var sun: DirectionalLight3D
@export var above: Environment
@export var below: Environment

var players: Array[Player] = [] ## everyone who is playing just now, in order

var _started := false
var _was_captured := false
var _free_for := 0.0
var _clicks := 0
var _out_cold := false # someone is resting or has passed out, so the picture is dark


func _ready() -> void:
	Weather.look_after(sun, above, below)
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		$InkLeaves.hide() # only the browser version needs a pen of its own for leaves
	add_child(WarmUp.new())
	players = [player]
	if saves.load_game():
		_shoo_the_shark(CALM_START)
	ship.deck.changed.connect(saves.soon)
	player.go_home(home_spot()) # the raft is riding the waves by now, so stand on it where it really is
	welcome(player)
	menu.opened.connect(saves.save_now)
	menu.closed.connect(_catch_mouse)
	menu.opened.connect(func() -> void: _was_captured = false) # or a browser would open it again as soon as it closed
	menu.go_home_pressed.connect(func() -> void:
		for who in players:
			who.go_home(home_spot())
		menu.close())
	menu.start_again_pressed.connect(saves.start_again)
	menu.quit_pressed.connect(func() -> void:
		saves.save_now()
		get_tree().quit())
	menu.saves = saves
	if OS.has_feature("web"):
		# Ctrl and W together closes a browser tab, so in a browser only C crouches.
		for e in InputMap.action_get_events(&"crouch"):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_CTRL:
				InputMap.action_erase_event(&"crouch", e)
		_wait_for_play()
		return
	_catch_mouse() # in a browser this has to wait for a click
	_begin()


## Looks after someone who has started to play.
func welcome(who: Player) -> void:
	who.needs.gave_out.connect(_pass_out.bind(who))
	who.rested.connect(_rest.bind(who))
	menu.opened.connect(who.hud.hide)
	menu.closed.connect(who.hud.show)
	menu.closed.connect(who.controls.start_fresh)


## The web page shows its title until someone presses Play. Moving a stick or a mouse before then should do nothing.
func _wait_for_play() -> void:
	var page: Variant = JavaScriptBridge.get_interface("document")
	if page == null:
		return
	if page.body.className == "playing": # this is a new raft after starting again, not a new page
		_catch_mouse()
	else:
		player.controls.asleep = true
		get_tree().paused = true # nothing may happen to a raft that nobody is looking at
		while page.body.className != "playing":
			await get_tree().process_frame
		get_tree().paused = false
		player.controls.asleep = false
	_begin()


## Everything is ready and somebody is looking.
func _begin() -> void:
	_started = true
	player.controls.start_fresh()
	if saves.news != "":
		hud.say(saves.news, 9.0)
		saves.news = ""


## Where to put someone who needs putting somewhere: beside a bunk if there is one, or else near the mast.
func home_spot() -> Transform3D:
	for t in ship.deck.things():
		if t is Bunk:
			return (t as Bunk).bedside()
	var at := Deck.centre_of(ship.deck.clear_cell()) + Vector3.UP * 0.05
	return Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(at))


# ---------------------------------------------------------------- passing out and resting

## Somebody ran out of health. What they carried stays behind in a bag, and they come to on the raft.
func _pass_out(who: Player) -> void:
	var parched := who.needs.water <= 0.0
	var at := _within_reach(who.global_position + Vector3.UP * 0.3)
	who.hands.drop_everything()
	who.put_down()
	var holding := who.pockets.turn_out()
	var tools := who.hands.turn_out()
	if not tools.is_empty():
		holding[&"tools"] = tools
	var bag := drift.drop_bag(at, holding) if not holding.is_empty() else null
	await _go_dark(who, 1.0)
	who.go_home(home_spot())
	who.needs.recover()
	_shoo_the_shark(CALM_WAKE)
	saves.save_now()
	var words := "You passed out from thirst and came to on the raft" if parched else "You passed out and came to on the raft"
	if bag:
		words += "\nWhat you carried is in a bag %d m away. The gold marker shows where" % roundi(bag.global_position.distance_to(who.global_position))
	who.say(words, 9.0)
	await _wake(who, 0.9)


## A few hours go by. From the evening on you sleep until the morning.
func _rest(bunk: Bunk, who: Player) -> void:
	if _out_cold:
		return
	who.needs.health = 100.0 # straight away, so nothing can go wrong while the picture is dark
	who.needs.water = maxf(who.needs.water - REST_THIRST, 5.0)
	who.needs.food = maxf(who.needs.food - REST_THIRST * 0.6, 5.0)
	await _go_dark(who, 0.8)
	var all_night := Weather.is_night() or Weather.hour > 18.0
	Weather.skip_to(6.2 if all_night else Weather.hour + 3.0)
	var filled := false
	var caught := 0
	for t in ship.deck.things():
		if t is Still:
			(t as Still).fill_up()
			filled = true
	for cell in ship.deck.floors:
		var net := ship.deck.floors[cell] as CatchNet
		if net:
			net.time_passes()
			caught += net.held.size()
	_shoo_the_shark(CALM_REST)
	if is_instance_valid(bunk):
		who.go_home(bunk.bedside())
	var a_while := create_tween() # not a timer, which would outlast this world if someone starts again now
	a_while.tween_interval(0.7)
	await a_while.finished
	saves.save_now()
	var news: Array[String] = []
	if filled:
		news.append("the bottles on the still are full")
	if caught > 0:
		news.append("there is something in the net")
	who.say(("You slept until the morning" if all_night else "You slept for a few hours and feel better") + ("\nSince then " + " and ".join(news) if not news.is_empty() else ""), 7.0)
	await _wake(who, 0.8)


## The current turns people round at EDGE, so nothing may be left further out than that.
func _within_reach(at: Vector3) -> Vector3:
	var out := Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z).limit_length(EDGE - 6.0)
	return Vector3(ship.global_position.x + out.x, at.y, ship.global_position.z + out.y)


func _go_dark(who: Player, seconds: float) -> void:
	_out_cold = true
	who.controls.asleep = true
	await who.hud.fade(1.0, seconds)


func _wake(who: Player, seconds: float) -> void:
	who.controls.asleep = false
	who.controls.start_fresh()
	await who.hud.fade(0.0, seconds)
	_out_cold = false


func _shoo_the_shark(seconds: float) -> void:
	if shark:
		shark.leave(seconds)


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	for who in players:
		who.camera.environment = Weather.below_for(who.camera) if who.eyes_under else null
	# A browser lets go of the mouse when Escape is pressed. Treat that as asking for the menu.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if OS.has_feature("web") and not menu.visible:
		if _was_captured and not captured:
			menu.open()
		if captured:
			_clicks = 0
		_free_for = 0.0 if captured or player.controls.using_controller else _free_for + delta
		if _free_for > 1.5:
			hud.hint("Click to look around" if _clicks < 3 else "Hold the left mouse button to look around")
	_was_captured = captured


func _physics_process(delta: float) -> void:
	for who in players:
		_keep_in_the_world(who, delta)


## Far from the ship and from every place there is nothing, so the current brings swimmers back.
func _keep_in_the_world(who: Player, delta: float) -> void:
	var at := who.global_position
	var out := Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z)
	if out.length() > EDGE and who.mode == Player.Mode.SWIM and not Places.close_to_any(at.x, at.z, EDGE - 60.0):
		var back := -out.normalized() * minf((out.length() - EDGE) * 0.35, 6.0)
		who.global_position += Vector3(back.x, 0.0, back.y) * delta
		who.say("The current is pulling you back")
	if at.y < -60.0 or not at.is_finite():
		who.go_home(home_spot())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		menu.open(event.device if event is InputEventJoypadButton else -1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_clicks += 1
		_catch_mouse()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _started and not menu.visible and DisplayServer.get_name() != "headless":
		if not OS.has_feature("editor") and not OS.has_feature("testing"):
			menu.open()


func _catch_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
