extends "res://workshop/tests/test_kit.gd"
## Building ashore, with real presses: a hut on posts, what it refuses and says, walking through it, a door, taking it
## apart, sleeping and waking there, saving it, a hut on the raft, and what a big house costs to draw.

const SPOT := Vector3(-30.0, 0.0, -54.0) ## open sand in the middle of the home island
const F := Saves.FOLDER

var b: Builder
var panel: BuildPanel
var land: Land
var plot: Plot


func _init() -> void:
	peaceful = true


func run() -> void:
	find_everything()
	await starting_a_house()
	await growing_it()
	await steps_and_walking()
	await walls_and_a_roof()
	await a_door()
	await things_ashore()
	await taking_apart()
	await where_it_cannot_go()
	await saving_it()
	await sleeping_there()
	await upstairs()
	await on_the_raft()
	await raiders()
	await a_big_house()


# ---------------------------------------------------------------- helpers

func find_everything() -> void:
	b = player.builder
	panel = world.hud.get_node("CraftList/Panel")
	land = Land.of(player)


func ground(x: float, z: float) -> float:
	return land.ground_at(Vector3(x, 0, z))


## Puts you on the sand, looking that way in degrees. 0 is out over the bow of the raft.
func stand(x: float, z: float, degrees := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(x, ground(x, z) + 0.1, z)))
	player.pitch = 0.0
	await seconds(0.4)


## Puts you on the floor of the house.
func stand_in(at: Vector3, facing := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, plot.global_rotation.y + facing), plot.to_global(at + Vector3.UP * 0.05)))
	player.pitch = 0.0
	await seconds(0.4)


func stock_up() -> void:
	player.pockets.turn_out()
	give({&"timber": 60, &"rope": 12, &"palm_leaf": 40, &"scrap": 24, &"plastic": 12, &"stone": 10})


func have(kind: StringName) -> int:
	return player.pockets.have(kind)


## Looks at a point of the house and waits a moment.
func aim(at: Vector3) -> void:
	look_at_spot(plot.to_global(at))
	await ticks(3)


## Goes to a piece the way a person does: T for the group, X along it.
func choose(kind: StringName) -> void:
	if not b.active:
		await tap(KEY_B)
		await ticks(3)
	for i in 6:
		if Builder.group_of(b.kind) != Builder.group_of(kind):
			await tap(KEY_T)
			await ticks(2)
	for i in 24:
		if b.kind != kind:
			await tap(KEY_X)
			await ticks(2)


func stop_building() -> void:
	if b.active:
		await tap(KEY_B)
		await ticks(3)


func hold_e(time := 0.7) -> void:
	key(KEY_E, true)
	await seconds(time)
	key(KEY_E, false)
	await ticks(3)


func walls_there() -> int:
	return plot.deck.frame.parts.size()


## The middle of an edge at eye height, measured from the house.
func edge(cell: Vector2i, side: int, high := 0.6) -> Vector3:
	return Deck.centre_of(cell) + Vector3(Deck.SIDES[side].x, 0, Deck.SIDES[side].y) * 0.75 + Vector3.UP * high


# ---------------------------------------------------------------- the tests

func starting_a_house() -> void:
	await stand(SPOT.x, SPOT.z, 0.0)
	stock_up()
	player.pitch = -0.5
	await tap(KEY_B)
	await ticks(4)
	check("B starts building on the sand, with a floor", b.active and b.kind == &"floor" and b.starting and b.found and b.trouble() == "", b.trouble())
	await get_tree().process_frame
	check("the drawing shows a floor on posts", b._ghost.visible and b._ghost.kind == &"foundation" and panel.title.text == "Floor on posts", panel.title.text)
	var before := have(&"timber")
	await click()
	await seconds(0.8)
	plot = land.plots[0] if not land.plots.is_empty() else null
	check("one press lays it", plot != null and plot.deck.floors.size() == 1 and have(&"timber") == before - 3, "%d timber gone" % (before - have(&"timber")))
	var under := land.ground_under(plot.global_transform * Transform3D(Basis.IDENTITY, Deck.centre_of(Vector2i.ZERO)))
	check("level, and a little over the sand", plot.global_position.y - under.y > 0.09 and plot.global_position.y - under.x < 1.61 and plot.global_basis.y.dot(Vector3.UP) > 0.9999, "%.2f to %.2f m" % [plot.global_position.y - under.y, plot.global_position.y - under.x])
	check("with steps on your side", plot.deck.frame.parts.size() == 1 and plot.deck.frame.parts.values()[0].kind == &"steps")
	check("and you can go straight on building", b.active and b._ship == plot)


func growing_it() -> void:
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var here := plot.to_global(Deck.centre_of(cell) + Vector3(0, 0, 2.6 if cell.y == 0 else 0.9))
		if plot.deck.floors.has(cell + Vector2i(0, 1)):
			await stand_in(Deck.centre_of(cell + Vector2i(0, 1)))
		else:
			await stand(here.x, here.z)
		if not b.active:
			await tap(KEY_B)
			await ticks(3)
		await choose(&"floor")
		await aim(Deck.centre_of(cell))
		if b.trouble() != "":
			print("        %s: %s" % [cell, b.trouble()])
		await click()
		await seconds(0.3)
	check("floors snap to the first one", plot.deck.floors.size() == 6 and land.plots.size() == 1, "%d floors in %d houses" % [plot.deck.floors.size(), land.plots.size()])
	check("they share their posts", plot.deck.frame._posts.size() == 12, "%d posts" % plot.deck.frame._posts.size())
	await stop_building()


func steps_and_walking() -> void:
	var steps: Frame.Part = plot.deck.frame.parts.values()[0]
	var foot := plot.to_global(Frame.where(steps.slot, 0) * Vector3(0, 0, -3.2))
	await stand(foot.x, foot.z)
	face(plot.to_global(Deck.centre_of(steps.cell())))
	key(KEY_W, true)
	await seconds(1.6)
	key(KEY_W, false)
	await seconds(0.2)
	var at := plot.to_local(player.global_position)
	check("you walk up the steps onto the floor", player.ship == plot and absf(at.y) < 0.03 and player.is_on_floor(), "at %s" % at.snappedf(0.01))
	var stuck := 0
	for cell: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(0, 0)]:
		face(plot.to_global(Deck.centre_of(cell)))
		key(KEY_W, true)
		for i in 180:
			await ticks(1)
			var out := plot.to_global(Deck.centre_of(cell)) - player.global_position
			if Vector2(out.x, out.z).length() < 0.2:
				break
			face(plot.to_global(Deck.centre_of(cell)))
			if i == 179:
				stuck += 1
		key(KEY_W, false)
	check("and all over it without catching on a join", stuck == 0 and player.ship == plot)
	check("your steps sound like boards", player.ground() == &"wood")


func walls_and_a_roof() -> void:
	stock_up()
	await stand_in(Deck.centre_of(Vector2i(0, 0)))
	# the front is +z. A door there, windows at the back, walls round the rest
	var plan := [[Vector2i(-1, 0), 2, &"wall"], [Vector2i(0, 0), 2, &"doorway"], [Vector2i(1, 0), 2, &"window"], [Vector2i(1, 0), 1, &"wall"], [Vector2i(-1, 0), 3, &"wall"]]
	var back := [[Vector2i(-1, -1), 0, &"wall"], [Vector2i(0, -1), 0, &"window"], [Vector2i(1, -1), 0, &"wall_tin"], [Vector2i(1, -1), 1, &"wall_tin"], [Vector2i(-1, -1), 3, &"wall"]]
	var wrong: Array[String] = []
	for half: Array in [plan, back]:
		await stop_building()
		await stand_in(Deck.centre_of(Vector2i(0, 0)) if half == plan else Deck.centre_of(Vector2i(0, -1)))
		for one: Array in half:
			await choose(one[2])
			await aim(edge(one[0], one[1]))
			if b.trouble() != "":
				wrong.append("%s %s: %s" % [one[0], one[2], b.trouble()])
			await click()
			await seconds(0.25)
			if plot.deck.frame.parts.get(Frame.edge(one[0], one[1], 0)) == null or plot.deck.frame.parts[Frame.edge(one[0], one[1], 0)].kind != one[2]:
				wrong.append("no %s at %s" % [one[2], one[0]])
	check("walls go up on the edges you look at", wrong.is_empty(), ", ".join(wrong))
	await aim(edge(Vector2i(0, -1), 0))
	await choose(&"window")
	check("two can't stand on one edge", not b.found and b.trouble().contains("there already"), b.trouble())
	wrong.clear()
	for cell: Vector2i in plot.deck.floors.keys():
		await stop_building()
		await stand_in(Deck.centre_of(Vector2i(0, cell.y)))
		await choose(&"roof_palm")
		await aim(Deck.centre_of(cell) + Vector3.UP * 2.4 + Vector3(0.05 if cell.x == 0 else 0.0, 0, -0.05))
		if b.trouble() != "":
			wrong.append("%s: %s" % [cell, b.trouble()])
		await click()
		await seconds(0.25)
	check("a roof goes over every piece", plot.deck.floors.keys().all(func(c: Vector2i) -> bool: return plot.deck.frame.is_covered(c)), ", ".join(wrong))
	await stop_building()
	var high := 0.0
	for p: Vector3 in ((plot.deck.frame._roofs[0][1] as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces():
		high = maxf(high, p.y)
	check("and it rises to a ridge in the middle", high > 0.9 and high < 1.6, "%.2f m" % high)


func a_door() -> void:
	var door: Door = plot.deck.frame.parts[Frame.edge(Vector2i(0, 0), 2, 0)].node
	await stand_in(Deck.centre_of(Vector2i(0, 0)), PI)
	key(KEY_W, true)
	await seconds(1.0)
	key(KEY_W, false)
	check("a shut door keeps you in", plot.to_local(player.global_position).z < 1.3, "%.2f" % plot.to_local(player.global_position).z)
	look_at_spot(door.global_position + Vector3.UP * 1.1)
	await seconds(0.2)
	check("it can be opened", player._target != null and player._target.prompt(player) == "Open the door", str(player._target))
	await tap(KEY_E)
	await seconds(0.7)
	check("and it opens", door.open)
	face(door.to_global(Vector3(0, 0, -2.0) if door.to_local(player.global_position).z > 0.0 else Vector3(0, 0, 2.0)))
	key(KEY_W, true)
	await seconds(1.1)
	key(KEY_W, false)
	await seconds(0.2)
	check("you walk out through it", plot.to_local(player.global_position).z > 1.9, "%.2f" % plot.to_local(player.global_position).z)
	look_at_spot(door._leaf.to_global(Vector3(0.5, 1.1, 0)))
	await seconds(0.2)
	await tap(KEY_E)
	await seconds(0.7)
	check("and shut it behind you", not door.open)


func things_ashore() -> void:
	stock_up()
	await stand_in(Deck.centre_of(Vector2i(0, -1)))
	for one: Array in [[&"bunk", Vector2i(1, -1)], [&"locker", Vector2i(-1, -1)], [&"still", Vector2i(-1, 0)]]:
		if one[0] == &"still":
			await stop_building()
			await stand_in(Deck.centre_of(Vector2i(0, 0)))
		await choose(one[0])
		await aim(Deck.centre_of(one[1]) + Vector3.UP * 0.1)
		await click()
		await seconds(0.3)
		var t: Thing = plot.deck.floors[one[1]].thing
		check("a %s stands ashore" % one[0], t != null and t.kind == one[0], b.trouble())
	await choose(&"floor")
	check("nets and edge guards are only for the raft", not b.in_group(&"floors").has(&"net") and not b.in_group(&"floors").has(&"guard"))
	await stop_building()
	(plot.deck.floors[Vector2i(-1, -1)].thing as Locker).goods[&"timber"] = 9
	player.pockets.turn_out()
	check("a locker ashore pays for what you build there", player.pockets.have(&"timber") == 9, "%d" % player.pockets.have(&"timber"))


func taking_apart() -> void:
	stock_up()
	await stand_in(Deck.centre_of(Vector2i(0, 0)))
	await choose(&"wall")
	await aim(edge(Vector2i(1, 0), 1, 1.2))
	check("looking at a wall offers to take it apart", b.undo.get("kind") == &"wall" and panel.buttons.text.contains("take apart"), str(b.undo))
	var one := plot.deck.frame.parts.size()
	var had := have(&"timber")
	await hold_e()
	check("it comes away while others hold the roof", plot.deck.frame.parts.size() == one - 1 and have(&"timber") == had + 3, "%d parts, %d timber" % [plot.deck.frame.parts.size(), have(&"timber")])
	await aim(edge(Vector2i(1, 0), 1, 1.2))
	await click()
	await seconds(0.3)
	check("and can go back", plot.deck.frame.parts.size() == one)
	await aim(Deck.centre_of(Vector2i(0, 0)) + Vector3(0.3, 0, -0.4))
	player.pitch = -1.45
	await ticks(3)
	await hold_e()
	check("not the floor you stand on", plot.deck.floors.size() == 6)
	# a lean-to of its own: a floor, one wall and a roof on it
	var far := land.new_plot(Transform3D(Basis.IDENTITY, Vector3(SPOT.x - 9.0, ground(SPOT.x - 9.0, SPOT.z) + 0.8, SPOT.z)))
	far.deck.add_floor(&"floor", Vector2i.ZERO)
	far.deck.frame.put(&"wall", Frame.edge(Vector2i.ZERO, 0, 0))
	far.deck.frame.put(&"roof_palm", Vector4i(0, 0, Frame.Place.ROOF, 0))
	await stop_building()
	var mine := plot
	plot = far
	await stand_in(Deck.centre_of(Vector2i.ZERO) + Vector3(0, 0, 0.3))
	await choose(&"wall")
	await aim(edge(Vector2i.ZERO, 0, 1.2))
	await hold_e()
	check("what holds up the roof can't go first", far.deck.frame.parts.size() == 2 and panel.says.text.contains("roof rests on it"), panel.says.text)
	await aim(Deck.centre_of(Vector2i.ZERO) + Vector3(0.0, 2.7, -0.3))
	check("looking up finds the roof", b.undo.get("kind") == &"roof_palm", str(b.undo))
	await hold_e()
	await aim(edge(Vector2i.ZERO, 0, 1.2))
	await hold_e()
	check("the roof goes, and then the wall", far.deck.frame.parts.is_empty(), str(far.deck.frame.parts.size()))
	await stop_building()
	var beside := far.to_global(Vector3(0.75, 0, 3.0))
	await stand(beside.x, beside.z)
	await tap(KEY_B)
	await ticks(3)
	await aim(Deck.centre_of(Vector2i.ZERO))
	await hold_e()
	await seconds(0.3)
	check("and with the last floor the house is gone", far.deck.floors.is_empty() and Land.decks(player).size() == 2)
	await stop_building()
	plot = mine


func where_it_cannot_go() -> void:
	stock_up()
	var island := world.get_node("HomeIsland")
	var palm := island.get_node("Trees").get_child(0) as Node3D
	var rock: Node3D = null
	for r: Node3D in island.get_node("Rocks").get_children():
		if ground(r.global_position.x, r.global_position.z) > 0.5 and (rock == null or r.scale.x > rock.scale.x):
			rock = r
	for one: Array in [[palm, "tree"], [rock, "rock"]]:
		var at := (one[0] as Node3D).global_position
		var best := ""
		for i in 8: # from whichever side there is ground to stand on
			var from := at + Vector3(2.4, 0, 0).rotated(Vector3.UP, i * PI / 4.0)
			if absf(ground(from.x, from.z) - ground(at.x, at.z)) > 0.35:
				continue
			await stand(from.x, from.z)
			look_at_spot(Vector3(at.x, ground(at.x, at.z), at.z))
			await ticks(2)
			await tap(KEY_B)
			await ticks(4)
			best = b.trouble()
			await stop_building()
			if best.contains(one[1]):
				break
		check("not through a %s, and it says so" % one[1], best.contains(one[1]), best)
	# out over the lagoon until it is too deep
	var from := Vector3(-13, 0, -33)
	var way := (SPOT - from).normalized()
	var shore := from
	while ground(shore.x, shore.z) < -0.45:
		shore += way * 0.25
	await stand(shore.x, shore.z)
	face(from)
	player.pitch = -0.35
	await tap(KEY_B)
	await ticks(4)
	var words := b.trouble()
	check("nor start in deep water, or in the shallows it can", words == "" or words.contains("deep"), "%s, %.1f m" % [words, land.ground_under(b.site).x])
	await stop_building()


func saving_it() -> void:
	var floors := plot.deck.floors.size()
	var parts := plot.deck.frame.parts.size()
	var at := plot.global_transform
	(plot.deck.frame.parts[Frame.edge(Vector2i(0, 0), 2, 0)].node as Door).swing(true, true)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(land.pack()))
	await open_world()
	find_everything()
	land.unpack(kept)
	await seconds(0.5)
	plot = land.plots[0] if not land.plots.is_empty() else null
	check("a house comes back as it was", plot != null and plot.deck.floors.size() == floors and plot.deck.frame.parts.size() == parts and plot.global_transform.is_equal_approx(at), "%d floors, %d parts" % [plot.deck.floors.size(), plot.deck.frame.parts.size()])
	check("with what was in the locker", (plot.deck.floors[Vector2i(-1, -1)].thing as Locker).goods.get(&"timber", 0) == 9)
	check("and the door still open", (plot.deck.frame.parts[Frame.edge(Vector2i(0, 0), 2, 0)].node as Door).open)
	var broken := kept.duplicate(true)
	for d: Dictionary in broken.plots[0].deck:
		if d.kind == "wall":
			d["place"] = "over there"
		if d.kind == "floor" and d.x == 1:
			d["thing"] = 7
	broken.plots.append({"deck": [{"kind": "wall", "x": 0, "y": 0, "place": 0}, 3, "?"], "x": "far"})
	land.unpack(broken)
	await seconds(0.3)
	check("a damaged one does no harm", land.plots.size() == 1 and land.plots[0].deck.floors.size() == floors, "%d houses" % land.plots.size())
	land.unpack({})
	check("nor does an old save with no houses in it", land.plots.is_empty())
	land.unpack(kept)
	await seconds(0.3)
	plot = land.plots[0]


func sleeping_there() -> void:
	var bunk := plot.deck.floors[Vector2i(1, -1)].thing as Bunk
	ship.global_position = ship.global_position
	await stand_in(Deck.centre_of(Vector2i(0, -1)))
	player.needs.until_tired = 0.0
	look_at_spot(bunk.global_position + Vector3.UP * 0.25)
	await seconds(0.2)
	check("a bunk ashore can be slept in", player._target != null and player._target.prompt(player) == "Rest a while")
	await tap(KEY_E)
	await seconds(4.0)
	check("you get up beside it", player.global_position.distance_to(bunk.global_position) < 1.2, "%.1f m" % player.global_position.distance_to(bunk.global_position))
	await put_on_deck(Vector3(0.75, 0, 0.75))
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.harm(500.0, &"bite")
	await seconds(5.0)
	check("and that is where you wake if you pass out on the raft", player.global_position.distance_to(bunk.global_position) < 1.2, "%.1f m" % player.global_position.distance_to(bunk.global_position))
	var bed: Dictionary = (player.get_node("Sleeper") as Sleeper).pack()
	check("it is remembered with you", Saves.yes(bed, "ashore") and JSON.parse_string(JSON.stringify(bed)) is Dictionary)
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED


func upstairs() -> void:
	if not Builder.pieces().has(&"stairs") or not Catalogue.is_open(&"stairs", Crew.of(player)):
		return
	var at := Vector3(SPOT.x + 9.0, 0, SPOT.z - 1.0)
	var mine := plot
	plot = land.new_plot(Transform3D(Basis.IDENTITY, Vector3(at.x, ground(at.x, at.z) + 0.9, at.z)))
	for x in 2:
		for y in 4:
			plot.deck.add_floor(&"floor", Vector2i(x, y))
	for y in 4:
		plot.deck.frame.put(&"wall", Frame.edge(Vector2i(1, y), 1, 0))
	plot.deck.frame.put(&"wall", Frame.edge(Vector2i(1, 0), 0, 0))
	stock_up()
	await stand_in(Deck.centre_of(Vector2i(0, 3)) + Vector3(0, 0, 0.4))
	await choose(&"upper")
	var wrong: Array[String] = []
	for cell: Vector2i in [Vector2i(1, 3), Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0)]:
		await stop_building()
		await stand_in(Deck.centre_of(Vector2i(0, maxi(cell.y, 1))))
		await choose(&"upper")
		await aim(Deck.centre_of(cell) + Vector3(0.1, 2.45, 0))
		if b.trouble() != "":
			wrong.append("%s: %s" % [cell, b.trouble()])
		await click()
		await seconds(0.25)
	check("a floor goes over your head", plot.deck.upper.size() == 5, ", ".join(wrong))
	await stop_building()
	await stand_in(Deck.centre_of(Vector2i(0, 3)) + Vector3(0, 0, 0.5))
	await choose(&"stairs")
	await aim(Deck.centre_of(Vector2i(0, 2)))
	var words := b.trouble()
	await click()
	await seconds(0.4)
	check("stairs lead up to it", plot.deck.frame.parts.has(Vector4i(0, 2, Frame.Place.STAIRS, 0)), words)
	await stop_building()
	await stand_in(Deck.centre_of(Vector2i(0, 3)) + Vector3(0, 0, 0.3))
	key(KEY_W, true)
	await seconds(2.0)
	key(KEY_W, false)
	await seconds(0.2)
	var here := plot.to_local(player.global_position)
	check("and you walk up them", absf(here.y - Deck.STOREY) < 0.05 and player.ship == plot and Deck.cell_at(here) == Vector2i(0, 0), "at %s" % here.snappedf(0.01))
	stock_up()
	await choose(&"fence")
	await aim(edge(Vector2i(0, 0), 3, 0.3) + Vector3.UP * Deck.STOREY)
	await click()
	await seconds(0.3)
	check("you can build up there as well", plot.deck.frame.parts.has(Frame.edge(Vector2i(0, 0), 3, 1)), b.trouble())
	await stop_building()
	var up := plot
	await stand_in(Deck.centre_of(Vector2i(0, 3)) + Vector3(0, 0, 0.0))
	plot.deck.frame.put(&"ladder", Vector4i(0, 3, Frame.Place.SIDE + 1, 0), 1)
	face(plot.to_global(Deck.centre_of(Vector2i(1, 3))))
	key(KEY_W, true)
	await seconds(2.2)
	key(KEY_W, false)
	await seconds(0.2)
	here = up.to_local(player.global_position)
	check("a ladder takes you up too", absf(here.y - Deck.STOREY) < 0.05 and here.x > 1.4, "at %s" % here.snappedf(0.01))
	plot = mine


func on_the_raft() -> void:
	await raft(4, 4)
	await put_on_deck(Vector3(-0.75, 0, -0.75))
	stock_up()
	var home := plot
	var wrong: Array[String] = []
	for one: Array in [[Vector2i(-2, -2), 0], [Vector2i(-1, -2), 0], [Vector2i(-2, -2), 3], [Vector2i(-2, -1), 3]]:
		await choose(&"wall")
		look_at_spot(ship.to_global(edge(one[0], one[1])))
		await ticks(3)
		if b.trouble() != "":
			wrong.append("%s: %s" % [one[0], b.trouble()])
		await click()
		await seconds(0.25)
	check("walls go up on the raft as well", ship.deck.frame.parts.size() == 4, ", ".join(wrong))
	await choose(&"roof_tin")
	for cell: Vector2i in [Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-1, -1)]:
		look_at_spot(ship.to_global(Deck.centre_of(cell) + Vector3(0.05, 2.4, 0.05)))
		await ticks(3)
		await click()
		await seconds(0.25)
	check("and a roof", range(4).all(func(i: int) -> bool: return ship.deck.frame.is_covered(Vector2i(-2 + i % 2, -2 + i / 2))), b.trouble())
	check("each floor knows what stands on it", ship.deck.weight_at(Vector2i(-2, -2)) > 20.0 and ship.deck.weight_at(Vector2i(1, 1)) == 0.0, "%.0f kilos" % ship.deck.weight_at(Vector2i(-2, -2)))
	check("the shark leaves a piece with a wall on it alone", not ship.deck.bitable().has(Vector2i(-2, -2)) and ship.deck.bitable().has(Vector2i(1, 1)))
	await stop_building()
	var kept: Array = JSON.parse_string(JSON.stringify(ship.deck.pack()))
	ship.deck.unpack(Saves.clean_deck(kept, false))
	await ticks(3)
	check("the raft keeps its house too", ship.deck.frame.parts.size() == 8 and ship.deck.floors.size() == 16, "%d parts" % ship.deck.frame.parts.size())
	await put_on_deck(Vector3(-0.75, 0, -0.75))
	var from := on_deck()
	await seconds(3.0)
	check("you stand still in it while the raft rides the sea", on_deck().distance_to(from) < 0.02, "%.3f m" % on_deck().distance_to(from))
	plot = home


func raiders() -> void:
	var raid := world.get_node("Raid") as Raid
	if not Raid.ON or not raid.is_processing():
		print("        raids are switched off")
		return
	var chest := plot.deck.floors[Vector2i(-1, -1)].thing as Locker
	var door := plot.deck.frame.parts[Frame.edge(Vector2i(0, 0), 2, 0)].node as Door
	chest.goods = {&"timber": 40, &"rope": 12, &"raw_fish": 5}
	await stand_in(Deck.centre_of(Vector2i(0, 0)))
	# nobody at home
	raid.wait = 2.0
	await put_on_deck(Vector3(0.75, 0, 0.75))
	player.global_position += Vector3(300, 0, 0)
	await seconds(3.0)
	check("raiders don't come while you are away", raid.stage == Raid.Stage.QUIET and raid.wait > 0.0, "%.1f" % raid.wait)
	# a shut door
	door.swing(false, true)
	await stand_in(Deck.centre_of(Vector2i(0, 0)))
	raid.wait = 1.0
	await until(func() -> bool: return raid.stage == Raid.Stage.COMING, 6.0)
	check("at home, a boat comes into sight far out", raid.stage == Raid.Stage.COMING and raid.boat.global_position.distance_to(plot.global_position) > 100.0, str(raid.stage))
	var took := await until(func() -> bool: return raid.stage != Raid.Stage.COMING, 100.0)
	check("and you have most of a minute", took > 45.0, "%.0f s" % took)
	await seconds(2.0)
	check("a shut door keeps them out", chest.goods[&"timber"] == 40 and raid.raiders.is_empty())
	await until(func() -> bool: return raid.stage == Raid.Stage.QUIET, 90.0)
	# an open door, and nobody in the way
	door.swing(true, true)
	raid.wait = 1.0
	await until(func() -> bool: return raid.stage == Raid.Stage.ASHORE, 110.0)
	check("with the door open they come ashore", raid.raiders.size() >= 2, "%d of them" % raid.raiders.size())
	await stand(plot.global_position.x - 7.0, plot.global_position.z - 7.0, 90.0)
	took = await until(func() -> bool: return raid.stage == Raid.Stage.LEAVING, 150.0)
	check("they take some plain goods, and nothing else", chest.goods.get(&"timber", 0) < 40 and chest.goods.get(&"timber", 0) >= 16 and chest.goods.get(&"raw_fish", 0) == 5, "%s, in %.0f s" % [chest.goods, took])
	await until(func() -> bool: return raid.stage == Raid.Stage.QUIET, 90.0)
	# facing them
	chest.goods = {&"timber": 40}
	raid.wait = 1.0
	await stand_in(Deck.centre_of(Vector2i(0, -1)))
	await until(func() -> bool: return raid.stage == Raid.Stage.ASHORE, 110.0)
	for i in 60 * 80:
		await ticks(1)
		var near: Raider = null
		for r in raid.raiders:
			if is_instance_valid(r) and not r.scared and (near == null or r.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
				near = r
		if near == null:
			break
		if near.global_position.distance_to(player.global_position) < 8.0:
			look_at_spot(near.global_position + Vector3.UP * 1.3)
	check("they run from somebody who faces them", raid.raiders.all(func(r: Raider) -> bool: return r.scared) and chest.goods.get(&"timber", 0) == 40, str(chest.goods))
	await until(func() -> bool: return raid.stage == Raid.Stage.QUIET, 90.0)
	# a hit with the spear
	raid.wait = 1.0
	await until(func() -> bool: return raid.stage == Raid.Stage.ASHORE, 110.0)
	await seconds(3.0)
	var one := raid.raiders[0]
	check("a spear can touch them", one.touched_by(one.global_position + Vector3(1, 1.2, 0), one.global_position + Vector3(-1, 1.2, 0), 0.3) and not one.touched_by(one.global_position + Vector3(3, 1.2, 0), one.global_position + Vector3(2, 1.2, 0), 0.3))
	one.bag = {&"timber": 5}
	one.hurt(player)
	await seconds(0.5)
	var sacks := 0
	for thing in Loose.of(player).all():
		if thing is Sack and (thing as Sack).goods.get(&"timber", 0) == 5:
			sacks += 1
	check("and then they drop what they have and run", one.scared and one.bag.is_empty() and sacks == 1, "%d sacks" % sacks)
	await until(func() -> bool: return raid.stage == Raid.Stage.QUIET, 120.0)
	check("and it ends", raid.stage == Raid.Stage.QUIET and raid.wait > 600.0)


## Waits until this is so, and says how many seconds it took.
func until(what: Callable, most: float) -> float:
	for i in int(most * 60.0):
		if what.call():
			return i / 60.0
		await ticks(1)
	return most


func a_big_house() -> void:
	var at := Vector3(SPOT.x, 0, SPOT.z + 12.0)
	var big := land.new_plot(Transform3D(Basis.IDENTITY, Vector3(at.x, 6.0, at.z)))
	var worst := 0
	for x in 6:
		for y in 6:
			big.deck.add_floor(&"floor", Vector2i(x, y))
	for i in 6:
		for side: Array in [[Vector2i(i, 0), 0], [Vector2i(i, 5), 2], [Vector2i(0, i), 3], [Vector2i(5, i), 1], [Vector2i(2, i), 1], [Vector2i(i, 2), 2]]:
			big.deck.frame.put([&"wall", &"window", &"wall_tin", &"doorway"][(i + side[1]) % 4], Frame.edge(side[0], side[1], 0))
	var full := 0
	for x in 6:
		for y in 6:
			var t := Time.get_ticks_usec()
			big.deck.frame.put(&"roof_palm" if x < 4 else &"roof_tin", Vector4i(x, y, Frame.Place.ROOF, 0))
			var took := Time.get_ticks_usec() - t
			worst = maxi(worst, took)
			full = took
	var pieces := big.deck.floors.size() + big.deck.frame.parts.size()
	var drawn := big.deck.frame.crowd.size()
	var solids := big.find_children("*", "CollisionShape3D", false, false).size()
	print("        %d pieces: %d copies in %d drawings, %d solid shapes, a roof piece takes %.1f ms at the end and %.1f at worst" % [pieces, drawn.x, drawn.y, solids, full / 1000.0, worst / 1000.0])
	check("a house of %d pieces takes few drawings" % pieces, drawn.y < 24 and solids < 60)
	big.queue_free()
	land.plots.erase(big)
	await ticks(3)
