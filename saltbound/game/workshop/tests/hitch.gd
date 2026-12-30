extends "res://workshop/tests/test_kit.gd"
## Does the picture stop for a blink the first time something new is drawn? Needs a real picture, so run it by name:
##   ./test.sh hitch
## PART=near  is the raft and the home island only, PART=far  the town, its people, the jobs, the places further out and a storm.

const BOW := Vector2i(0, -2)

var worst: Array[Array] = []
var _made := 0
var ready_to_go := false # the start has to be drawn, because that is when everything is made ready


func run() -> void:
	while WarmUp.at_work:
		await get_tree().process_frame
	for f in 12: # let everything that belongs to the start settle down
		await get_tree().process_frame
	ready_to_go = true
	_made = paint_made()
	var at_the_start := paint_made()
	print("  ready to play after %.0f s, with %d kinds of paint" % [Time.get_ticks_msec() / 1000.0, at_the_start])
	var part := OS.get_environment("PART")
	if part != "far":
		await near_home()
	if part != "near":
		await further_out()
	print("  pictures took %.0f ms at the end" % (worst[-1][2] as float))
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for w in worst.slice(0, 14):
		print("  %5.0f ms, usually %3.0f   %s" % [w[1], w[2], w[0]])
	var slow := worst.filter(func(w: Array) -> bool: return w[1] > w[2] * 2.5 + 40.0)
	var late := paint_made() - at_the_start
	check("every kind of paint was made ready before play started", at_the_start > 0 and late == 0, "%d at the start, %d after" % [at_the_start, late])
	check("nothing makes the picture stop the first time it shows", slow.is_empty(), "%d things do" % slow.size())


## The town with everything that can grow there, the people, a job of each kind, the places further out and a storm.
func further_out() -> void:
	var town := TownPlace.of(world)
	var at_town := func(x: float, y: float, z: float, turn: float) -> Transform3D: return town.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, y, z))
	for n in (town.get("grows") as Node3D).get_children():
		get_tree().get_first_node_in_group(&"town").call("grow", StringName(String(n.name).to_snake_case()))
	for hour: float in [11.0, 21.5]:
		var when := "by day" if hour < 18.0 else "at night"
		Weather.hour = hour
		await stand("the way in to the town " + when, at_town.call(-40.0, 0.2, 110.0, 0.0))
		await stand("the market " + when, at_town.call(-58.0, 0.95, 20.5, -62.0))
		await stand("Nan " + when, at_town.call(-50.6, 0.95, 20.4, -28.0))
		await stand("the yard " + when, at_town.call(-58.0, 8.8, -1.2, 55.0))
		await stand("the Stacks " + when, at_town.call(10.0, 14.0, 4.4, 100.0))
		await stand("the bridge " + when, at_town.call(-92.6, 24.4, 1.2, 52.0))
		await stand("the Hold " + when, at_town.call(-4.4, 0.95, -3.2, 35.0))
		await stand("the reef of the town " + when, at_town.call(-40.0, -3.0, 70.0, 0.0))
	Weather.hour = 11.0
	await stand("the job board", at_town.call(-55.4, 0.95, 18.6, 0.0))
	await look("reading it", func() -> void: key(KEY_E, true), 8)
	key(KEY_E, false)
	await seconds(0.5)
	await look("and putting it away", func() -> void: key(KEY_C, true), 4)
	key(KEY_C, false)
	var sites := Sites.of(world)
	for one in [[&"light", "Lens"], [&"plane", "Cabin"], [&"pump", "PumpWork"], [&"arch", ""], [&"vanishing", ""]]:
		var middle: Vector2 = Places.ALL[one[0]].at
		var there := sites.spot(one[0], one[1]).origin if one[1] != "" else Vector3(middle.x + 3.0, 0.6, middle.y + 3.0)
		await stand("the %s from the sea" % one[0], Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y + 26.0)))
		await stand("the %s close by" % one[0], Transform3D(Basis.IDENTITY, there + Vector3(0.5, 0.2, 0.9)))
		await stand("the %s under water" % one[0], Transform3D(Basis.IDENTITY, Vector3(middle.x, -4.0, middle.y + 9.0)))
	var jobs := Jobs.of(world)
	player.go_home(world.home_spot())
	await seconds(1.0)
	for kind: StringName in Jobs.KINDS:
		await look("a job: %s" % kind, func() -> void: jobs.call("_put_on", jobs.make(kind, &"", 7)), 5)
		var mark := jobs.mark()
		if mark.is_finite():
			player.go_home(Transform3D(Basis.IDENTITY, Vector3(mark.x, maxf(mark.y, 0.0) + 0.3, mark.z + 6.0)))
			await seconds(2.0)
			await look("where it is: %s" % kind, func() -> void: pass, 5)
			player.go_home(world.home_spot())
			await seconds(0.3)
		await look("being paid for it", func() -> void: jobs.finish(player), 6)
		await seconds(1.0)
	Weather.bring_storm(30.0, 160.0)
	await look("a storm coming up", func() -> void: pass, 6)
	await seconds(31.0)
	await look("being in it", func() -> void: pass, 6)
	for i in 5:
		await seconds(6.0)
		await look("and still in it, %d" % i, func() -> void: pass, 6)


## On a spot of their own choice, which is measured like a visit.
func stand(what: String, where: Transform3D) -> void:
	player.go_home(where)
	player.pitch = 0.0
	var longest := 0.0
	for i in 8:
		longest = maxf(longest, await _picture())
	var usual: Array[float] = []
	for i in 5:
		usual.append(await _picture())
	usual.sort()
	_note(what, longest, usual[2])


func near_home() -> void:
	clear_the_sea()
	for heavy: String in ["HomeIsland", "TownPlace"]: # these are drawn from the start, and take most of the time
		(world.get_node(heavy) as Node3D).hide()
	world.drift.process_mode = Node.PROCESS_MODE_DISABLED
	var deck := ship.deck
	for kind: StringName in [&"floor", &"net", &"guard", &"still", &"locker", &"bunk"]:
		await look("build a %s" % kind, func() -> void: _add(kind))
	await look("a bite out of a piece", func() -> void: deck.floors[BOW].bitten())
	await look("two bites", func() -> void: deck.floors[BOW].bitten())
	for kind: StringName in Drift.LUCK:
		await look("a %s drifts by" % kind, func() -> void: world.drift.drop(kind, player.global_position - player.global_basis.z * 5.0))
	await look("a bag you dropped", func() -> void: world.drift.drop_bag(player.global_position - player.global_basis.z * 5.0, {&"timber": 3}))
	await look("a splash", func() -> void: Bits.splash(ship, player.global_position - player.global_basis.z * 3.0, 1.0))
	await look("splinters", func() -> void: Bits.splinters(ship, player.global_position - player.global_basis.z * 3.0 + Vector3.UP))
	await look("the spear", func() -> void: player.hands.give(&"spear"); player.hands.hold(&"spear"))
	await seconds(1.0)
	await look("throwing the hook", func() -> void: mouse(MOUSE_BUTTON_LEFT, true))
	player.hands.hold(&"hook")
	await seconds(0.8)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.4)
	await look("the rope running out", func() -> void: mouse(MOUSE_BUTTON_LEFT, false), 12)
	await seconds(1.0)
	player.hands.hook.put_away()
	player.pockets.add_all({&"timber": 20, &"plastic": 20, &"rope": 20, &"scrap": 20}, true)
	await look("the list", func() -> void: (world.hud.get_node("CraftList") as CraftList).show_list(), 8)
	await look("the list closing", func() -> void: (world.hud.get_node("CraftList") as CraftList).close())
	var bag := BagScreen.of(player)
	await look("the bag", func() -> void: bag.open_at(&"bag"), 8)
	await look("what you wear", func() -> void: bag.open_at(&"wear"), 90)
	await look("the bag closing", func() -> void: bag.close())
	await look("a sack at your feet", func() -> void: Sack.drop_from(player, {&"timber": 3}))
	await look("a bandage", func() -> void:
		player.needs.health = 40.0
		player.pockets.add(&"bandage", 1)
		player.first_aid.bind_up(), 90)
	for kind: StringName in Builder.pieces():
		await look("the drawing of a %s" % kind, func() -> void: player.builder.leave(); player.builder.start(kind))
	player.builder.leave()
	await look("words on the screen", func() -> void: player.say("Something is chewing the raft. Hit it with a spear.", 1.0))
	await look("being hurt", func() -> void: player.needs.harm(10.0))
	await look("the shark", func() -> void:
		world.shark.set("_until", 0.0)
		world.shark.clock = 400.0
		world.shark.call("_arrive")
		world.shark.set("_at", player.global_position - player.global_basis.z * 6.0), 8)
	await look("going dark", func() -> void: world.hud.fade(1.0, 0.1), 8)
	await look("and light again", func() -> void: world.hud.fade(0.0, 0.1), 8)
	await look("under water", func() -> void: player.global_position = ship.to_global(Vector3(9.0, -2.5, 0.0)), 10)
	player.hands.hold(&"spear")
	await look("away from the lantern", func() -> void: player.global_position = ship.to_global(Vector3(34.0, -1.2, 0.0)), 12)
	await look("and back in its light", func() -> void: player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(1.0, 0.1, 1.0)))), 12)
	for heavy: String in ["HomeIsland", "TownPlace"]:
		(world.get_node(heavy) as Node3D).show()
	await visit("the water's edge", Vector3(-15.0, 0.0, -28.5), 0.6)
	await visit("the palms", Vector3(-30.0, 0.0, -44.0), 1.4)
	await visit("the far side of the island", Vector3(-24.0, 0.0, -56.0), 3.0)
	player.hands.hold(&"hook")
	await visit("the hook in your hand, ashore", Vector3(-24.0, 0.0, -44.0), 2.4)
	await visit("the beach again", Vector3(-15.0, 0.0, -28.5), 3.6)
	for heavy: String in ["HomeIsland", "TownPlace"]:
		(world.get_node(heavy) as Node3D).hide()
	for less: float in [0.85, 0.7, 0.55]:
		await look("drawing it at %.2f" % less, func() -> void: get_viewport().scaling_3d_scale = less)
	await look("less smooth edges", func() -> void: get_viewport().msaa_3d = Viewport.MSAA_2X)


## How many kinds of paint the graphics driver has made ready so far. test.sh tells it where to leave a file for each.
func paint_made() -> int:
	return DirAccess.get_files_at(OS.get_environment("MESA_SHADER_CAPTURE_PATH")).size()


## Does something and keeps the longest of the next few pictures, beside what a picture usually takes.
func look(what: String, change: Callable, pictures := 3) -> void:
	var usual: Array[float] = []
	for i in 4:
		usual.append(await _picture())
	usual.sort()
	change.call()
	var longest := 0.0
	for i in pictures:
		longest = maxf(longest, await _picture())
	_note(what, longest, usual[1])


## The same for a new place on land. There is more to draw there, so it is set against the pictures that come after.
func visit(what: String, where: Vector3, facing: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(where + Vector3.UP * 60.0, where + Vector3.DOWN * 20.0, Player.GROUND)
	var ground := player.get_world_3d().direct_space_state.intersect_ray(ray)
	player.go_home(Transform3D(Basis(Vector3.UP, facing), ground.position + Vector3.UP * 0.05))
	var longest := 0.0
	for i in 8:
		longest = maxf(longest, await _picture())
	var usual: Array[float] = []
	for i in 5:
		usual.append(await _picture())
	usual.sort()
	_note(what, longest, usual[2])


## Says at once what needed new paint, so that a run cut short still tells you something.
func _note(what: String, longest: float, usually: float) -> void:
	worst.append([what, longest, usually])
	var made := paint_made()
	if made > _made and _made > 0:
		print("  %d new kinds of paint for %s, %.0f s in" % [made - _made, what, Time.get_ticks_msec() / 1000.0])
	_made = made


## Waiting is quicker when nothing is drawn. Only for a wait: everything measured here is drawn.
func seconds(s: float) -> void:
	RenderingServer.render_loop_enabled = not ready_to_go
	await super(s)
	RenderingServer.render_loop_enabled = true


func _picture() -> float:
	var from := Time.get_ticks_usec()
	await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 1000.0


func _add(kind: StringName) -> void:
	var deck := ship.deck
	match kind:
		&"floor": deck.add_floor(kind, BOW)
		&"net": deck.add_floor(kind, Vector2i(-1, -2))
		&"guard": deck.guard(BOW)
		&"still": deck.add_thing(kind, Vector2i(0, -1), 0)
		&"locker": deck.add_thing(kind, Vector2i(-1, -1), 0)
		&"bunk": deck.add_thing(kind, BOW, 0)
