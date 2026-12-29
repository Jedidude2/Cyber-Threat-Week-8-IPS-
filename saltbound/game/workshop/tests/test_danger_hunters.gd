extends "res://workshop/tests/test_danger.gd"
## The animals that come for you: how each one shows itself, what makes it bite and what stops it. Never two at once, never through
## anything solid, and blood brings them.


func run() -> void:
	await fresh()
	await tiger_and_your_eyes()
	await bull_bumps_first()
	await hammerhead_and_fish()
	await barracuda_and_glint()
	await never_two_at_once()
	await never_through_anything()
	await blood_brings_them()
	await two_people()


func tiger_and_your_eyes() -> void:
	var t := one("TigerShark") as TigerShark
	await put(DEEP)
	t.come(player)
	var seen := t.global_position.distance_to(player.global_position)
	check("a tiger shark turns up at the edge of what you can see", t.visible and seen > 25.0, "%.0f m" % seen)
	var nearest := [99.0]
	await hang(26.0, t, func() -> bool:
		nearest[0] = minf(nearest[0], (t.global_transform * t.mouth).distance_to(player.camera.global_position))
		return false)
	check("while you look at it, it keeps its distance", bites == 0 and nearest[0] > 4.5, "nearest %.1f m" % nearest[0])
	t.set("_here", 20.0)
	player.pitch = 1.2 # looking up at the sky
	var strike := [false]
	t.warned.connect(func(_w: Player) -> void: strike[0] = true)
	var bit := await hang(70.0, null, func() -> bool: return bites > 0)
	check("look away and it comes, and bites", bit and strike[0] and absf(lost - 35.0) < 0.5, "lost %.1f" % lost)
	check("it takes hold for a moment, with its head right there", t.state == Predator.State.HOLD and t.global_position.distance_to(player.global_position) < 3.2)
	await hang(6.0, null)
	check("then it leaves you alone for a while", bites == 1 and t.state == Predator.State.LEAVE and not all.may_attack(one("BullShark"), player))
	t.set("_until", 0.0)
	t.bold = 1.0
	all.set("_claims", {})
	await hang(30.0, null, func() -> bool: return t.state == Predator.State.STRIKE)
	var turned := await hang(3.0, t, func() -> bool: return t.state == Predator.State.LEAVE)
	check("even as it comes, a look turns it", turned and bites == 1, "%d bites" % bites)
	for i in 3:
		t.set("state", Predator.State.CIRCLE)
		t.hurt(player)
	check("three stabs and it is off", t.is_leaving())
	away_with_you()


func bull_bumps_first() -> void:
	var b := one("BullShark") as BullShark
	await put(DEEP)
	all.set("_claims", {})
	b.come(player)
	var arched := [0.0]
	var bumped := await hang(50.0, null, func() -> bool:
		arched[0] = maxf(arched[0], float(b.get("_hunch")))
		return bites > 0)
	check("a bull shark arches its back, and bumps you before it bites", bumped and arched[0] > 0.5 and lost < 6.0 and b.bumps == 1, "lost %.1f" % lost)
	await hang(60.0, null, func() -> bool: return bites > 1)
	check("stay in the water and the next one is a bite", bites == 2 and absf(lost - 33.0) < 0.5, "lost %.1f" % lost)
	all.set("_claims", {})
	b.set("_until", 0.0)
	b.bold = 1.0
	lost = 0.0
	var close := await hang(40.0, b, func() -> bool: return b.state == Predator.State.STRIKE and is_instance_valid(Wits.of(player).get("_near")))
	stay_at(DEEP)
	await tap(KEY_E)
	stay_at(DEEP)
	await hang(1.5, b)
	check("a push on the nose with bare hands turns it", close and lost == 0.0 and b.state == Predator.State.LEAVE, "near enough: %s, lost %.1f" % [close, lost])
	away_with_you()


func hammerhead_and_fish() -> void:
	var h := one("Hammerhead") as Hammerhead
	await put(DEEP)
	h.come(player)
	var nearest := [99.0]
	await hang(35.0, null, func() -> bool:
		nearest[0] = minf(nearest[0], h.global_position.distance_to(player.global_position))
		return false)
	check("a hammerhead minds its own business", bites == 0 and nearest[0] > 5.0, "nearest %.1f m" % nearest[0])
	player.pockets.add_fish(&"barracuda", 3.0)
	h.set("_here", 5.0)
	var took := await hang(70.0, null, func() -> bool: return player.pockets.fish.is_empty())
	check("but it wants the fish on your string, and takes that instead of a leg", took and lost == 0.0, "took it: %s, lost %.1f" % [took, lost])
	away_with_you()


func never_two_at_once() -> void:
	await put(DEEP)
	most_at_once = 0
	var three: Array[Predator] = [one("TigerShark") as Predator, one("BullShark") as Predator, one("Hammerhead") as Predator]
	for s in three:
		s.come(player)
		s.bold = 0.9
	(three[2] as Hammerhead).angry = 60.0
	var had := []
	for i in 60 * 36:
		stay_at(DEEP)
		await get_tree().physics_frame
		if bites > had.size():
			had.append(i / 60.0)
	var gap := 99.0
	for i in range(1, had.size()):
		gap = minf(gap, had[i] - had[i - 1])
	check("three hunters never come at one person together", most_at_once <= 1 and bites >= 1, "%d at once, %d bites" % [most_at_once, bites])
	check("and there is a rest between them", gap > 5.0, "%.1f s" % gap)
	away_with_you()


func never_through_anything() -> void:
	var reef := Vector3(75, -4.0, 75)
	await put(reef + Vector3(0, 0, 0))
	crossed = 0
	_was.clear()
	var h := one("Hammerhead") as Hammerhead
	var t := one("TigerShark") as TigerShark
	h.come(player, 24.0)
	t.come(player, 24.0)
	check("hunters find a way in to the reef", h.visible or t.visible)
	h.angry = 60.0
	var swum := 0.0
	var last := t.global_position
	for i in 60 * 28:
		stay_at(reef + Vector3(4.0 * sin(i * 0.004), 0, 4.0 * cos(i * 0.003)))
		await get_tree().physics_frame
		swum += t.global_position.distance_to(last)
		last = t.global_position
	check("they swim round the reef and never through it", crossed == 0 and swum > 20.0, "%d times through, %.0f m swum" % [crossed, swum])
	away_with_you()


func blood_brings_them() -> void:
	var t := one("TigerShark") as TigerShark
	await put(DEEP)
	t.leave(170.0)
	Weather.hour = 21.0
	world.shark.clock = 2000.0
	seed(4)
	all.asleep = false
	var look := func() -> bool: # five times as many chances as usual, to leave luck out of it
		if Engine.get_physics_frames() % 15 == 0:
			all.call("_who_comes")
		return t.visible
	var alone := await hang(10.0, null, look)
	all.smell(DEEP + Vector3(6, 0, 0), 0.8)
	all.smell(DEEP + Vector3(6, 0, 0), 0.8)
	all.smell(DEEP + Vector3(6, 0, 0), 0.8)
	var came := await hang(90.0, null, look)
	check("nothing is due yet, but blood in the water brings a shark", not alone and came, "too soon: %s, came: %s, the right place: %s, others near: %d" % [alone, came, all.suits(&"tiger_shark", player), all.near_to(player)])
	away_with_you()
	Weather.hour = 12.0
	t.leave(0.0)
	var by_day := await hang(12.0, null, func() -> bool: return t.visible)
	check("no tiger shark by day out here", not by_day)
	all.asleep = true
	away_with_you()
	Weather.hour = 17.0


func barracuda_and_glint() -> void:
	var b := one("Barracuda") as Barracuda
	await put(DEEP)
	check("a barracuda has no eye for somebody with nothing that shines", not Barracuda.glints(player))
	give({&"scrap": 2})
	check("but metal glints", Barracuda.glints(player))
	b.come(player)
	var aimed := [0]
	var struck := await hang(25.0, null, func() -> bool:
		aimed[0] += int(b.state == Barracuda.State.AIM)
		return bites > 0)
	check("it hangs there, turns its nose at you, and then strikes at the metal", struck and absf(lost - 18.0) < 0.5 and aimed[0] > 36, "lost %.1f, %.1f s with its nose at you" % [lost, aimed[0] / 60.0])
	await hang(4.5)
	check("and then it is gone", b.is_away() and bites == 1)
	all.set("_claims", {})
	b.come(player)
	await hang(6.0)
	b.fish.hurt(player)
	await hang(20.0)
	check("a stab sends it off", b.is_away() and bites == 1)
	player.pockets.goods.clear()


func two_people() -> void:
	await put(DEEP)
	var other: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	world.add_child(other)
	other.needs.process_mode = Node.PROCESS_MODE_DISABLED
	player.camera.make_current()
	var theirs := [0.0]
	other.needs.hurt.connect(func(much: float) -> void:
		theirs[0] += much
		other.needs.health = 100.0)
	other.go_home(Transform3D(Basis.IDENTITY, DEEP + Vector3(2.5, 0, 0)))
	await ticks(2)
	check("two divers side by side are attacked less", all.nerve(player) < 0.6 and all.nerve(other) < 0.6)
	var there := DEEP + Vector3(0, 0, -26)
	other.go_home(Transform3D(Basis.IDENTITY, there))
	other.mode = Player.Mode.SWIM
	await ticks(2)
	check("on their own they are not", all.nerve(player) == 1.0 and all.nerve(other) == 1.0)
	var b := one("BullShark") as BullShark
	b.come(other)
	await hang(80.0, null, func() -> bool:
		other.global_position = there
		other.velocity = Vector3.ZERO
		return theirs[0] > 20.0)
	check("a bull shark bites the one it came for, and the other feels nothing", theirs[0] > 20.0 and lost == 0.0, "%.0f and %.0f" % [theirs[0], lost])
	check("the first is still fair game for something else", all.may_attack(one("TigerShark"), player) and not all.may_attack(one("TigerShark"), other))
	away_with_you()
	other.queue_free()
