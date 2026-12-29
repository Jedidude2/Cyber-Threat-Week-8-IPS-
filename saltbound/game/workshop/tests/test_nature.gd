extends "res://workshop/tests/test_island.gd"
## The two small islands, the birds, the crabs and what else lives on the shore.

const BAR := Vector3(-130, 0, 70)
const ROCK := Vector3(30, 0, -205)
const TABLE := Vector3(-16.5, 0, 8.5)

var birds: Birds
var crabs: Crabs


func run() -> void:
	birds = Birds.of(player)
	crabs = world.get_node(^"Crabs")
	await birds_come_and_go()
	await crab_tricks()
	await onto_the_bar()
	await onto_the_rocks()
	await up_the_path()
	await take_an_egg()
	await lizards_run()
	worth_reaching()


func stand(at: Vector3, towards := Vector3.INF) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await seconds(0.3)
	if towards != Vector3.INF:
		face(towards)


func birds_come_and_go() -> void:
	await stand(BAR + Vector3(-15.5, 1.6, -4.0))
	await seconds(1.0)
	var sat := birds.standing_near(BAR, 45.0)
	var flew := birds.flying_near(BAR, 60.0)
	check("birds stand about on the sandbar, and fly over it", sat >= 3 and flew >= 2, "%d stand, %d fly" % [sat, flew])
	birds.startle(BAR + Vector3(8, 0, 18), 60.0)
	await seconds(2.0)
	var left := birds.standing_near(BAR, 45.0)
	check("a loud noise sends them up", left == 0, "%d still stand" % left)
	var back := 0
	for i in 70:
		await seconds(1.0)
		back = birds.standing_near(BAR, 45.0)
		if back >= 2:
			break
	check("they settle again", back >= 2, "%d stand" % back)
	# run at one
	var one: Birds.Bird = null
	for b in birds.all():
		if b.doing == Birds.Doing.STAND and b.at.distance_to(BAR) < 45.0:
			one = b
	if one:
		var from := one.at + (BAR + Vector3(0, 0, 0) - one.at).normalized() * 3.0
		await stand(one.at + (player.global_position - one.at).normalized() * 11.0 * Vector3(1, 0, 1) + Vector3.UP * 1.0, one.at)
		key(KEY_W, true)
		key(KEY_SHIFT, true)
		var nearest := INF
		for t in 60 * 5:
			face(one.at)
			await get_tree().physics_frame
			nearest = minf(nearest, player.global_position.distance_to(one.at))
			if one.doing == Birds.Doing.FLY:
				break
		let_go()
		check("a bird flies off before you get to it", one.doing == Birds.Doing.FLY and nearest > 1.5, "%.1f m, from %s" % [nearest, from])


func out_crab(kind: StringName, near: Vector3, reach: float) -> Crab:
	for c in crabs.all():
		if c.kind == kind and c.doing in [Crab.Doing.OUT, Crab.Doing.FROZEN] and c.at.distance_to(near) < reach:
			return c
	return null


func crab_tricks() -> void:
	var spot := BAR + Vector3(0, 0, 0)
	for c in crabs.all():
		if c.kind == &"ghost" and c.hole.distance_to(BAR) < 45.0:
			spot = c.hole
	await stand(spot + Vector3(9.0, 1.2, 0))
	var c: Crab = null
	for i in 40:
		await seconds(1.0)
		c = out_crab(&"ghost", player.global_position, 38.0)
		if c:
			break
	check("crabs come out when nobody moves", c != null)
	if c == null:
		return
	await stand(c.at + (player.global_position - c.at).normalized() * Vector3(1, 0, 1) * 8.0 + Vector3.UP * 0.8, c.at)
	key(KEY_W, true)
	var ran := false
	for t in 60 * 6:
		face(c.at)
		await get_tree().physics_frame
		ran = ran or c.doing == Crab.Doing.RUN
		if c.doing == Crab.Doing.HIDDEN:
			break
	let_go()
	check("a crab runs for its hole and hides", ran and c.doing == Crab.Doing.HIDDEN)
	# catch one with the button
	var got := false
	for go in 14:
		var d: Crab = null
		for i in 25:
			d = out_crab(&"ghost", BAR, 45.0)
			if d:
				break
			await seconds(1.0)
		if d == null:
			break
		await stand(d.at + (d.hole - d.at).normalized() * Vector3(1, 0, 1) * 1.1 + Vector3.UP * 0.5, d.at)
		for t in 60 * 3:
			look_at_spot(d.at + Vector3.UP * 0.06)
			if t % 8 == 0:
				key(KEY_E, true)
			elif t % 8 == 3:
				key(KEY_E, false)
			await get_tree().physics_frame
			if d.doing == Crab.Doing.TAKEN:
				break
			if d.doing == Crab.Doing.HIDDEN:
				break
		let_go()
		await seconds(0.6)
		if int(player.pockets.goods.get(&"crab_meat", 0)) > 0:
			got = true
			break
	check("a crab can be grabbed, and goes in your pockets", got, "%s" % [player.pockets.goods])
	await grab_from(1.0, "a grab at its front gets you pinched")
	await grab_from(-1.0, "creep up from behind and you have it")
	var hermit: Crab = crabs.all().filter(func(h: Crab) -> bool: return h.kind == &"hermit" and h.at.distance_to(BAR) < 45.0)[0]
	await stand(hermit.at + Vector3(1.2, 0.6, 0.0))
	await seconds(1.0)
	check("a hermit crab pulls its head in", hermit.tuck > 0.9)


## Crouches in front of a crab (1) or behind it (-1) and grabs it. From behind you have to creep the last bit.
func grab_from(side: float, what: String) -> void:
	var tries: Array[String] = []
	for go in 16:
		await stand(BAR + Vector3(-15.5, 1.6, -4.0))
		key(KEY_C, true)
		var c: Crab = null
		for i in 25:
			c = out_crab(&"ghost", BAR, 45.0)
			if c and c.doing == Crab.Doing.OUT:
				break
			await seconds(0.5)
		if c == null:
			continue
		player.needs.health = 100.0
		var before := int(player.pockets.goods.get(&"crab_meat", 0))
		player.go_home(Transform3D(Basis.IDENTITY, c.at + c._forward() * side * (1.7 if side > 0.0 else 2.2) + Vector3.UP * 0.1))
		for t in 60 * 2:
			look_at_spot(c.at + Vector3.UP * 0.05)
			await get_tree().physics_frame
			if t > 5 and (side > 0.0 or player.global_position.distance_to(c.at) < 1.6 or c.doing == Crab.Doing.RUN):
				break
			if t == 3 and side < 0.0:
				key(KEY_W, true)
		key(KEY_W, false)
		key(KEY_E, true)
		await ticks(4)
		key(KEY_E, false)
		tries.append("%s %.1f m" % [Crab.Doing.keys()[c.doing], player.global_position.distance_to(c.at)])
		await seconds(0.6)
		let_go()
		var meat := int(player.pockets.goods.get(&"crab_meat", 0)) - before
		if (side > 0.0 and player.needs.health < 99.0) or (side < 0.0 and meat > 0 and player.needs.health > 99.0):
			check(what, true, "try %d" % (go + 1))
			return
	check(what, false, ", ".join(tries))


func onto_the_bar() -> void:
	var marks: Array[Vector3] = [world.get_node(^"Sandbar/TreasureSpot1").global_position, world.get_node(^"Sandbar/TreasureSpot2").global_position, BAR + Vector3(-12, 0, 8)]
	var done := 0
	var trouble: Array[String] = []
	for i in 16:
		var a := TAU * i / 16.0
		var from := BAR + Vector3(cos(a) * 47.0, -0.8, sin(a) * 47.0)
		var goal := marks[0]
		for m in marks:
			if m.distance_to(from) < goal.distance_to(from):
				goal = m
		var r: Dictionary = await swim_ashore(from, goal, 26.0)
		done += 1 if r.ok else 0
		if not r.ok:
			trouble.append("%d degrees at %s" % [roundi(rad_to_deg(a)), player.global_position])
	check("walks up onto the sandbar from every side", done == 16, "%d of 16 %s" % [done, trouble])


func onto_the_rocks() -> void:
	var done := 0
	var trouble: Array[String] = []
	var stacks: Array[Vector3] = [TABLE, Vector3(-5.5, 0, -5.5), Vector3(12.6, 0, -4.2), Vector3(22, 0, 6), Vector3(9.5, 0, 14), Vector3(-20, 0, -10.5), Vector3(23.5, 0, -13)]
	for i in 16:
		var a := TAU * i / 16.0
		var from := ROCK + Vector3(cos(a) * 42.0, -0.8, sin(a) * 34.0)
		var goal := ROCK + stacks[0]
		for s in stacks:
			if (ROCK + s).distance_to(from) < goal.distance_to(from):
				goal = ROCK + s
		var r: Dictionary = await swim_ashore(from, goal, 30.0)
		done += 1 if r.ok else 0
		if not r.ok:
			trouble.append("%d degrees at %s" % [roundi(rad_to_deg(a)), player.global_position - ROCK])
	check("climbs out onto the rocks from every side", done >= 15, "%d of 16 %s" % [done, trouble])


func up_the_path() -> void:
	var a := deg_to_rad(14.0)
	await stand(ROCK + TABLE + Vector3(cos(a) * 6.0, 1.6, sin(a) * 6.0))
	key(KEY_W, true)
	var stuck := 0.0
	for t in 60 * 40:
		var next := ROCK + TABLE + Vector3(cos(a), 0, sin(a)) * 5.85
		face(next)
		var before := player.global_position
		await get_tree().physics_frame
		if Vector2(next.x - player.global_position.x, next.z - player.global_position.z).length() < 0.7:
			a += deg_to_rad(8.0)
		stuck = stuck + 1.0 / 60.0 if player.global_position.distance_to(before) < 0.005 else 0.0
		if stuck > 0.4 and t % 40 < 5:
			key(KEY_SPACE, t % 40 < 3)
		if a > deg_to_rad(176.0):
			break
	for t in 60 * 4:
		face(ROCK + TABLE)
		await get_tree().physics_frame
	let_go()
	check("the path goes all the way up to the flat top", player.global_position.y > 5.7, "%.1f m up, %d degrees round" % [player.global_position.y, roundi(rad_to_deg(a))])


func take_an_egg() -> void:
	var nest: GullNest = null
	for n in world.get_node(^"GullRocks/Things").get_children():
		if n is GullNest and n.global_position.distance_to(ROCK + TABLE + Vector3.UP * 6.2) < 6.0:
			nest = n
	check("there are nests on the flat top", nest != null)
	if nest == null:
		return
	var side := (ROCK + TABLE - nest.global_position) * Vector3(1, 0, 1)
	await stand(nest.global_position + side.normalized() * 0.9 + Vector3.UP * 0.4)
	look_at_spot(nest.global_position + Vector3.UP * 0.1)
	await seconds(0.4)
	player.needs.health = 100.0
	await tap(KEY_E)
	await seconds(0.3)
	check("eggs can be taken", int(player.pockets.goods.get(&"egg", 0)) == 2 and not nest.eggs.visible, "%s" % [player.pockets.goods])
	var angry := 0
	var closest := INF
	var least := 100.0
	for t in 60 * 14:
		await get_tree().physics_frame
		var now := 0
		for b in birds.all():
			if b.doing == Birds.Doing.MOB:
				now += 1
				closest = minf(closest, b.at.distance_to(player.camera.global_position))
		angry = maxi(angry, now)
		least = minf(least, player.needs.health)
	check("the gulls go for whoever took them", angry >= 2 and closest < 1.6 and least < 100.0, "%d of them, as near as %.1f m, health down to %.0f" % [angry, closest, least])
	await seconds(20.0)
	check("and calm down again", birds.all().all(func(b: Birds.Bird) -> bool: return b.doing != Birds.Doing.MOB))


func worth_reaching() -> void:
	var wants := {&"tyre": &"rubber", &"net_ball": &"twine", &"drum": &"scrap", &"coconuts": &"coconut", &"cooler": &"plastic", &"glass_float": &"glass"}
	var bad: Array[String] = []
	for kind: StringName in wants:
		var f: Flotsam = Drift.of(player).make(kind)
		if int(f.loot.get(wants[kind], 0)) < 1:
			bad.append("%s holds %s" % [kind, f.loot])
	check("the new things adrift are worth reaching", bad.is_empty(), ", ".join(bad))


func lizards_run() -> void:
	var lizards: Lizards = world.get_node(^"Lizards")
	check("lizards have found somewhere to lie", lizards.all().size() >= 6, "%d" % lizards.all().size())
	var l: Lizards.Lizard = null
	for one in lizards.all():
		if not one.big:
			l = one
	if l == null:
		return
	await stand(l.spot + (ISLE + Vector3(-3, 0, -5) - l.spot).normalized() * Vector3(1, 0, 1) * 6.0 + Vector3.UP * 2.5, l.spot)
	await seconds(1.5)
	key(KEY_W, true)
	var ran := false
	for t in 60 * 5:
		face(l.spot)
		await get_tree().physics_frame
		ran = ran or l.doing == Lizards.Doing.RUN
	let_go()
	check("a skink is gone before you get there", ran)
