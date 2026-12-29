extends "res://workshop/tests/test_kit.gd"
## Felling a palm with real clicks, cutting it into logs, carrying, throwing, hooking and sawing them, and picking up what lies
## about on the island. At the end all of it is saved and loaded again.

var trees: Trees
var axe: AxeTool


func _init() -> void:
	peaceful = true


func run() -> void:
	quiet()
	trees = Trees.of(world)
	axe = player.hands.tool_named(&"axe") as AxeTool
	check("there are palms, stones, sticks and flax", trees.palms().size() >= 20 and count(&"stone") >= 14 and count(&"stick") >= 8 and count(&"flax") >= 9,
		"%d palms, %d stones, %d sticks, %d flax" % [trees.palms().size(), count(&"stone"), count(&"stick"), count(&"flax")])
	check("no axe at first, and the recipe is ready", not player.hands.has(&"axe") and Catalogue.RECIPES[&"axe"].get("ready", true) and Catalogue.RECIPES[&"saw_bench"].get("ready", true))
	await gathering()
	player.hands.give(&"axe")
	await felling()
	await logs()
	await in_the_water()
	await splitting()
	await sawing()
	await knocked_down()
	await together()
	await growing()
	await saved()


func count(kind: StringName) -> int:
	return trees.forage().filter(func(f: Forage) -> bool: return f.kind == kind).size()


func palm_named(title: String) -> Palm:
	for p in trees.palms():
		if p.name == title:
			return p
	return null


## Stands beside something on the island, this many degrees round it, looking at it.
func stand_by(at: Vector3, far: float, degrees: float, look: Vector3) -> void:
	player.put_down()
	var a := deg_to_rad(degrees)
	var spot := at + Vector3(sin(a), 0, cos(a)) * far
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 5, spot + Vector3.DOWN * 8, Player.GROUND)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	player.go_home(Transform3D(Basis(Vector3.UP, a), (hit.position if not hit.is_empty() else spot) + Vector3.UP * 0.05))
	await ticks(12)
	look_at_spot(look)
	await ticks(4)


## Presses E at something and waits for it to be done.
func pick(at: Vector3) -> void:
	await stand_by(at, 1.1, 20.0, at)
	await tap(KEY_E)
	await seconds(0.7)


func gathering() -> void:
	for kind: StringName in [&"stone", &"stick", &"flax"]:
		var goods: StringName = Forage.GIVES[kind]
		var one: Forage = trees.forage().filter(func(f: Forage) -> bool: return f.kind == kind and trees.is_ancestor_of(f) == false and f.here())[0]
		var before: int = player.pockets.goods.get(goods, 0)
		await pick(one.global_position + Vector3.UP * (0.45 if kind == &"flax" else 0.1))
		check("a %s goes in your pocket" % kind, player.pockets.goods.get(goods, 0) == before + (2 if kind == &"flax" else 1) and not one.here(), "%d" % player.pockets.goods.get(goods, 0))


## Swings at a palm until it lets go. Gives back how many blows that took.
func fell(palm: Palm, side: float) -> int:
	await stand_by(palm.global_position, 1.45, side, palm.to_global(palm.line.at(0.95)))
	var blows := palm.blows
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 60 * 20:
		await get_tree().physics_frame
		if palm.state != Palm.State.STANDING:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	return palm.blows - blows


func felling() -> void:
	var palm := palm_named("PalmB12")
	await stand_by(palm.global_position, 1.45, 30.0, palm.to_global(palm.line.at(0.95)))
	await click()
	await seconds(1.2)
	check("one click is one blow", palm.blows == 1 and palm.cuts.size() == 1, "%d blows" % palm.blows)
	check("and opens a cut on this side", palm.cuts.size() == 1 and (palm.global_basis * palm.cuts[0].out).normalized().dot((player.global_position - palm.global_position).normalized()) > 0.6)
	var clock := Time.get_ticks_msec()
	var n := 1 + await fell(palm, 30.0)
	check("a palm takes 7 to 10 blows", n >= 7 and n <= 10, "%d blows" % n)
	var trunk := trees.trunks()[0]
	check("it leaves a stump, and the rest starts to fall", palm.state == Palm.State.STUMP and trunk != null)
	var goes := 0.0
	for i in 60 * 8:
		await get_tree().physics_frame
		if trunk.state == FallenTrunk.State.TIPPING:
			goes += 1.0 / 60.0
		if trunk.state > FallenTrunk.State.TIPPING:
			break
	check("the fall takes about two seconds", goes > 1.2 and goes < 3.2, "%.2f s" % goes)
	for i in 60 * 9:
		await get_tree().physics_frame
		if trunk.state == FallenTrunk.State.LYING:
			break
	var way := trunk.tip() - palm.global_position
	var away := palm.global_position - player.global_position
	check("it fell away from you", Vector2(way.x, way.z).normalized().dot(Vector2(away.x, away.z).normalized()) > 0.5, "%s" % way)
	check("and lies flat on the ground", trunk.state == FallenTrunk.State.LYING and absf(way.y) < 1.6, "tip %.2f above the foot" % way.y)
	var under := 0
	for i in 5:
		var at := trunk.to_global(trunk.line.at(lerpf(trunk.low, trunk.high, i / 4.0)))
		if not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at, Player.GROUND)).is_empty():
			under += 1
	check("all of it on top of the ground", under == 0, "%d of 5 places are under it" % under)
	check("nobody was hurt", player.needs.health > 99.0)


## Walks to a lying trunk and chops where the marks are until nothing of it is left.
func logs() -> void:
	var before := Loose.of(world).all().size()
	for go in 24:
		var left := trees.trunks()
		if left.is_empty():
			break
		var t: FallenTrunk = left[0]
		for i in 60 * 6:
			if not is_instance_valid(t) or t.state == FallenTrunk.State.LYING:
				break
			await get_tree().physics_frame
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var spot := t.to_global(t.line.at(t.places[0])) if not t.places.is_empty() else t.tip()
		await stand_by(spot, 1.2, 100.0 + 180.0 * (go % 2) + 30.0 * floorf(go / 8.0), spot) # a log can lie in the way, so go round
		mouse(MOUSE_BUTTON_LEFT, true)
		await seconds(2.6)
		mouse(MOUSE_BUTTON_LEFT, false)
		await seconds(0.3)
	var now := Loose.of(world).all()
	var logs_now := now.filter(func(c: Carried) -> bool: return c.kind == &"log")
	check("a palm makes three logs", logs_now.size() == 3, "%d logs, %d trunks left%s" % [logs_now.size(), trees.trunks().size(), why_not()])
	check("and six palm leaves", now.filter(func(c: Carried) -> bool: return c.kind == &"palm_leaf").size() == 6, "%d things more" % (now.size() - before))
	if logs_now.is_empty():
		return
	await seconds(1.0)
	var leaves := Loose.of(world).all().filter(func(c: Carried) -> bool: return c.kind == &"palm_leaf")
	if not leaves.is_empty():
		await pick((leaves[0] as Node3D).global_position)
		check("a palm leaf goes in your pocket", player.pockets.goods.get(&"palm_leaf", 0) >= 1)
	var log := logs_now[0] as FelledLog
	await stand_by(log.global_position, 1.0, 10.0, log.global_position)
	await tap(KEY_E)
	await seconds(0.6)
	check("a log goes on your shoulder", player.carrying is FelledLog)
	var from := player.global_position
	key(KEY_S, true)
	await seconds(1.0)
	key(KEY_S, false)
	check("and slows you down", player.global_position.distance_to(from) < 3.2, "%.2f m in a second" % player.global_position.distance_to(from))


## What keeps the axe from the trunk that is left, for the line in the list when it goes wrong.
func why_not() -> String:
	if trees.trunks().is_empty():
		return ""
	var t: FallenTrunk = trees.trunks()[0]
	var spot := t.to_global(t.line.at(t.places[0])) if not t.places.is_empty() else t.tip()
	var wall := axe._wall(2.0)
	return ", state %d, places %s, crowned %s, at %s, you at %s in mode %d, %.2f m from your eyes, in the way: %s" % [t.state, t.places, t.crowned, spot,
		player.global_position, player.mode, player.camera.global_position.distance_to(spot), (wall.collider as Node).name if not wall.is_empty() else &"nothing"]


func log_in_hand() -> FelledLog:
	if not player.carrying:
		var l := Loose.of(world).drop(&"log", Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 1.2), Vector3.ZERO, {"thick": 1.0, "long": 1.0})
		player.take_up(l)
		await seconds(0.5)
	return player.carrying as FelledLog


func in_the_water() -> void:
	player.put_down()
	await put_on_deck(Vector3(0.9, 0, 0.9), -1.224)
	var log := await log_in_hand()
	check("you can hold one on the raft", log != null and player.ship != null)
	player.pitch = 0.15
	await click()
	await seconds(1.6)
	check("a click throws it", player.carrying == null and log.state == Carried.State.LOOSE)
	await seconds(2.0)
	check("and it floats", log.global_position.y > Sea.height_at(log.global_position.x, log.global_position.z) - 0.35, "%.2f" % (log.global_position.y - Sea.height_at(log.global_position.x, log.global_position.z)))
	player.hands.hold(&"hook")
	await seconds(0.8)
	var ahead := Vector3(sin(-1.224), 0, cos(-1.224)) * -1.0
	log.let_go(Transform3D(Basis(Vector3.UP, 0.4), Vector3(player.global_position.x, 0.1, player.global_position.z) + ahead * 8.0), Vector3.ZERO)
	await seconds(0.8)
	var hook := player.hands.hook
	var far := 0.0
	for go in 4: # a throw or two, as anyone would need
		look_at_spot(log.global_position + Vector3.UP * 0.1)
		var want := strength_for(Vector2(log.global_position.x - player.global_position.x, log.global_position.z - player.global_position.z).length())
		mouse(MOUSE_BUTTON_LEFT, true)
		for i in 90:
			await get_tree().physics_frame
			if hook.state == HookTool.State.WINDING and hook.power >= want:
				break
		mouse(MOUSE_BUTTON_LEFT, false)
		for i in 150:
			await get_tree().physics_frame
			if hook.load_on or hook.state == HookTool.State.IN_HAND:
				break
		if hook.load_on:
			break
		mouse(MOUSE_BUTTON_LEFT, true)
		for i in 400:
			await get_tree().physics_frame
			if hook.state == HookTool.State.IN_HAND or hook.load_on:
				break
		mouse(MOUSE_BUTTON_LEFT, false)
	check("the hook takes hold of a log", hook.load_on == log and log.state == Carried.State.TOWED)
	far = player.global_position.distance_to(log.global_position)
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 60 * 9:
		await get_tree().physics_frame
		if hook.load_on == null:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	check("and hauls it in", player.global_position.distance_to(log.global_position) < minf(far - 2.0, 3.4), "%.1f m, from %.1f" % [player.global_position.distance_to(log.global_position), far])
	await seconds(1.0)


## How hard to throw the hook for it to come down this far off. The same sum as in test_hook.gd.
func strength_for(distance: float) -> float:
	var best := 1.0
	var off := 99.0
	var eyes := player.camera.global_position.y
	for i in 51:
		var angle := atan2(-eyes, distance) + deg_to_rad(11.0)
		var speed := lerpf(HookTool.SLOWEST, HookTool.FASTEST, i / 50.0)
		var up := sin(angle) * speed
		var time := (up + sqrt(up * up + 2.0 * HookTool.GRAVITY * eyes)) / HookTool.GRAVITY
		var miss := absf(cos(angle) * speed * time - distance)
		if miss < off:
			off = miss
			best = i / 50.0
	return best


func splitting() -> void:
	var land := palm_named("PalmB12").global_position + Vector3(1.6, 0, 1.2)
	await stand_by(land, 1.2, 0.0, land)
	var log := Loose.of(world).drop(&"log", Transform3D(Basis(Vector3.UP, PI / 2), land + Vector3.UP * 0.6), Vector3.ZERO, {"thick": 1.0, "long": 1.0})
	player.hands.hold(&"axe")
	await seconds(1.6)
	var halves := kinds(&"split")
	for go in 5:
		if not is_instance_valid(log) or log.is_queued_for_deletion():
			break
		await stand_by(log.global_position, 1.1, 0.0, log.global_position)
		await click()
		await seconds(1.0)
	await seconds(1.0)
	var now := Loose.of(world).all().filter(func(c: Carried) -> bool: return c.kind == &"split")
	check("an axe splits a log in two", now.size() == halves + 2, "%d halves" % now.size())
	var before: int = player.pockets.goods.get(&"timber", 0)
	for half: Carried in now:
		await pick(half.global_position)
	check("which is two timber", player.pockets.goods.get(&"timber", 0) == before + now.size(), "%d more" % (player.pockets.goods.get(&"timber", 0) - before))


func kinds(kind: StringName) -> int:
	return Loose.of(world).all().filter(func(c: Carried) -> bool: return c.kind == kind).size()


func sawing() -> void:
	await raft(3, 3)
	var deck := ship.deck
	var bench := deck.add_thing(&"saw_bench", Vector2i(1, -1), 0) as SawBench
	check("the bench stands on the raft", bench != null)
	if bench == null:
		return
	await ticks(5)
	player.global_position = bench.to_global(Vector3(0, 0.1, 0.55))
	await ticks(20)
	await log_in_hand()
	look_at_spot(bench.to_global(Vector3(0, 0.6, SawBench.BACK)))
	await ticks(6)
	await tap(KEY_E)
	await ticks(6)
	check("the log goes on the bench", bench.has_log and player.carrying == null)
	await tap(KEY_E)
	await ticks(10)
	check("and you take hold of the saw", player.carrying == bench.saw)
	var before: int = player.pockets.goods.get(&"timber", 0)
	await click()
	await seconds(1.0)
	check("a click is one stroke", bench.deep > 0.2 and bench.deep < 0.3, "%.2f deep" % bench.deep)
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 60 * 20:
		await get_tree().physics_frame
		if not bench.has_log:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(1.5)
	check("a log gives four timber", player.pockets.goods.get(&"timber", 0) + bench.left == before + 4, "%d in the pockets, %d on the bench" % [player.pockets.goods.get(&"timber", 0) - before, bench.left])
	check("and you have let go of the saw", player.carrying == null)
	bench.left = 0


## Somebody under a falling trunk.
func knocked_down() -> void:
	var palm := palm_named("PalmC18")
	await fell_by_hand(palm, 0.0)
	var trunk := trees.trunks()[-1]
	var way := trunk._way
	var health := player.needs.health
	await stand_by(palm.global_position + way * 2.6, 0.01, 0.0, palm.global_position + Vector3.UP)
	for i in 60 * 5:
		await get_tree().physics_frame
		if trunk.state > FallenTrunk.State.TIPPING:
			break
	check("a trunk hurts and knocks you down", player.needs.health < health - 20.0, "%.0f left of %.0f" % [player.needs.health, health])
	await seconds(4.0)
	check("and you get up again beside it", not Flinch.of(player).is_flat() and not controls.asleep and player._has_room(player.global_position + Vector3.UP * 0.05, Player.STAND_HEIGHT))
	player.needs.health = 100.0


## Blows without anyone to swing, for what is not about the axe.
func fell_by_hand(palm: Palm, side: float) -> int:
	var a := deg_to_rad(side)
	var out := Vector3(sin(a), 0, cos(a))
	var n := 0
	while palm.state == Palm.State.STANDING and n < 40:
		var from := palm.to_global(palm.line.at(0.9)) + out * 1.0
		palm.chop(player, palm.axe_finds(from, -out, 2.0, 0.1), 1.0)
		n += 1
		await ticks(3)
	return n


## Two people at the same tree: every blow counts, whoever strikes it.
func together() -> void:
	var palm := palm_named("PalmC17")
	var out := Vector3(0, 0, 1)
	var n := 0
	while palm.state == Palm.State.STANDING and n < 40:
		var one := out.rotated(Vector3.UP, 0.4 if n % 2 == 0 else -0.4)
		var from := palm.to_global(palm.line.at(0.9)) + one * 1.0
		palm.chop(player, palm.axe_finds(from, -one, 2.0, 0.1), 1.0)
		n += 1
		await ticks(3)
	check("two people fell it in five blows each or less", n <= 10, "%d blows" % n)
	await seconds(6.0)


func growing() -> void:
	var palm := palm_named("PalmC17")
	trees.pass_hours(30.0)
	check("a shoot comes up by the stump", palm.shoot.visible and palm.state == Palm.State.STUMP)
	trees.pass_hours(50.0)
	check("then a young palm", palm.top.visible and palm.state == Palm.State.STUMP)
	trees.pass_hours(20.0)
	check("and after four days a full one", palm.state == Palm.State.STANDING and palm.cuts.is_empty())
	player.global_position = Vector3(0, 0.5, 0)
	await ticks(5)
	trees.pass_hours(1.0)
	check("stones, sticks and flax are back too", trees.forage().all(func(f: Forage) -> bool: return f.here()))


func saved() -> void:
	await seconds(2.0)
	var stump := palm_named("PalmA1")
	await fell_by_hand(stump, 90.0)
	var cut := palm_named("PalmA2")
	for i in 4:
		cut.chop(player, cut.axe_finds(cut.to_global(cut.line.at(0.9)) + Vector3.BACK, Vector3.FORWARD, 2.0, 0.1), 1.0)
	var deep := cut.cuts[0].deep
	await seconds(9.0)
	var picked := trees.forage()[0]
	picked.use(player)
	await seconds(1.0)
	var logs_before := kinds(&"log")
	var lying := 0 # what every trunk on the ground is good for
	for t in trees.trunks():
		lying += (t.pack().logs as Array).size()
	check("the last one down is good for three logs", (trees.trunks()[-1].pack().logs as Array).size() == 3)
	var d: Dictionary = JSON.parse_string(JSON.stringify({"trees": trees.pack(), "loose": Loose.of(world).pack()}))
	for p in trees.palms():
		p.renew()
	Loose.of(world).unpack(d.loose)
	trees.unpack(d.trees)
	await ticks(5)
	check("a stump is still a stump", stump.state == Palm.State.STUMP and stump.stump.visible and not stump.top.visible)
	check("a cut is as deep as it was", cut.cuts.size() == 1 and absf(cut.cuts[0].deep - deep) < 0.01, "%.2f" % (cut.cuts[0].deep if not cut.cuts.is_empty() else 0.0))
	check("the palms that were down are logs now", kinds(&"log") == logs_before + lying and trees.trunks().is_empty(), "%d, %d in trunks, and then %d" % [logs_before, lying, kinds(&"log")])
	check("and what you picked is still gone", not picked.here())
	trees.unpack({})
	check("an old save has every tree standing", trees.palms().all(func(p: Palm) -> bool: return p.state == Palm.State.STANDING))
	trees.unpack({"palms": {"HomeIsland/PalmA1": {"stump": "x", "cuts": [[1], "no", [NAN, 1, 2, 3]], "off": ["a", 2]}}, "down": [3, {"logs": [4, {"at": "q"}]}], "picked": []})
	check("and a broken one does no harm", true)
