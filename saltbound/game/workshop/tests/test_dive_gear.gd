extends "res://workshop/tests/test_kit.gd"
## What divers use, with real presses: the head torch, a lift bag on a crate, an engine and the ship's bell, and the air pump
## with its hose, alone and with two people.

const OPEN := Vector3(40, 0, 20) ## open water, 11 metres deep
const PAD := 1

var said: Array[String] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.water = 100.0
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	var only := OS.get_environment("ONLY") # ONLY=torch,aboard ./test.sh dive_gear  runs just those
	for part: String in ["torch", "on_the_bottom", "too_little_and_enough", "aboard", "engine", "hooked", "bell", "pump_alone", "with_a_mate"]:
		if only == "" or part in only.split(","):
			await call(part)


# ---------------------------------------------------------------- helpers

func swim_at(at: Vector3, way := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, way), at))
	fresh(player)
	await ticks(4)
	player.needs.air = 100.0


func fresh(who: Player) -> void:
	who.needs.recover()
	who.needs.health = 100.0
	who.needs.water = 100.0
	who.needs.food = 100.0


func until(what: Callable, most: float) -> float:
	for i in roundi(most * 60.0):
		if what.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


func words() -> String:
	return world.hud.use_label.text if world.hud.use_label.is_visible_in_tree() else ""


func has_said(part: String) -> bool:
	return said.any(func(text: String) -> bool: return text.contains(part))


## Under water beside something, looking at it.
func beside(thing: Node3D, off := Vector3(0, 0.0, 1.9)) -> void:
	await swim_at(thing.global_position + off - Vector3.UP * 0.4)
	look_at_spot(thing.global_position)
	await ticks(6)


## Holds the button with your eyes on it, until this is true. Gives back the seconds, or -1.
func hold(on: Callable, what: Callable, most: float) -> float:
	look_at_spot(on.call())
	await ticks(3)
	key(KEY_E, true)
	var took := -1.0
	for i in roundi(most * 60.0):
		if what.call():
			took = i / 60.0
			break
		look_at_spot(on.call())
		await get_tree().physics_frame
	key(KEY_E, false)
	await ticks(3)
	return took


func heavies() -> Array[Heavy]:
	var out: Array[Heavy] = []
	for c in Loose.of(world).all():
		if c is Heavy:
			out.append(c as Heavy)
	return out


func the(kind: StringName) -> Heavy:
	for h in heavies():
		if h.kind == kind:
			return h
	return null


# ---------------------------------------------------------------- the torch

func torch() -> void:
	print("the head torch")
	await put_on_deck(Vector3(-0.8, 0, 1.0))
	var t := HeadTorch.of(player)
	await tap(KEY_T)
	await ticks(4)
	check("without one the button only tells you so", not t.lit and has_said("no light yet"))
	give({&"head_torch": 1})
	await tap(KEY_T)
	await seconds(0.4)
	check("one in your bag goes on your head and lights up", t.worn() and t.lit and t.light.visible and player.pockets.have(&"head_torch") == 0)
	var ahead := -player.head.global_basis.z
	check("it shines where you look", (-t.light.global_basis.z).dot(ahead) > 0.99 and t.light.global_position.distance_to(player.head.global_position) < 0.25, "%.3f" % (-t.light.global_basis.z).dot(ahead))
	check("one lamp for each person, and no shadows", t.light is SpotLight3D and not t.light.shadow_enabled)
	give({&"dive_mask": 1})
	check("a mask goes on with it", player.outfit.put_on(&"dive_mask") == "" and t.worn() and player.outfit.wears(&"dive_mask"))
	await swim_at(OPEN + Vector3(0, -8, 0))
	await seconds(0.5)
	check("it goes on shining under water", player.eyes_under and t.light.visible and t.light.light_energy > 1.0, "%.1f" % t.light.light_energy)
	await tap(KEY_T)
	await seconds(0.4)
	check("and off again", not t.lit and not t.light.visible)
	await tap(KEY_T)
	var kept := Saves.as_from_a_file(world.saves.pack_person(player))
	check("it is still on your head after saving", JSON.stringify(kept).contains("head_torch"))
	player.outfit.take_off(&"light")
	await seconds(0.3)
	check("take it off and the light is gone", not t.lit and not t.light.visible)
	player.outfit.take_off(&"face")
	player.pockets.goods.clear()
	player.needs.give_torch()
	check("one that you find goes on your head", t.worn())
	player.outfit.take_off(&"light")
	player.pockets.goods.clear()


# ---------------------------------------------------------------- lift bags

func on_the_bottom() -> void:
	print("heavy things")
	await swim_at(OPEN + Vector3(0, -1.4, 0))
	await seconds(5.0)
	var all := heavies().filter(func(h: Heavy) -> bool: return Places.far_from(&"town", h.global_position.x, h.global_position.z) > 150.0) # two more lie in the harbour
	var where := ""
	for h in all:
		where += "%s %.1f%s  " % [h.kind, h.global_position.y, "" if h.resting else " moving"]
	check("six of them lie still on the sea bed", all.size() == 6 and all.all(func(h: Heavy) -> bool: return h.resting and h.global_position.y < -8.0 and h.global_position.y > -11.2), where)
	check("each is in the group", all.all(func(h: Heavy) -> bool: return h.is_in_group(&"heavy")))
	check("each is worth something", all.all(func(h: Heavy) -> bool: return not h.holds.is_empty()))


func too_little_and_enough() -> void:
	print("a crate and a lift bag")
	var crate := the(&"salvage_crate")
	await beside(crate)
	check("too heavy to swim up with", words().contains("lift bag"), words())
	await tap(KEY_E)
	check("and there is nothing you can do", crate.lift.bags.is_empty() and player.carrying == null)
	give({&"lift_bag": 1})
	await ticks(4)
	check("with a bag you can tie it on", words().contains("Tie"), words())
	await tap(KEY_E)
	await ticks(4)
	check("it is tied on", crate.lift.bags.size() == 1 and player.pockets.have(&"lift_bag") == 0)
	check("then you can breathe into it", words().contains("breathe"), words())
	var lay := crate.global_position.y
	var before := player.needs.air_left()
	var bag := func() -> Vector3: return crate.lift.top() + Vector3.DOWN * 0.3
	await hold(bag, func() -> bool: return crate.lift.share() > 0.35, 3.0)
	await seconds(1.5)
	check("a little air does not move it", crate.lift.share() > 0.35 and crate.global_position.y - lay < 0.05 and crate.resting, "%.0f%%" % (crate.lift.share() * 100.0))
	check("and costs you breath", before - player.needs.air_left() > 3.5, "%.1f s" % (before - player.needs.air_left()))
	await hold(bag, func() -> bool: return crate.lift.share() > 0.72, 3.0)
	await swim_at(OPEN + Vector3(0, -1.4, 0))
	await seconds(14.0)
	var hangs := crate.global_position.y
	check("too little and it hangs part of the way up", hangs > lay + 1.0 and hangs < -4.0 and absf(crate.linear_velocity.y) < 0.1, "%.0f%%, %.1f m, %.2f m/s" % [crate.lift.share() * 100.0, hangs, crate.linear_velocity.y])
	# saved half way, and back again
	var d: Dictionary = JSON.parse_string(JSON.stringify(crate.pack()))
	var at := crate.global_transform
	var share := crate.lift.share()
	crate.queue_free()
	crate = Loose.of(world).drop(&"salvage_crate", at, Vector3.ZERO, d) as Heavy
	await seconds(1.0)
	check("saved half way up, it is still there with its bag", crate.lift.bags.size() == 1 and absf(crate.lift.share() - share) < 0.02 and absf(crate.global_position.y - hangs) < 0.6, "%.2f, %.1f m" % [crate.lift.share(), crate.global_position.y])
	await beside(crate)
	var left := player.needs.air_left()
	bag = func() -> Vector3: return crate.lift.top() + Vector3.DOWN * 0.3
	var full: float = await hold(bag, func() -> bool: return crate.lift.share() >= 1.0, 4.0)
	check("a bit more", full >= 0.0, "%.1f s, %.1f s of breath" % [full, left - player.needs.air_left()])
	var fastest := [0.0]
	var up: float = await until(func() -> bool:
		fastest[0] = maxf(fastest[0], crate.linear_velocity.y)
		return crate.lift.afloat(), 25.0)
	check("and it goes up by itself, faster and faster", up > 2.0 and fastest[0] > 0.8, "%.1f s, %.1f m/s at most" % [up, fastest[0]])
	await seconds(4.0)
	check("there it floats", crate.lift.afloat() and crate.lift.top().y > -0.6 and crate.lift.top().y < 1.0, "%.2f" % crate.lift.top().y)
	# a tow
	await swim_at(Vector3(crate.global_position.x, -1.4, crate.global_position.z + 1.9))
	await seconds(0.8)
	look_at_spot(crate.lift.top() + Vector3.DOWN * 0.1)
	await ticks(5)
	check("you can take it in tow", words().contains("Tow"), words())
	await tap(KEY_E)
	var from := crate.global_position
	player.yaw = 0.0
	player.pitch = 0.0
	player.yaw = PI
	key(KEY_W, true)
	await seconds(8.0)
	key(KEY_W, false)
	var moved := crate.global_position.distance_to(from)
	check("and swim off with it", moved > 4.0 and crate.lift.towed_by == player, "%.1f m" % moved)
	await tap(KEY_E)
	await ticks(4)
	check("until you let go of the rope", crate.lift.towed_by == null and crate.state == Carried.State.LOOSE)


## The crate from before, beside the raft.
func aboard() -> void:
	print("heaving it aboard")
	await raft(3, 3)
	var crate := Loose.of(world).drop(&"salvage_crate", ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.4, 3.6)), Vector3.ZERO, {"bags": {"air": [0.8]}}) as Heavy
	await seconds(1.0)
	await put_on_deck(Vector3(0.0, 0, 1.9))
	look_at_spot(crate.lift.top())
	await ticks(6)
	check("from the raft you can heave it aboard", words().contains("heave"), "%s, %s" % [words(), ship.to_local(crate.global_position)])
	player.pockets.goods.clear()
	var took: float = await hold(func() -> Vector3: return crate.lift.top(), func() -> bool: return crate.aboard == ship, 4.0)
	await seconds(1.2)
	check("it lands on the deck", took > 1.0 and crate.aboard == ship and absf(crate.position.y - crate.size.y * 0.5) < 0.1 and ship.deck.covers(crate.position), "%.1f s, %s" % [took, crate.position])
	check("and you have your bag back", player.pockets.have(&"lift_bag") == 1)
	await put_on_deck(crate.position * Vector3(1, 0, 1) + (Vector3(0, 0, 1.2) if crate.position.z < 0.0 else Vector3(0, 0, -1.2)))
	look_at_spot(crate.global_position)
	await ticks(6)
	check("there you can open it", words().contains("open"), words())
	var lies := crate.global_position
	await hold(func() -> Vector3: return lies, func() -> bool: return player.pockets.have(&"metal") > 0, 3.0)
	check("and keep what is in it", not is_instance_valid(crate) and player.pockets.have(&"metal") == 2 and player.pockets.have(&"cloth") == 3, str(player.pockets.goods))


func engine() -> void:
	print("an engine takes two")
	var e := the(&"engine_block")
	give({&"lift_bag": 2})
	await beside(e)
	await tap(KEY_E)
	await ticks(4)
	var bag := func() -> Vector3: return e.lift.top() + Vector3.DOWN * 0.3
	await hold(bag, func() -> bool: return e.lift.air() >= 1.0, 6.0)
	look_at_spot(e.global_position)
	await ticks(4)
	check("one full bag is not enough", e.lift.share() < 1.0 and words().contains("another"), words())
	await tap(KEY_E)
	await ticks(4)
	check("tie on another", e.lift.bags.size() == 2, "%d" % e.lift.bags.size())
	player.needs.air = 100.0
	await hold(bag, func() -> bool: return e.lift.share() >= 1.0, 5.0)
	var up: float = await until(func() -> bool: return e.lift.afloat(), 30.0)
	check("and up it comes", up > 0.0, "%.1f s" % up)


## The engine again, with the hook from the deck.
func hooked() -> void:
	print("on the hook")
	await raft(3, 3)
	var e := the(&"engine_block")
	if e.lift.bags.is_empty():
		e.lift.tie_on(1.0)
		e.lift.tie_on(0.6)
	e.let_go(ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.4, 10.0)), Vector3.ZERO)
	await seconds(1.0)
	await put_on_deck(Vector3(0.0, 0, 1.9), PI)
	var hook := player.hands.tool_named(&"hook") as HookTool
	player.hands.holding = &"hook"
	await seconds(1.0)
	var caught := false
	for i in 6:
		var goal := e.lift.top()
		look_at_spot(goal + Vector3(0, -0.2 + 0.25 * i, 0))
		mouse(MOUSE_BUTTON_LEFT, true)
		await until(func() -> bool: return hook.power >= 0.55, 3.0)
		mouse(MOUSE_BUTTON_LEFT, false)
		await until(func() -> bool: return hook.state == HookTool.State.OUT or hook.state == HookTool.State.IN_HAND, 4.0)
		await ticks(3)
		if hook.load_on == e:
			caught = true
			break
		await until(func() -> bool: return hook.state == HookTool.State.IN_HAND, 8.0) if hook.state != HookTool.State.OUT else await reel(hook)
	check("the hook holds on to the bag", caught and e.state == Carried.State.TOWED)
	mouse(MOUSE_BUTTON_LEFT, true)
	await until(func() -> bool: return hook.load_on == null, 15.0)
	mouse(MOUSE_BUTTON_LEFT, false)
	var gap := Vector2(e.global_position.x - player.global_position.x, e.global_position.z - player.global_position.z).length()
	check("and brings it to the side of the raft", gap < 3.0, "%.1f m" % gap)


func reel(hook: HookTool) -> void:
	mouse(MOUSE_BUTTON_LEFT, true)
	await until(func() -> bool: return hook.state == HookTool.State.IN_HAND or hook.state == HookTool.State.BACK, 12.0)
	mouse(MOUSE_BUTTON_LEFT, false)
	await until(func() -> bool: return hook.state == HookTool.State.IN_HAND, 3.0)


func bell() -> void:
	print("the ship's bell")
	var b: ShipBell = null
	for c in Loose.of(world).all():
		if c is ShipBell:
			b = c as ShipBell
	check("it is in the wreck", b != null)
	if b == null:
		return
	b.let_go(Transform3D(Basis.IDENTITY, OPEN + Vector3(0, -10.6, 0)), Vector3.ZERO)
	await seconds(3.0)
	player.pockets.goods.clear()
	await beside(b, Vector3(0, 0.2, 1.7))
	check("too heavy to swim up with", words().contains("lift bag"), words())
	give({&"lift_bag": 1})
	await tap(KEY_E)
	await ticks(4)
	look_at_spot(b.global_position + Vector3.UP * 0.5)
	await ticks(4)
	await hold(func() -> Vector3: return b.lift.top() + Vector3.DOWN * 0.3, func() -> bool: return b.lift.share() >= 1.0, 5.0)
	var up: float = await until(func() -> bool: return b.lift.afloat(), 30.0)
	check("a bag brings it up", up > 0.0, "%.1f s" % up)
	await raft(3, 3)
	player.pockets.goods.clear()
	b.let_go(ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.1, 3.4)), Vector3.ZERO)
	await seconds(1.0)
	await put_on_deck(Vector3(0.0, 0, 1.9))
	await hold(func() -> Vector3: return b.lift.top(), func() -> bool: return b.aboard == ship, 4.0)
	await seconds(1.2)
	check("it can be heaved aboard, and you have the bag back", b.aboard == ship and ship.deck.covers(b.position) and player.pockets.have(&"lift_bag") == 1, "%s" % b.position)
	await put_on_deck(b.position * Vector3(1, 0, 1) + Vector3(0, 0, -1.1 if b.position.z > 0.0 else 1.1))
	look_at_spot(b.global_position)
	await ticks(6)
	check("there it is like any other treasure", words().contains("Pick up"), words())
	await tap(KEY_E)
	await ticks(4)
	check("and you can carry it", player.carrying == b)
	player.put_down()
	await seconds(0.5)


# ---------------------------------------------------------------- the pump

func pump_alone() -> void:
	print("the pump, alone")
	await raft(4, 4)
	player.pockets.goods.clear()
	var p := ship.deck.add_thing(&"pump", Vector2i(0, 0), 0) as AirPump
	var stand := ship.to_local(p.to_global(Vector3(0, 0, 0.95)))
	await put_on_deck(stand)
	look_at_spot(p.beam.global_transform * Vector3(0, 0, 0.60))
	await ticks(5)
	check("the bar is there to pump", words().contains("Pump"), words())
	for spot: Vector3 in [Vector3(0, 0.6, -0.08), Vector3(0.27, 0.45, 0.02), Vector3(0, 0.8, 0.1), Vector3(0, 0.85, -0.35)]:
		look_at_spot(p.global_transform * spot)
		await ticks(4)
		check("and anywhere else on it as well", words().contains("Pump"), words())
	look_at_spot(p.beam.global_transform * Vector3(0, 0, 0.60))
	await ticks(4)
	# in time: a press each time it comes up
	var strokes := 0
	for i in 60 * 14:
		await get_tree().physics_frame
		if p._stroke < 0.0 and p.air < AirPump.MOST - 0.1 and i % 4 == 0:
			key(KEY_E, true)
			strokes += 1
			await ticks(2)
			key(KEY_E, false)
			await ticks(2)
		if p.air >= AirPump.MOST - 0.1:
			break
	check("a few strokes in time fill it", p.air >= AirPump.MOST - 0.1 and strokes <= 11, "%d strokes, %.0f s" % [strokes, p.air])
	check("both hands are on the bar", BenchWork.of(player).bench == p and player.hands.holding == &"bench_work")
	await seconds(1.5)
	check("and then they let go", player.hands.holding != &"bench_work")
	p.air = 0.0
	key(KEY_E, true)
	await seconds(5.0)
	key(KEY_E, false)
	check("holding the button pumps as well, slower", p.air > 9.0 and p.air < 24.0, "%.0f s in 5" % p.air)
	p.air = AirPump.MOST
	look_at_spot(p.mouthpiece.global_position)
	await ticks(5)
	check("the mouthpiece hangs beside it", words().contains("mouthpiece"), words())
	await tap(KEY_E)
	await ticks(3)
	check("you take it", p.user == player and p.hose.visible)
	await swim_at(ship.to_global(Vector3(0, -8, 5.0)))
	check("and it comes with you", p.user == player)
	player.needs.air = 40.0
	await seconds(4.0)
	check("down there it fills your lungs", player.needs.air > 99.0 and player.needs.fed > 0.0 and world.hud.get_node("AirRing").visible, "%.0f" % player.needs.air)
	check("a second of air for each second", absf(AirPump.MOST - 4.0 - p.air) < 0.6, "%.1f left" % p.air)
	p.air = 1.5
	await seconds(3.0)
	check("until the tank is empty", p.air <= 0.0 and player.needs.fed <= 0.0 and player.needs.air < 100.0)
	p.air = 30.0
	# as far as it goes
	player.yaw = PI
	player.pitch = 0.0
	key(KEY_W, true)
	await seconds(14.0)
	var far := player.head.global_position.distance_to(p.global_position)
	check("the hose holds you back at its end", p.user == player and far > 23.0 and far < 28.0, "%.1f m" % far)
	key(KEY_W, false)
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.pack()))
	check("the air in the tank is saved", absf(float(d.air) - p.air) < 0.2)
	await put_on_deck(stand)
	look_at_spot(p.global_transform * Vector3(-0.40, 0.45, -0.20))
	await ticks(5)
	check("you can hang it up again", words().contains("Hang"), words())
	await tap(KEY_E)
	await ticks(3)
	check("and it is back on its hook", p.user == null and not p.hose.visible)


func with_a_mate() -> void:
	print("one pumps, one dives")
	await raft(4, 4)
	var p := ship.deck.piece_at(Vector2i(0, 0)).thing as AirPump
	if p == null:
		p = ship.deck.add_thing(&"pump", Vector2i(0, 0), 0) as AirPump
	var two := world.come_in(PlayerInput.Kind.CONTROLLER, PAD)
	await seconds(0.5)
	two.needs.process_mode = Node.PROCESS_MODE_INHERIT
	fresh(two)
	p.air = 0.0
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), p.to_global(Vector3(-0.9, 0.05, 0.6))))
	await seconds(0.4)
	var way := p.mouthpiece.global_position - two.camera.global_position
	two.yaw = atan2(-way.x, -way.z) - ship.global_rotation.y
	two.pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await ticks(5)
	button(JOY_BUTTON_X, true, PAD)
	await ticks(3)
	button(JOY_BUTTON_X, false, PAD)
	await ticks(3)
	check("the other one takes the mouthpiece", p.user == two)
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0, -7, 5.0))))
	fresh(two)
	await put_on_deck(ship.to_local(p.to_global(Vector3(0, 0, 0.95))))
	look_at_spot(p.beam.global_transform * Vector3(0, 0, 0.60))
	await ticks(5)
	two.needs.air = 30.0
	key(KEY_E, true)
	await seconds(8.0)
	key(KEY_E, false)
	check("while you pump, they breathe", two.eyes_under and two.needs.air > 99.0 and two.needs.fed > 0.0, "%.0f, %.0f s in the tank" % [two.needs.air, p.air])
	check("the hose is drawn from the raft to them", p.seen.visible and p.on_deck.visible)
	var face := two.head.global_position
	check("and into the mouth of their body", p.seen.layers == two.body_layer and p.hose.layers == two.own_layer and p.mouthpiece.global_position.distance_to(face) < 0.6, "%.2f m from their eyes" % p.mouthpiece.global_position.distance_to(face))
	var t := HeadTorch.of(two)
	two.pockets.add(&"head_torch", 1, true)
	button(JOY_BUTTON_DPAD_DOWN, true, PAD)
	await ticks(3)
	button(JOY_BUTTON_DPAD_DOWN, false, PAD)
	await seconds(0.4)
	check("they put their own torch on", t.lit and t.light.visible and not HeadTorch.of(player).lit)
	var lamps := two.get_node(^"Body").find_children("head_torch*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree())
	check("and you see it on their head", lamps.size() == 3 and lamps.all(func(m: MeshInstance3D) -> bool: return m.layers == two.body_layer), "%d parts" % lamps.size())
	world.go_out()
	await ticks(5)
	check("the hose lets go of somebody who leaves", p.user == null or not is_instance_valid(p.user))
