extends "res://workshop/tests/test_kit.gd"
## Fishing things out of the sea: the hook, grabbing by hand, nets, and the current that brings it all past.

const OUT_TO_SEA := -1.224 ## facing the way the current goes, well clear of the island

var hook: HookTool


func run() -> void:
	hook = player.hands.hook
	quiet_but_for_the_hook()
	await wind_up()
	await how_far()
	await aiming()
	await catches()
	await comes_back()
	await odd_places()
	await with_a_controller()
	await full_pockets()
	await by_hand()


## No thirst and no shark, and nothing in the water but what a test puts there.
func quiet_but_for_the_hook() -> void:
	quiet()
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	world.drift.set_physics_process(false) # nothing new comes, but what is there still drifts


func ready_on_deck(at := Vector3(0.9, 0, 0.9), facing := OUT_TO_SEA) -> void:
	await put_on_deck(at, facing)
	player.pitch = -0.12
	for i in 90:
		if player.hands.ready_to_use() and hook.state == HookTool.State.IN_HAND:
			break
		await get_tree().physics_frame


## Holds the button until the wind-up is this strong, then lets go.
func throw(power := 1.0) -> void:
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 120:
		await get_tree().physics_frame
		if hook.state == HookTool.State.WINDING and hook.power >= power:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(2)


## Looks at something and throws a little past it, the way a player learns to, because it is drifting off all the while.
func throw_at(f: Flotsam) -> bool:
	await throw(aim_past(f))
	return await until(HookTool.State.OUT)


## Looks a little past something, and says how hard to throw.
func aim_past(f: Flotsam) -> float:
	var goal := f.global_position + Vector3(world.drift.flow.x, 0, world.drift.flow.y) * 1.8
	look_at_spot(goal)
	return strength_for(Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length())


func strength_for(distance: float) -> float:
	var best := 1.0
	var off := 99.0
	var eyes := player.camera.global_position.y
	for i in 51:
		var power := i / 50.0
		var angle := atan2(-eyes, distance) + deg_to_rad(11.0)
		var speed := lerpf(HookTool.SLOWEST, HookTool.FASTEST, power)
		var up := sin(angle) * speed
		var time := (up + sqrt(up * up + 2.0 * HookTool.GRAVITY * eyes)) / HookTool.GRAVITY
		var miss := absf(cos(angle) * speed * time - distance)
		if miss < off:
			off = miss
			best = power
	return best


func until(state: HookTool.State, most := 6.0) -> bool:
	for i in roundi(most * 60):
		if hook.state == state:
			return true
		await get_tree().physics_frame
	return false


## Holds the button until the hook is back in hand. Says how long that took, or minus one if it never came.
func reel(most := 12.0) -> float:
	mouse(MOUSE_BUTTON_LEFT, true)
	var t := 0
	while hook.state != HookTool.State.IN_HAND and t < most * 60:
		await get_tree().physics_frame
		t += 1
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(0.5)
	return t / 60.0 if hook.state == HookTool.State.IN_HAND else -1.0


## Puts something in the water this far ahead of the player and this far to the right.
func afloat(kind: StringName, ahead: float, right := 0.0) -> Flotsam:
	var f := world.drift.make(kind)
	var way := Vector3.FORWARD.rotated(Vector3.UP, player.yaw + ship.global_rotation.y)
	var at := player.global_position + way * ahead + Vector3(-way.z, 0, way.x) * right
	f.global_position = Vector3(at.x, 0, at.z)
	f.reset_physics_interpolation()
	return f


func carried() -> int:
	var n := 0
	for k in player.pockets.goods:
		n += player.pockets.goods[k]
	return n


func reach_of_hook() -> float:
	var d := hook.head.global_position - player.global_position
	return Vector2(d.x, d.z).length()


func wind_up() -> void:
	await ready_on_deck()
	check("the hook is in your hands to begin with", player.hands.holding == &"hook" and player.hands.visible and hook.in_hand.visible and not hook.head.visible)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.45)
	var half := hook.power
	var ring := world.hud.sight.power
	await seconds(0.7)
	check("holding the button winds it up", hook.state == HookTool.State.WINDING and half > 0.3 and half < 0.7 and ring > 0.2 and hook.power == 1.0, "%.2f after 0.45 s, the ring shows %.2f" % [half, ring])
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(3)
	check("letting go throws it", hook.state == HookTool.State.FLYING and hook.head.visible and hook.line.visible and not hook.in_hand.visible)
	await until(HookTool.State.OUT)
	await reel()
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.4)
	await click(MOUSE_BUTTON_RIGHT)
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(5)
	check("the aim button calls off a throw", hook.state == HookTool.State.IN_HAND and hook.power == 0.0)


func how_far() -> void:
	var far: Array[float] = []
	var times: Array[float] = []
	for power: float in [0.0, 0.5, 1.0]:
		await ready_on_deck()
		await throw(power)
		var landed := await until(HookTool.State.OUT)
		far.append(reach_of_hook() if landed else -1.0)
		times.append(await reel())
	check("a flick goes a little way and a full throw a long way", far[0] > 2.0 and far[0] < 8.0 and far[1] > far[0] + 3.0 and far[2] > 16.0 and far[2] < 27.0, "%.1f, %.1f and %.1f m" % far)
	check("it comes back when you pull", times.min() > 0.0 and times[2] < 5.0, "after %.1f, %.1f and %.1f s" % times)


## Look straight at something and throw. For each distance there has to be a strength that lands close to it.
func aiming() -> void:
	var words: Array[String] = []
	var worst := 0.0
	for d: float in [4.0, 7.0, 10.0, 13.0, 16.0, 19.0]:
		await ready_on_deck()
		var goal := player.global_position + Vector3.FORWARD.rotated(Vector3.UP, OUT_TO_SEA + ship.global_rotation.y) * d
		goal.y = 0.0
		look_at_spot(goal)
		await ticks(1)
		var power := strength_for(d)
		await throw(power)
		await until(HookTool.State.OUT)
		var off := Vector2(hook.head.global_position.x - goal.x, hook.head.global_position.z - goal.z).length()
		worst = maxf(worst, off)
		words.append("%.0f m at %.0f%%: %.1f m off" % [d, power * 100, off])
		await click(MOUSE_BUTTON_RIGHT)
		await until(HookTool.State.IN_HAND)
	check("you can hit what you look at, up to 19 m", worst < 2.1, ", ".join(words))


func catches() -> void:
	await ready_on_deck()
	var caught: Array[StringName] = []
	var got := {}
	player.hooked.connect(func(f: Flotsam) -> void: caught.append(f.kind))
	player.pockets.got.connect(func(kind: StringName, amount: int) -> void: got[kind] = got.get(kind, 0) + amount)
	var done := 0
	for i in 6:
		await ready_on_deck()
		player.pockets.goods.clear()
		caught.clear()
		got.clear()
		var f := afloat([&"plank", &"can", &"rope", &"box", &"barrel", &"crate"][i], 9.0 + i)
		var holds := 0
		for k: StringName in f.loot:
			holds += f.loot[k]
		await throw_at(f)
		await reel()
		await seconds(0.6)
		if caught.size() == 1 and carried() == holds and holds > 0:
			done += 1
		clear_the_sea()
	check("catches each kind of thing, and it ends up in your pockets", done >= 5, "%d of 6" % done)
	# a whole row in one pull
	await ready_on_deck()
	player.pockets.goods.clear()
	caught.clear()
	for i in 5:
		afloat(&"plank", 6.0 + i * 2.0, 0.5 * (i % 3 - 1))
	player.pitch = -0.06
	await throw(1.0)
	await until(HookTool.State.OUT)
	var took := await reel()
	await seconds(1.0)
	check("one pull sweeps up everything in its way", caught.size() >= 4 and carried() >= 4 and took < 6.0, "%d of 5 things, %d timber, %.1f s" % [caught.size(), carried(), took])
	var left := world.drift.all.filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Flotsam).state != Flotsam.State.ADRIFT)
	check("nothing is left stuck in the air", left.is_empty(), "%d left" % left.size())
	clear_the_sea()


func comes_back() -> void:
	await ready_on_deck()
	player.pockets.goods.clear()
	var f := afloat(&"box", 9.0)
	await throw_at(f)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.5)
	mouse(MOUSE_BUTTON_LEFT, false)
	var had := hook.caught.size()
	await click(MOUSE_BUTTON_RIGHT)
	var back := await until(HookTool.State.IN_HAND, 1.0)
	await seconds(1.0)
	check("the aim button lets go of a catch and brings the hook straight back", had == 1 and back and is_instance_valid(f) and f.state == Flotsam.State.ADRIFT and carried() == 0 and absf(f.global_position.y) < 0.6)
	clear_the_sea()


func odd_places() -> void:
	# straight down at your feet, straight up, and at the mast
	var fine := 0
	var words: Array[String] = []
	for aim: Array in [["down", Vector3(0.9, 0, 0.9), OUT_TO_SEA, -1.5, 0.3], ["up", Vector3(0.9, 0, 0.9), OUT_TO_SEA, 1.5, 0.6], ["straight up, hard", Vector3(0.9, 0, 0.9), OUT_TO_SEA, 1.5, 1.0], ["at the mast", Vector3(0.0, 0, 1.0), 0.0, 0.0, 0.7], ["along the deck", Vector3(-0.9, 0, 1.0), -0.5, -0.7, 0.4]]:
		await ready_on_deck(aim[1], aim[2])
		player.pitch = aim[3]
		await throw(aim[4])
		var landed := await until(HookTool.State.OUT, 5.0)
		await seconds(0.5)
		var height := hook.head.global_position.y - ship.global_position.y
		var t := await reel(8.0)
		if landed and t >= 0.0 and height > -1.2 and height < 0.6:
			fine += 1
		else:
			words.append("%s: landed %s, %.1f m from the deck, back after %.1f s" % [aim[0], landed, height, t])
	check("thrown down, up, at the mast or along the deck it still comes back", fine == 5, "%d of 5 %s" % [fine, words])
	# while the raft swings about
	ship.swing = 4.0 # four times its usual wander
	await ready_on_deck()
	var slowest := 0.0
	var home := 0
	for i in 5:
		await ready_on_deck(Vector3(0.9, 0, 0.9), OUT_TO_SEA + i * 0.5)
		await throw(1.0)
		await until(HookTool.State.OUT)
		await seconds(1.0)
		var t := await reel()
		slowest = maxf(slowest, t)
		home += 1 if t >= 0.0 else 0
	ship.swing = 1.0
	check("it works while the raft swings about", home == 5 and slowest < 6.0, "%d of 5, slowest pull %.1f s" % [home, slowest])
	# on the island, over sand, bushes and the lagoon
	fine = 0
	words.clear()
	for spot: Array in [[Vector3(-24.0, 0, -41.0), -2.2], [Vector3(-30.0, 0, -44.0), 1.4], [Vector3(-24.0, 0, -44.0), 2.4], [Vector3(-3.0, 0, -36.0), 1.86]]:
		await stand_at(spot[0], spot[1])
		for i in 60:
			if player.hands.ready_to_use():
				break
			await get_tree().physics_frame
		player.pitch = 0.1
		await throw(0.8)
		var landed := await until(HookTool.State.OUT, 5.0)
		await seconds(0.6)
		var over := hook.head.global_position.y - ground_or_sea(hook.head.global_position)
		var t := await reel(12.0)
		if landed and t >= 0.0 and over > -0.1 and over < 1.2:
			fine += 1
		else:
			words.append("at %s: landed %s, %.2f m over the ground, back after %.1f s" % [spot[0], landed, over, t])
	check("it works on the island", fine == 4, "%d of 4 %s" % [fine, words])
	# going overboard with the hook out
	await ready_on_deck()
	var f := afloat(&"plank", 8.0)
	await throw_at(f)
	mouse(MOUSE_BUTTON_LEFT, true)
	await ticks(12)
	mouse(MOUSE_BUTTON_LEFT, false)
	player.pitch = 0.0
	key(KEY_W, true)
	key(KEY_SPACE, true)
	for i in 180:
		await get_tree().physics_frame
		if player.mode == Player.Mode.SWIM:
			break
	let_go()
	await seconds(1.0)
	check("falling in puts the hook away and lets go of the catch", player.mode == Player.Mode.SWIM and hook.state == HookTool.State.IN_HAND and not hook.head.visible and is_instance_valid(f) and f.state == Flotsam.State.ADRIFT)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.5)
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(0.3)
	check("and you can't throw it while you swim", hook.state == HookTool.State.IN_HAND)
	clear_the_sea()


## How high the ground is here, or the sea if that is higher.
func ground_or_sea(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40, p.z), Vector3(p.x, -20, p.z), Player.GROUND)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	return maxf(hit.position.y if hit else -11.0, sea.call("height_at", p.x, p.z))


func stand_at(at: Vector3, facing: float) -> void:
	let_go()
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60.0, at + Vector3.DOWN * 20.0, Player.GROUND)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	player.go_home(Transform3D(Basis(Vector3.UP, facing), (hit.position if hit else at) + Vector3.UP * 0.05))
	await seconds(0.6)


func with_a_controller() -> void:
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	stick(JOY_AXIS_RIGHT_X, 0.3) # so that it knows a controller is in use
	await ticks(2)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	await ready_on_deck()
	player.pockets.goods.clear()
	var f := afloat(&"box", 10.0)
	var strength := aim_past(f)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i in 90:
		await get_tree().physics_frame
		if hook.power >= strength:
			break
	var wound := hook.power
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await until(HookTool.State.OUT)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await until(HookTool.State.IN_HAND)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seconds(0.6)
	check("the right trigger winds, throws and pulls", wound > 0.1 and carried() >= 2, "%d plastic" % carried())
	# a trigger that trembles half way is still one press
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.6)
	await ticks(4)
	for v: float in [0.52, 0.47, 0.55, 0.44, 0.58, 0.49]:
		stick(JOY_AXIS_TRIGGER_RIGHT, v)
		await ticks(3)
	var still_winding := hook.state == HookTool.State.WINDING
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await until(HookTool.State.OUT)
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(3)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var back := await until(HookTool.State.IN_HAND, 1.0)
	check("a trembling finger does not throw it early", still_winding)
	check("the left trigger brings it back", back)
	controls.kind = PlayerInput.Kind.ANYTHING
	clear_the_sea()


func full_pockets() -> void:
	await ready_on_deck()
	player.pockets.goods = {&"timber": 19} as Dictionary[StringName, int]
	var told := []
	player.pockets.no_room.connect(func(kind: StringName) -> void: told.append(kind))
	var f := afloat(&"pallet", 7.0)
	await throw_at(f)
	await reel()
	await seconds(0.6)
	check("pockets hold 20 of a thing and no more", player.pockets.goods[&"timber"] == Catalogue.CARRY and told.has(&"timber"), "%d timber" % player.pockets.goods[&"timber"])
	clear_the_sea()
	# when nothing in it fits, it is not thrown away
	f = afloat(&"plank", 7.0)
	await throw_at(f)
	await reel()
	await seconds(0.6)
	check("what you have no room for at all stays in the sea", is_instance_valid(f) and f.state == Flotsam.State.ADRIFT and player.pockets.goods[&"timber"] == Catalogue.CARRY)
	player.pockets.goods.clear()
	clear_the_sea()


func by_hand() -> void:
	await ready_on_deck(Vector3(1.15, 0, 0.6))
	var f := afloat(&"box", 1.1)
	await ticks(10)
	look_at_spot(f.global_position)
	await ticks(4)
	look_at_spot(f.global_position)
	await ticks(3)
	var words := world.hud.use_label.text
	await tap(KEY_E)
	await seconds(0.6)
	check("grabs things beside the raft by hand", world.hud != null and words.contains("plastic crate") and carried() >= 2, "[%s], %d plastic" % [words, carried()])
	player.pockets.goods.clear()
	# and swimming
	clear_the_sea()
	player.go_home(Transform3D(Basis(Vector3.UP, OUT_TO_SEA), Vector3(9, -1.2, 9)))
	await seconds(1.2)
	f = afloat(&"plank", 5.0)
	key(KEY_W, true)
	for i in 60 * 6:
		look_at_spot(f.global_position)
		await get_tree().physics_frame
		if world.hud.use_label.visible:
			break
	let_go()
	await tap(KEY_E)
	await seconds(0.6)
	check("and while swimming", player.mode == Player.Mode.SWIM and carried() >= 1, "%d timber" % carried())
	player.pockets.goods.clear()
	clear_the_sea()
