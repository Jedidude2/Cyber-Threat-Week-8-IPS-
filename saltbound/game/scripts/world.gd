class_name World
extends Node3D
## Puts everything together and looks after starting, pausing, resting, passing out, getting lost, and a second player
## who comes in and goes out again.

signal went_out ## the second player has left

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
var views: Views = null ## a picture for each of two players. Nothing with one, who has the whole window

var _started := false
var _was_captured := false
var _free_for := 0.0
var _clicks := 0
var _dark: Array[Player] = [] # those who are resting or have passed out, so their picture is dark
var _resting: Dictionary[Player, Bunk] = {} # the first of two to lie down, and where
var _out_cold: bool: # is anyone?
	get:
		return not _dark.is_empty()


func _ready() -> void:
	Weather.look_after(sun, above, below)
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		$InkLeaves.hide() # only the browser version needs a pen of its own for leaves
	add_child(WarmUp.new())
	players = [player]
	if saves.load_game():
		_shoo_the_shark(CALM_START)
	ship.deck.changed.connect(saves.soon)
	player.go_home(home_spot(player)) # the raft is riding the waves by now, so stand on it where it really is
	welcome(player)
	menu.opened.connect(saves.save_now)
	menu.closed.connect(_catch_mouse)
	menu.opened.connect(func() -> void: _was_captured = false) # or a browser would open it again as soon as it closed
	menu.go_home_pressed.connect(func() -> void:
		var who := menu.who if menu.who else player
		if not who.mate.is_down() and not _dark.has(who): # or it would be an easy way out
			_resting.erase(who)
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
	if WarmUp.at_work:
		player.controls.asleep = true
		get_tree().paused = true # nothing may happen to a raft that nobody can see yet
		while WarmUp.at_work:
			await get_tree().process_frame
		get_tree().paused = menu.visible
		player.controls.asleep = false
	_begin()


## Looks after someone who has started to play.
func welcome(who: Player) -> void:
	who.needs.gave_out.connect(_give_out.bind(who))
	who.mate.gave_up.connect(_pass_out.bind(who))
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
		while page.body.className != "playing" or WarmUp.at_work:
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


## Where to put someone who needs putting somewhere: beside the bunk they slept in last, or any bunk on the raft, or else
## near the mast.
func home_spot(who: Player = null) -> Transform3D:
	var bed := (who.get_node(^"Sleeper") as Sleeper).bunk() if who else null
	if bed:
		return bed.bedside()
	for t in ship.deck.things():
		if t is Bunk:
			return (t as Bunk).bedside()
	var at := Deck.centre_of(ship.deck.clear_cell()) + Vector3.UP * 0.05
	return Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(at))


# ---------------------------------------------------------------- a second player

## Someone else sits down to play. "kind" and "controller" say what they have in their hands. See seats.gd.
func come_in(kind: PlayerInput.Kind, controller := 0) -> Player:
	if players.size() > 1:
		return players[1]
	var who: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	who.name = "Player2"
	who.number = 1
	(who.get_node(^"Camera") as Camera3D).current = false # or it would take the window from the first player
	var hold := who.get_node(^"Controls") as PlayerInput
	hold.kind = kind
	hold.controller = controller
	hold.using_controller = kind == PlayerInput.Kind.CONTROLLER
	add_child(who)
	who.go_home(_spot_beside(player))
	players.append(who)
	var screen: Hud = (load("res://scenes/hud.tscn") as PackedScene).instantiate()
	screen.name = "Hud2"
	screen.player = who
	$Screen.add_child(screen)
	$Screen.move_child(screen, hud.get_index() + 1)
	saves.unpack_person(who, saves.person(who.number)) # as they were when they last played. The first time there is nothing, and they have the hook
	who.goals.share(player.goals)
	welcome(who)
	who.mate.other = player
	player.mate.other = who
	for p in players:
		_give_a_body(p)
	views = Views.new()
	views.world = self
	add_child(views)
	who.controls.start_fresh()
	saves.soon()
	return who


## The second player puts down what they hold and leaves. Their things are kept for next time.
func go_out() -> void:
	if players.size() < 2:
		return
	var who := players[1]
	who.builder.leave()
	who.hands.drop_everything()
	who.let_go()
	who.put_down()
	player.mate.other = null # if they were waiting to be helped up, they pass out now
	for p in players:
		if p.has_node(^"Body"):
			p.get_node(^"Body").queue_free()
			p.get_node(^"Body").name = "Gone"
	saves.remember(who.number, saves.pack_person(who))
	players.erase(who)
	_dark.erase(who)
	views.free() # first, or it would be left with a camera that nobody holds
	views = null
	who.hud.queue_free()
	who.remove_from_group(&"players")
	who.queue_free()
	went_out.emit()
	saves.save_now()


## The two change places, things and all. For when the first player leaves, because the first place is the one that stays.
func swap_places() -> void:
	var a := players[0]
	var b := players[1]
	for who in players:
		who.builder.leave()
		who.hands.drop_everything()
		who.let_go() # of the tiller or a rope
		who.put_down()
	var was := [saves.pack_person(a), saves.pack_person(b)]
	var at := [Transform3D(Basis(Vector3.UP, a.head.global_rotation.y), a.global_position), Transform3D(Basis(Vector3.UP, b.head.global_rotation.y), b.global_position)]
	for i in 2:
		var who := players[i]
		saves.unpack_person(who, Saves.as_from_a_file(was[1 - i]))
		who.go_home(at[1 - i])
	b.goals.share(a.goals)
	var kind := a.controls.kind
	var number := a.controls.controller
	var using := a.controls.using_controller
	a.controls.kind = b.controls.kind
	a.controls.controller = b.controls.controller
	a.controls.using_controller = b.controls.using_controller
	b.controls.kind = kind
	b.controls.controller = number
	b.controls.using_controller = using
	for who in players:
		who.controls.device_changed.emit()


## What the other one sees of you. One player alone has no use for it, so there is none.
func _give_a_body(who: Player) -> void:
	if who.has_node(^"Body"):
		return
	var body: Body = (load("res://scenes/body.tscn") as PackedScene).instantiate()
	body.name = "Body"
	body.player = who
	who.add_child(body)


## A free spot for someone who drops in: next to the other one if they are on land, or else on the raft.
func _spot_beside(first: Player) -> Transform3D:
	var way := Basis(Vector3.UP, first.head.global_rotation.y)
	if first.ship == null and first.mode == Player.Mode.WALK and first.depth < 0.3:
		for turned: float in [-90.0, 90.0, 180.0, -45.0, 45.0, 0.0]:
			var spot := first.global_position + way * Basis(Vector3.UP, deg_to_rad(turned)) * Vector3.FORWARD * 1.2
			var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.2, spot + Vector3.DOWN * 1.2, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(down)
			if hit and hit.normal.y > 0.7 and hit.position.y > Sea.height_at(spot.x, spot.z) - 0.2 and first.has_room(hit.position):
				return Transform3D(way, hit.position + Vector3.UP * 0.05)
	var best := home_spot()
	var nearest := 1e6
	for cell in ship.deck.floors:
		var piece := ship.deck.floors[cell]
		var at := ship.to_global(Deck.centre_of(cell) + Vector3.UP * 0.05)
		var far := at.distance_to(first.global_position)
		if piece.kind == &"floor" and piece.thing == null and far > 0.9 and far < nearest:
			nearest = far
			best = Transform3D(Basis(Vector3.UP, ship.global_rotation.y), at)
	return best


## Two people with one bunk would get up inside each other, so the second one stands a step to the side.
func _not_inside(at: Transform3D, who: Player) -> Transform3D:
	var other := who.mate.other
	if other == null or other.global_position.distance_to(at.origin) > 0.6:
		return at
	for step: float in [0.7, -0.7]:
		var spot := at.origin + at.basis.x * step
		var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 0.6, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(down)
		if hit and hit.normal.y > 0.7 and who.has_room(hit.position):
			return Transform3D(at.basis, hit.position + Vector3.UP * 0.05)
	return _spot_beside(other)


## Has anyone begun to play? The web page keeps its title up until they do.
func started() -> bool:
	return _started


## Whoever has the keyboard and the mouse, if anyone does.
func mouse_holder() -> Player:
	for who in players:
		if who.controls.kind != PlayerInput.Kind.CONTROLLER:
			return who
	return null


# ---------------------------------------------------------------- passing out and resting

## Somebody ran out of health. With a mate who is still up there is half a minute for them to help. See mate.gd.
func _give_out(who: Player) -> void:
	var other := who.mate.other
	if other and not other.mate.is_down() and not _dark.has(other):
		who.mate.go_down()
		other.say("Your mate is down. Help them up", 5.0)
		return
	if other and other.mate.is_down(): # nobody is left to help either of them
		other.mate.down_for = 0.0
		_pass_out(other)
	_pass_out(who)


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
	who.mate.up_again()
	who.go_home(_not_inside(home_spot(who), who))
	who.needs.recover()
	_shoo_the_shark(CALM_WAKE)
	saves.save_now()
	var bed := (who.get_node(^"Sleeper") as Sleeper).bunk()
	var place := "at home" if bed and bed.piece.deck.on_land else "on the raft"
	var words := ("You passed out from thirst and came to " if parched else "You passed out and came to ") + place
	if bag:
		words += "\nWhat you carried is in a bag %d m away. The gold marker shows where" % roundi(bag.global_position.distance_to(who.global_position))
	who.say(words, 9.0)
	await _wake(who, 0.9)


## A few hours go by. From the evening on you sleep until the morning. Two people both have to lie down for that.
func _rest(bunk: Bunk, who: Player) -> void:
	if _dark.has(who) or _resting.has(who):
		return
	who.needs.health = 100.0 # straight away, so nothing can go wrong while the picture is dark
	who.needs.water = maxf(who.needs.water - REST_THIRST, 5.0)
	who.needs.food = maxf(who.needs.food - REST_THIRST * 0.6, 5.0)
	var beds: Dictionary[Player, Bunk] = {who: bunk}
	var other := who.mate.other
	if other:
		if not _resting.has(other):
			await _lie_and_wait(bunk, who)
			return
		beds[other] = _resting[other]
		_resting.clear()
		_go_dark(other, 0.8)
	await _go_dark(who, 0.8)
	var jobs := Jobs.of(self)
	var till := jobs.wake_at() if jobs else -1.0 # a job that waits for the dark
	var all_night := till < 0.0 and (Weather.is_night() or Weather.hour > 18.0)
	Weather.skip_to(till if till >= 0.0 else (6.2 if all_night else Weather.hour + 3.0))
	var filled := false
	var caught := 0
	for t in Land.all_things(self):
		if t is Still:
			(t as Still).fill_up()
			filled = true
	for cell in ship.deck.floors:
		var net := ship.deck.floors[cell] as CatchNet
		if net:
			net.time_passes()
			caught += net.held.size()
	_shoo_the_shark(CALM_REST)
	for p in beds:
		if is_instance_valid(p):
			p.mate.up_again()
			p.go_home(_not_inside(beds[p].bedside() if is_instance_valid(beds[p]) else home_spot(), p))
	var a_while := create_tween() # not a timer, which would outlast this world if someone starts again now
	a_while.tween_interval(0.7)
	await a_while.finished
	saves.save_now()
	var news: Array[String] = []
	if filled:
		news.append("the bottles on the still are full")
	if caught > 0:
		news.append("there is something in the net")
	var words := ("You slept until dark" if till >= 0.0 else ("You slept until the morning" if all_night else "You slept for a few hours and feel better")) + ("\nSince then " + " and ".join(news) if not news.is_empty() else "")
	if other and is_instance_valid(other) and beds.has(other):
		other.say(words, 7.0)
		_wake(other, 0.8)
	if is_instance_valid(who):
		who.say(words, 7.0)
		await _wake(who, 0.8)


## The first of two to lie down. They rest, and can get up again whenever they like.
func _lie_and_wait(bunk: Bunk, who: Player) -> void:
	_resting[who] = bunk
	who.go_home(Transform3D(Basis(Vector3.UP, bunk.global_rotation.y - PI * 0.5), bunk.to_global(Vector3(-0.54, 0.62, -0.36)))) # head on the pillow
	who.lie_down()
	who.in_bed = true
	who.controls.in_list = true
	who.hud.fade(0.45, 0.8)
	var c := who.controls
	var words := "The hours go by when your mate lies down too\n[%s]  get up" % c.button_name(&"interact")
	who.say(words, 1.0) # at once, whatever was there before
	while is_instance_valid(who) and _resting.has(who):
		who.hint(words)
		if c.take(&"interact", 0.3, true) or c.take(&"jump", 0.3, true) or c.take(&"crouch", 0.3, true) or who.mate.other == null or who.mode != Player.Mode.DOWN:
			_resting.erase(who)
			who.mate.up_again()
			who.go_home(bunk.bedside() if is_instance_valid(bunk) else home_spot())
			who.hud.fade(0.0, 0.5)
			break
		await get_tree().physics_frame
	if is_instance_valid(who):
		who.controls.in_list = false
		who.in_bed = false


## The current turns people round at EDGE, so nothing may be left further out than that.
func _within_reach(at: Vector3) -> Vector3:
	var out := Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z).limit_length(EDGE - 6.0)
	return Vector3(ship.global_position.x + out.x, at.y, ship.global_position.z + out.y)


func _go_dark(who: Player, seconds: float) -> void:
	if not _dark.has(who):
		_dark.append(who)
	who.controls.asleep = true
	if who.hud:
		await who.hud.fade(1.0, seconds)


func _wake(who: Player, seconds: float) -> void:
	who.controls.asleep = false
	who.controls.start_fresh()
	if who.hud:
		await who.hud.fade(0.0, seconds)
	_dark.erase(who)


func _shoo_the_shark(seconds: float) -> void:
	if shark:
		shark.leave(seconds)


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	for who in players:
		who.camera.environment = Weather.below_for(who.camera) if who.eyes_under else null
	# A browser lets go of the mouse when Escape is pressed. Treat that as asking for the menu.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var mouse := mouse_holder() if OS.has_feature("web") and not menu.visible else null
	if mouse:
		if _was_captured and not captured:
			menu.open(-1, mouse)
		if captured:
			_clicks = 0
		_free_for = 0.0 if captured or mouse.controls.using_controller else _free_for + delta
		if _free_for > 1.5:
			mouse.hint("Click to look around" if _clicks < 3 else "Hold the left mouse button to look around")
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
		for who in players:
			if who.controls.hears(event):
				menu.open(event.device if event is InputEventJoypadButton else -1, who)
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
