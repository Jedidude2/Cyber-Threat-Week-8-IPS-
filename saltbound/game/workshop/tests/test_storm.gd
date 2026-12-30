extends "res://workshop/tests/test_kit.gd"
## Storms: the warning, the swell, what they do to a raft and to whoever stands on it, and what becomes of loose things.

const OPEN_SEA := Vector2(0, 170) ## far from any shelter

var heard: Array[String] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	var only := OS.get_environment("PART")
	for part: String in ["calm_water", "comes_and_goes", "stays_aboard", "ties_down", "holds_on", "runs_away", "at_the_quay", "saved", "two_of_us", "by_themselves", "the_twist", "how_it_looks"]:
		if only == "" or part in only.split(","):
			await call(part)
			let_go()


## A raft of this many pieces each way, at anchor in open water, with somebody on it. "storm" is how many seconds of one are gone already.
func out_at_sea(side: int, storm := 0.0) -> void:
	await raft(side, side)
	(ship.get_node("Anchor") as Anchor).unpack({"x": OPEN_SEA.x, "z": OPEN_SEA.y, "turn": 0.4})
	if storm > 0.0:
		Weather.bring_storm(0.0, 1000.0)
		Weather.call("_run_storm", storm, true)
	await ticks(3)
	await put_on_deck(Vector3(-0.8, 0, 0.9))


func fair_again() -> void:
	Weather.unpack({})


## The town has calm water round it, like every other shelter.
func calm_water() -> void:
	var town: Vector2 = Places.ALL[&"town"].at
	check("the water is calm round the town", Sea.calm_at(town.x, town.y) < 0.2 and Sea.calm_at(town.x - 230.0, town.y) > 0.95, "%.2f, and %.2f further out" % [Sea.calm_at(town.x, town.y), Sea.calm_at(town.x - 230.0, town.y)])
	check("there is room for every shelter", Places.SHELTERS.size() <= Sea.ROOM)


## How much the sea goes up and down over a stretch of open water.
func tall() -> float:
	var top := -99.0
	var low := 99.0
	for i in 400:
		var h := Sea.height_at(-200.0 + (i % 20) * 9.0, 260.0 + (i / 20) * 9.0)
		top = maxf(top, h)
		low = minf(low, h)
	return top - low


func comes_and_goes() -> void:
	Weather.storm_coming.connect(func() -> void: heard.append("coming"))
	Weather.storm_here.connect(func() -> void: heard.append("here"))
	Weather.storm_over.connect(func() -> void: heard.append("over"))
	var usual := tall()
	var breeze := Weather.wind.length()
	Weather.bring_storm(60.0, 70.0)
	check("a storm can be asked for", Weather.storm_in == 60.0 and Weather.storm == 0.0 and heard == ["coming"], "in %.0f s, %s" % [Weather.storm_in, heard])
	await seconds(30.0)
	check("it counts down", absf(Weather.storm_in - 30.0) < 1.0 and Weather.storm == 0.0 and Weather.eerie > 0.5, "%.1f s, light %.2f" % [Weather.storm_in, Weather.eerie])
	check("the wind drops before it", Weather.wind.length() < breeze * 0.6, "%.1f m/s, and before that %.1f" % [Weather.wind.length(), breeze])
	check("it stays dry until then", Weather.rain < 0.01 and Weather.wet < 0.01, "rain %.2f, wet %.2f" % [Weather.rain, Weather.wet])
	await seconds(31.0)
	check("it breaks when it said", heard == ["coming", "here"] and Weather.storm_in == 0.0, "%s" % [heard])
	await seconds(30.0)
	check("and is on in half a minute", Weather.storm > 0.95 and Weather.rain > 0.9 and Weather.wind.length() > 14.0 and Weather.is_foul() and Visits.is_foul(), "storm %.2f, rain %.2f, wind %.1f m/s" % [Weather.storm, Weather.rain, Weather.wind.length()])
	var now := tall()
	check("with long steep waves", now > usual * 1.8 and now < 8.0, "%.1f m from trough to crest, and %.1f m on a fair day" % [now, usual])
	await seconds(60.0)
	check("it blows over", heard == ["coming", "here", "over"] and Weather.storm == 0.0 and Weather.storm_in == INF, "%s, storm %.2f" % [heard, Weather.storm])
	await seconds(130.0)
	check("and the sea lies down again", Sea.swell == 0.0 and absf(tall() - usual) < 0.7 and not Weather.is_foul() and Weather.wind.length() < 9.0, "%.1f m, wind %.1f m/s" % [tall(), Weather.wind.length()])
	fair_again()


# ---------------------------------------------------------------- people

## Nobody is thrown off a raft or sinks into it, standing, walking or jumping, however small it is.
func stays_aboard() -> void:
	var hits := [0]
	var count := func(_s: Ship, _w: Vector3, _h: float) -> void: hits[0] += 1
	StormDeck.of(self).hit.connect(count)
	for side: int in [2, 5]:
		await out_at_sea(side, 40.0)
		await seconds(1.0)
		hits[0] = 0
		var off := 0
		var gap := 0.0
		var wet := 0
		var lean := 0.0
		for i in 60 * 45:
			await get_tree().physics_frame
			off += 0 if player.ship == ship and player.mode == Player.Mode.WALK and ship.is_over_deck(player.global_position) else 1
			gap = maxf(gap, absf(on_deck().y))
			wet += 1 if player.eyes_under else 0
			lean = maxf(lean, rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP)))
		check("%d by %d: whoever stands still stays aboard" % [side, side], off == 0 and gap < 0.06, "%d steps off it, feet %.0f mm from the boards, it leans up to %.0f degrees" % [off, gap * 1000.0, lean])
		check("%d by %d: waves hit it, and nobody drowns on deck" % [side, side], hits[0] >= 4 and wet == 0, "%d hits in 45 s" % hits[0])
		var half := side * 0.75 - 0.45
		var corners: Array[Vector3] = [Vector3(half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half), Vector3(-half, 0, half)]
		var low := 0.0
		off = 0
		var walked := 0.0
		var before := on_deck()
		for i in 60 * 40:
			var to := corners[(i / 100) % 4]
			face(ship.to_global(to))
			key(KEY_W, on_deck().distance_to(to) > 0.25)
			await get_tree().physics_frame
			low = minf(low, on_deck().y)
			walked += Vector2(on_deck().x - before.x, on_deck().z - before.z).length()
			before = on_deck()
			off += 0 if player.ship == ship and player.mode == Player.Mode.WALK else 1
		let_go()
		check("%d by %d: walks round the edge of it in a full storm" % [side, side], off == 0 and low > -0.13 and walked > 25.0, "%.0f m, %d steps off it, lowest %.0f mm" % [walked, off, low * 1000.0])
		var landed := 0
		for i in 12:
			await put_on_deck(Vector3(-half * 0.6, 0, half * 0.6))
			key(KEY_SPACE, true)
			await ticks(3)
			key(KEY_SPACE, false)
			await ticks(80)
			landed += 1 if player.is_on_floor() and player.ship == ship and absf(on_deck().y) < 0.08 else 0
		check("%d by %d: and lands on it again after a jump" % [side, side], landed == 12, "%d of 12" % landed)
	StormDeck.of(self).hit.disconnect(count)
	fair_again()


func holds_on() -> void:
	await out_at_sea(3, 40.0)
	await put_on_deck(Vector3(0.0, 0, 0.75))
	look_at_spot(ship.to_global(Vector3(0, 1.3, 0)))
	await ticks(4)
	await tap(KEY_E)
	await ticks(4)
	check("the mast is there to hold on to", player.holding_on is MastHold, str(player.holding_on))
	var from := on_deck()
	var moved := 0.0
	for i in 60 * 30:
		await get_tree().physics_frame
		moved = maxf(moved, Vector2(on_deck().x - from.x, on_deck().z - from.z).length())
	check("and nobody who does is thrown about", player.holding_on is MastHold and moved < 0.02, "moved %.0f mm" % (moved * 1000.0))
	key(KEY_S, true)
	await seconds(0.4)
	key(KEY_S, false)
	check("a step lets go of it", player.holding_on == null)
	fair_again()
	await ticks(3)
	look_at_spot(ship.to_global(Vector3(0, 1.3, 0)))
	await ticks(4)
	await tap(KEY_E)
	await ticks(3)
	check("in fair weather it is only a mast", player.holding_on == null)


# ---------------------------------------------------------------- loose things

func crate_at(on: Vector3) -> Carried:
	return Loose.of(world).drop(&"crate", Transform3D(ship.global_basis, ship.to_global(on + Vector3.UP * 0.16)))


func ties_down() -> void:
	await out_at_sea(5)
	player.pockets.goods.clear()
	give({&"rope": 1})
	var tied := crate_at(Vector3(1.6, 0, 1.6))
	var free := crate_at(Vector3(-2.2, 0, -1.4))
	var log := Loose.of(world).drop(&"log", Transform3D(ship.global_basis, ship.to_global(Vector3(2.9, 0.3, -0.9))))
	for i in 60 * 6:
		await get_tree().physics_frame
		if i > 60 and log.state == Carried.State.ABOARD:
			break
	check("they lie on the raft", tied.state == Carried.State.ABOARD and free.state == Carried.State.ABOARD and log.state == Carried.State.ABOARD)
	await put_on_deck(Vector3(1.6, 0, 2.7))
	look_at_spot(tied.global_position)
	await ticks(4)
	key(KEY_E, true)
	await seconds(1.0)
	key(KEY_E, false)
	await ticks(4)
	check("holding the button ties it down with one rope", tied.lashed and player.carrying == null and player.pockets.have(&"rope") == 0, "lashed %s, %d ropes left" % [tied.lashed, player.pockets.have(&"rope")])
	check("and you see the rope", is_instance_valid(tied.lash) and tied.lash.is_visible_in_tree() and tied.lash.multimesh.instance_count > 8)
	look_at_spot(tied.global_position)
	await ticks(3)
	check("it says how to get it off again", player.hud.use_label.text.contains("Untie the crate"), player.hud.use_label.text)
	var at := tied.position
	var free_at := free.position
	Weather.bring_storm(0.0, 1000.0)
	Weather.call("_run_storm", 40.0, true)
	await put_on_deck(Vector3(0.75, 0, -0.6))
	var went := {}
	for i in 60 * 120:
		await get_tree().physics_frame
		if free.aboard == null and not went.has("crate"):
			went["crate"] = i / 60.0
		if log.aboard == null and not went.has("log"):
			went["log"] = i / 60.0
		if went.size() == 2:
			break
	check("a loose crate slides and goes over the side", went.has("crate") and free.state == Carried.State.LOOSE, "%s, it lay at %s" % [went, free_at])
	check("and so does a log", went.has("log"))
	check("what is tied down stays where it is", tied.lashed and tied.position.distance_to(at) < 0.001 and tied.aboard == ship, "moved %.1f mm" % (tied.position.distance_to(at) * 1000.0))
	await seconds(6.0)
	check("what went over floats, and the hook can fetch it", free.hookable and absf(free.global_position.y - Sea.height_at(free.global_position.x, free.global_position.z)) < 0.6, "%.2f m from the surface, %.0f m away" % [free.global_position.y - Sea.height_at(free.global_position.x, free.global_position.z), free.global_position.distance_to(ship.global_position)])
	fair_again()
	await put_on_deck(Vector3(1.6, 0, 2.7))
	look_at_spot(tied.global_position)
	await ticks(4)
	await tap(KEY_E)
	await ticks(4)
	check("one press unties it, and the rope is still good", not tied.lashed and player.pockets.have(&"rope") == 1 and player.carrying == null, "%d ropes" % player.pockets.have(&"rope"))
	await tap(KEY_E)
	await ticks(4)
	check("and the next one takes it up, as always", player.carrying == tied)
	player.put_down()
	await seconds(1.0)


# ---------------------------------------------------------------- the raft

func runs_away() -> void:
	var far := {}
	for up: bool in [false, true]:
		await out_at_sea(3)
		var sail := ship.deck.add_thing(&"sail", Vector2i(-1, -1), 1) as Sail
		sail.up = 1.0 if up else 0.0
		Weather.bring_storm(0.0, 1000.0)
		Weather.call("_run_storm", 40.0, true)
		await seconds(1.0) # that made the whole sea jump, which no storm does
		await put_on_deck(Vector3(-0.8, 0, 0.9))
		sail.angle = sail.global_rotation.y * -1.0 + PI / 2.0 - Weather.storm_way().angle()
		await ticks(2)
		(ship.get_node("Anchor") as Anchor).unpack({"x": OPEN_SEA.x, "z": OPEN_SEA.y, "turn": 0.4, "up": true})
		var from := ship.global_position
		var fastest := 0.0
		for i in 60 * 25:
			await get_tree().physics_frame
			fastest = maxf(fastest, ship.speed())
		far[up] = ship.global_position.distance_to(from)
		check("a raft in a storm keeps its head above water%s" % (" under sail" if up else ""), player.ship == ship and ship.global_position.is_finite() and fastest < 9.0, "%.0f m in 25 s, fastest %.1f m/s, on %s, mode %d, health %.0f, held by %s, %s" % [far[up], fastest, player.ship, player.mode, player.needs.health, player.holding_on, on_deck()])
		fair_again()
	check("a sail that is left up runs away with it", far[true] > 45.0 and far[true] > far[false] * 2.0, "%.0f m, and %.0f m without" % [far[true], far[false]])
	(ship.get_node("Anchor") as Anchor).unpack({"x": 0, "z": 0, "turn": 0.0})


## In the calm water of the town a raft at a berth hardly stirs, and one that comes in can still tie up.
func at_the_quay() -> void:
	var mooring := Mooring.of(self)
	if mooring == null:
		return
	await raft(3, 3)
	Weather.bring_storm(0.0, 1000.0)
	Weather.call("_run_storm", 40.0, true)
	var berth: Transform3D = TownPlace.of(self).spot("Berth")
	(ship.get_node("Anchor") as Anchor).unpack({"x": berth.origin.x, "z": berth.origin.z, "turn": berth.basis.get_euler().y, "up": true})
	await ticks(3)
	await put_on_deck(Vector3(-0.8, 0, 0.8))
	check("the berth is near enough", mooring.berth_in_reach() >= 0 and ship.speed() < Mooring.TOO_FAST, "%.1f m/s" % ship.speed())
	look_at_spot(mooring.cleat.global_position)
	await ticks(3)
	face(mooring.cleat.global_position)
	await put_on_deck(ship.to_local(mooring.cleat.global_position) * Vector3(0.55, 0, 0.55))
	look_at_spot(mooring.cleat.global_position)
	await ticks(5)
	key(KEY_E, true)
	await seconds(1.6)
	key(KEY_E, false)
	await seconds(9.0)
	check("a raft that comes in during a storm can be tied up", mooring.is_tied(), "state %d, looking at %s" % [mooring.state, player.get("_target")])
	var high := -99.0
	var low := 99.0
	var lean := 0.0
	for i in 60 * 20:
		await get_tree().physics_frame
		high = maxf(high, ship.global_position.y)
		low = minf(low, ship.global_position.y)
		lean = maxf(lean, rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP)))
	check("and lies quietly there", high - low < 1.1 and lean < 8.0, "%.2f m up and down, leans %.0f degrees" % [high - low, lean])
	fair_again()
	if mooring.is_tied():
		mooring.let_go()
	(ship.get_node("Anchor") as Anchor).unpack({"x": 0, "z": 0, "turn": 0.0})
	await ticks(3)


# ---------------------------------------------------------------- the rest

func saved() -> void:
	Saves.in_tests_too = true
	await out_at_sea(3)
	give({&"rope": 2})
	var c := crate_at(Vector3(1.4, 0, 1.4))
	await seconds(1.2)
	StormDeck.of(self).tie_again(c)
	Weather.bring_storm(0.0, 200.0)
	await seconds(60.0)
	var t: float = Weather.get("_storm_t")
	var ok := world.saves.save_now()
	await open_world()
	await ticks(3)
	var again: float = Weather.get("_storm_t")
	await seconds(0.5)
	check("a game saved in the middle of a storm goes on in the middle of it", ok and Weather.storm > 0.9 and absf(again - t) < 3.0 and Sea.swell > 0.8, "%.0f s into it, then %.0f, swell %.2f" % [t, again, Sea.swell])
	check("you are still on your raft", player.ship == ship and player.mode == Player.Mode.WALK, "at %s on %s, mode %d, health %.0f" % [on_deck(), player.ship, player.mode, player.needs.health])
	var found := Loose.of(world).all().filter(func(x: Carried) -> bool: return x.kind == &"crate" and x.aboard == ship)
	check("and what was tied down still is", found.size() == 1 and (found[0] as Carried).lashed and is_instance_valid((found[0] as Carried).lash), "%d crates" % found.size())
	DirAccess.remove_absolute(Saves.FOLDER + "raft_1.json")
	Saves.in_tests_too = false
	fair_again()


func two_of_us() -> void:
	await out_at_sea(3)
	await tap(KEY_1)
	button(JOY_BUTTON_START, true, 1)
	await ticks(3)
	button(JOY_BUTTON_START, false, 1)
	await ticks(20)
	check("a friend joins", world.players.size() == 2)
	if world.players.size() < 2:
		return
	var two: Player = world.players[-1]
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	two.pockets.add_all({&"rope": 1}, true)
	var words: Array[String] = []
	two.said.connect(func(text: String, _s: float) -> void: words.append(text))
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(0.9, 0.05, 1.7))))
	var c := crate_at(Vector3(0.9, 0, 0.9))
	await seconds(1.2)
	Weather.bring_storm(70.0, 200.0)
	await seconds(0.5)
	check("both hear that a storm is coming", words.size() > 0 and words[0].contains("storm"), str(words))
	two.pitch = -1.06
	two.yaw = 0.0
	await ticks(4)
	button(JOY_BUTTON_X, true, 1)
	await seconds(1.0)
	button(JOY_BUTTON_X, false, 1)
	await ticks(3)
	check("the second one ties it down with a controller", c.lashed and two.pockets.have(&"rope") == 0, "looking at %s" % two.get("_target"))
	Weather.call("_run_storm", 110.0, true)
	var off := 0
	for i in 60 * 30:
		await get_tree().physics_frame
		for who in world.players:
			off += 0 if who.ship == ship and who.mode == Player.Mode.WALK else 1
	check("and both stay aboard", off == 0, "%d steps off it" % off)
	fair_again()


## They come by themselves once somebody has raised a sail, and not before the third day.
func by_themselves() -> void:
	await out_at_sea(3)
	Weather.held = false
	Weather.day = 9
	Weather.set("_next_squall", 1.0e6)
	await seconds(2.0)
	check("nobody who never raised a sail meets one", Weather.storm_in == INF)
	Weather.day = 1
	var sail := ship.deck.add_thing(&"sail", Vector2i(-1, -1), 1) as Sail
	await put_on_deck(sail.position + Vector3(0.75, 0, 0.55))
	look_at_spot(ship.to_global(sail.position + Vector3(0, 1.2, 0)))
	await ticks(4)
	key(KEY_E, true)
	await seconds(3.0)
	key(KEY_E, false)
	var due: float = Weather.get("_next_storm")
	var from_now: float = due - Weather.day * 24.0 - Weather.hour
	check("once a sail is up the first one is a day or more away", sail.up > 0.9 and from_now > 24.0 and from_now < 48.0, "sail %.1f, %.0f hours" % [sail.up, from_now])
	Weather.hour = 12.0
	Weather.set("_next_storm", 1.0)
	await seconds(0.5)
	check("never on the first days", Weather.storm_in == INF and Weather.get("_next_storm") > 30.0)
	Weather.day = 4
	Weather.set("_next_storm", 1.0)
	await seconds(0.5)
	check("later they come, with minutes of warning", Weather.storm_in > 180.0 and Weather.storm_in < 240.0 and Weather.storm == 0.0, "in %.0f s" % Weather.storm_in)
	check("and the next is days away", Weather.get("_next_storm") - 4 * 24.0 - 12.0 > 48.0)
	Weather.held = true
	fair_again()


## The twist: whichever job it is, there is a storm in the middle of it, and it is over again some time.
func the_twist() -> void:
	await out_at_sea(3)
	var jobs := Jobs.of(world)
	jobs.set_process(false) # no job may be done by itself
	check("a new crew is never sent out into one", not (jobs.script_for("twist", &"storm") as GDScript).call(&"is_fair_now"))
	Weather.day = 3
	check("later there is one on the board", (jobs.script_for("twist", &"storm") as GDScript).call(&"is_fair_now"))
	var tried := 0
	for kind in Jobs.KINDS:
		if jobs.script_for("job", kind) == null:
			continue
		tried += 1
		(ship.get_node("Anchor") as Anchor).unpack({"x": 0.0, "z": 170.0, "turn": 0.4})
		await ticks(3)
		await put_on_deck(Vector3(-0.8, 0, 0.9))
		jobs._put_on(jobs.make(kind, &"storm", 11))
		var job := jobs.current
		var before := Weather.storm_in
		job.is_there = true
		job.arrived.emit()
		job.has_got()
		for i in 3:
			job.twist.tick(0.1)
		var at_once := Weather.storm_in
		(ship.get_node("Anchor") as Anchor).unpack({"x": 0.0, "z": 268.0, "turn": 0.4})
		await ticks(3)
		await put_on_deck(Vector3(-0.8, 0, 0.9))
		job.twist.tick(0.1)
		var line := job.twist.words("Do it\nSo", player)
		check("%s: a storm comes, and there is time to get ready" % kind, before == INF and Weather.storm_in > 40.0 and Weather.storm_in < 130.0 and line.contains("storm is coming"), "in %.0f s, right away %s, then: %s" % [Weather.storm_in, at_once < INF, line.replace("\n", " / ")])
		var kept := jobs.pack()
		var sky := Weather.pack()
		jobs.unpack(kept)
		Weather.unpack(sky)
		await ticks(2)
		job = jobs.current
		job.twist.tick(0.1)
		check("%s: and still does after a saved game" % kind, job != null and job.twist.get("stage") == 1 and Weather.storm_in < 130.0)
		Weather.call("_run_storm", Weather.storm_in + 40.0, true)
		job.twist.tick(0.1)
		Weather.end_storm()
		Weather.call("_run_storm", 200.0, true)
		job.twist.tick(0.1)
		check("%s: until it is over" % kind, job.twist.get("stage") == 3 and Weather.storm == 0.0, "stage %s" % job.twist.get("stage"))
		jobs.give_up()
		fair_again()
	check("all the jobs there are were tried", tried > 0, "%d kinds" % tried)
	jobs.set_process(true)
	Weather.day = 1


## What a storm leaves on the boards and on the picture, and where the birds are in the meantime.
func how_it_looks() -> void:
	fair_again()
	var birds := Birds.of(self)
	var here := Vector3(Places.ALL[&"home"].at.x, 0.0, Places.ALL[&"home"].at.y)
	await raft(3, 3)
	(ship.get_node("Anchor") as Anchor).unpack({"x": 0.0, "z": 0.0, "turn": 0.0})
	await ticks(3)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	await seconds(1.0)
	var many := func() -> int: return birds.flying_near(here, 80.0) + birds.standing_near(here, 80.0)
	var before: int = many.call()
	var boards := ship.get_node("DeckWater") as DeckWater
	var view := player.hud.get_node("WetView") as WetView
	check("the boards are dry on a fair day", not boards.visible and not view.visible)
	Weather.bring_storm(97.0, 60.0)
	await seconds(55.0)
	check("the birds go before a storm comes", before > 0 and many.call() == 0, "%d of them before, and %d now" % [before, many.call()])
	check("no rain falls yet, so only a sea that comes over the side can wet the boards", Weather.wet < 0.01 and Weather.rain_at(ship.global_position.x, ship.global_position.z) < 0.01 and not view.visible,
			"wet %.2f, rain %.2f, %.2f on the boards, swell %.2f" % [Weather.wet, Weather.rain_at(ship.global_position.x, ship.global_position.z), boards._deep, Sea.swell])
	fair_again()
	await out_at_sea(3, 40.0)
	player.pitch = 0.8
	var most := 0
	var in_the_way := 0
	for i in 60 * 8:
		await get_tree().physics_frame
		most = maxi(most, view._drops.size())
		for d: Dictionary in view._drops:
			in_the_way += 1 if absf(d.at.x - 0.5) < 0.05 and absf(d.at.y - 0.5) < 0.05 else 0
	check("water stands on the boards", boards.visible and boards.mesh != null and boards._deep > 0.2 and boards._ran != Vector2.ZERO, "%.2f of it" % boards._deep)
	check("a drop runs down the picture now and then", most > 0 and most <= WetView.MOST, "%d at once" % most)
	check("and never over what you look at", in_the_way == 0, "%d" % in_the_way)
	fair_again()
	await seconds(4.0)
	check("and then the picture is dry again", not view.visible and view._drops.is_empty())
