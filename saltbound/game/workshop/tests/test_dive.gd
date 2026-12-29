extends "res://workshop/tests/test_kit.gd"
## Air, swimming under water, the mask, the torch, the pump and its hose, and lift bags.

const OPEN := Vector3(40, 0, 20) ## open water, 11 metres deep

var said: Array[String] = []
var heard: Array[String] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.water = 100.0
	await down_and_up()
	await how_long()
	await no_air()
	await bitten()
	await gliding()
	await lying_flat()


# ---------------------------------------------------------------- helpers

## In the water, with a full breath and nothing wrong with you.
func swim_at(at: Vector3, way := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, way), at))
	player.needs.recover()
	player.needs.health = 100.0
	player.needs.water = 100.0
	player.needs.food = 100.0
	await ticks(4)
	player.needs.air = 100.0


func until(what: Callable, most: float) -> float:
	for i in roundi(most * 60.0):
		if what.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


## How many seconds of a full breath go by in one second of doing this.
func cost_of(doing: Callable) -> float:
	await swim_at(OPEN + Vector3(0, -7, 0))
	doing.call()
	await seconds(1.0)
	var before := player.needs.air_left()
	await seconds(5.0)
	var used := (before - player.needs.air_left()) / 5.0
	let_go()
	player.pitch = 0.0
	return used


# ---------------------------------------------------------------- air

func down_and_up() -> void:
	print("down and up")
	await swim_at(OPEN + Vector3(0, -1.4, 0))
	await seconds(1.0)
	check("at the top you breathe", not player.eyes_under and player.needs.air == 100.0)
	key(KEY_C, true)
	var down: float = await until(func() -> bool: return player.global_position.y < -10.9, 12.0)
	key(KEY_C, false)
	check("down to the bottom at 11 m", down > 2.0 and down < 7.0, "%.1f s" % down)
	check("and that used some air", player.needs.air < 97.0 and player.needs.air > 75.0, "%.0f left" % player.needs.air)
	await ticks(20)
	check("the ring shows it", world.hud.get_node("AirRing").visible)
	key(KEY_SPACE, true)
	var up: float = await until(func() -> bool: return not player.eyes_under, 12.0)
	key(KEY_SPACE, false)
	check("and back up with plenty to spare", up > 2.0 and up < 7.0 and player.needs.air > 60.0, "%.1f s, %.0f left" % [up, player.needs.air])
	var full: float = await until(func() -> bool: return player.needs.air >= 100.0, 5.0)
	check("your lungs fill in about two seconds", full >= 0.0 and full < 2.2, "%.1f s" % full)
	await seconds(2.0)
	check("and then the ring goes away", not world.hud.get_node("AirRing").visible)


func how_long() -> void:
	print("how long a breath lasts")
	var swimming: float = await cost_of(func() -> void: key(KEY_W, true))
	var hard: float = await cost_of(func() -> void: key(KEY_W, true); key(KEY_SHIFT, true))
	var still: float = await cost_of(func() -> void: pass)
	check("45 seconds swimming about", absf(swimming - 1.0) < 0.05, "%.2f" % swimming)
	check("twice as fast flat out", absf(hard - 2.0) < 0.1, "%.2f" % hard)
	check("and half as fast hanging still", absf(still - 0.5) < 0.05, "%.2f" % still)
	await swim_at(OPEN + Vector3(0, -8, 0))
	player.needs.air = 50.0
	player.needs.give_air(9.0)
	check("nine seconds of air from somebody are a fifth of a breath", absf(player.needs.air - 70.0) < 0.5, "%.1f" % player.needs.air)


func no_air() -> void:
	print("no air left")
	await swim_at(OPEN + Vector3(0, -8, 0))
	var beats := [0]
	var last := [0.0]
	player.needs.air = 30.0
	var quiet := true
	for i in 60 * 40:
		await get_tree().physics_frame
		if player.needs.beat > last[0]:
			beats[0] += 1
			quiet = quiet and player.needs.air_left() <= Needs.POUNDING + 0.1
		last[0] = player.needs.beat
		if player.needs.air <= 0.0:
			break
	check("your heart pounds for the last 12 seconds and not before", beats[0] > 15 and quiet, "%d beats" % beats[0])
	check("nothing has hurt you yet", player.needs.health > 99.0, "%.0f" % player.needs.health)
	check("the picture has closed in", world.hud.get_node("LastBreath").visible and player.needs.short > 0.97)
	await seconds(3.0)
	var lost := 100.0 - player.needs.health
	check("with none left it takes 12 health a second", lost > 28.0 and lost < 40.0, "%.0f in 3 s" % lost)
	var gasps := [0.0]
	var gasped := func(how: float) -> void: gasps[0] = how
	player.needs.came_up.connect(gasped)
	key(KEY_SPACE, true)
	key(KEY_SHIFT, true)
	var up: float = await until(func() -> bool: return not player.eyes_under, 8.0)
	let_go()
	check("swimming up flat out gets you there alive", up > 0.0 and player.needs.health > 5.0, "%.1f s, health %.0f" % [up, player.needs.health])
	await ticks(3)
	check("and you come up gasping", gasps[0] > 0.9, "%.2f" % gasps[0])
	player.needs.came_up.disconnect(gasped)
	await seconds(2.5)
	check("with air in your lungs again", player.needs.air >= 100.0 and player.needs.short <= 0.0)


func bitten() -> void:
	print("a bite")
	await swim_at(OPEN + Vector3(0, -6, 0))
	var bubbles := [0.0]
	var blown := func(how: float) -> void: bubbles[0] = maxf(bubbles[0], how)
	player.needs.breathed_out.connect(blown)
	var before := player.needs.air_left()
	player.needs.harm(20.0, &"bite")
	var gone := before - player.needs.air_left()
	check("a bite knocks some air out of you", gone > 4.0 and gone < 9.0 and bubbles[0] > 0.5, "%.1f s, bubbles %.1f" % [gone, bubbles[0]])
	player.needs.breathed_out.disconnect(blown)


# ---------------------------------------------------------------- swimming

func gliding() -> void:
	print("strokes and glides")
	await swim_at(OPEN + Vector3(0, -6, 0))
	key(KEY_W, true)
	await seconds(3.0)
	var slow := INF
	var fast := 0.0
	var before := player.global_position
	var strokes := player.stroke
	for i in 60 * 6:
		await get_tree().physics_frame
		slow = minf(slow, player.velocity.length())
		fast = maxf(fast, player.velocity.length())
	var mean := player.global_position.distance_to(before) / 6.0
	check("you move on with every stroke", fast - slow > 0.4 and fast - slow < 2.0, "%.1f to %.1f m/s" % [slow, fast])
	check("and are as quick as before", absf(mean - player.swim_speed) < 0.25, "%.2f m/s" % mean)
	check("about a stroke every two seconds", player.stroke - strokes > 2.5 and player.stroke - strokes < 4.5, "%.1f in 6 s" % (player.stroke - strokes))
	before = player.global_position
	key(KEY_W, false)
	await seconds(4.0)
	var on := player.global_position.distance_to(before)
	check("then you glide on for a bit", on > 1.6 and on < 4.0, "%.1f m" % on)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await seconds(2.0)
	before = player.global_position
	await seconds(4.0)
	let_go()
	check("flat out is half as fast again", player.global_position.distance_to(before) / 4.0 > player.swim_speed * 1.3, "%.1f m/s" % (player.global_position.distance_to(before) / 4.0))


## Under water you lie along your way, so you take up less room.
func lying_flat() -> void:
	print("lying flat")
	await swim_at(OPEN + Vector3(0, -1.4, 0))
	await seconds(1.5)
	var highest := 0.0
	var last := player.camera.global_position.y
	key(KEY_C, true)
	for i in 60 * 6:
		await get_tree().process_frame
		highest = maxf(highest, absf(player.camera.global_position.y - last))
		last = player.camera.global_position.y
	key(KEY_C, false)
	check("your eyes don't jump as you lie down", highest < 0.09, "%.3f m in one picture" % highest)
	check("they come close to the sand", player.camera.global_position.y + 11.03 < 0.95 and player.flat == 1.0, "%.2f m over it" % (player.camera.global_position.y + 11.03))
	# a wall with a gap in it that nobody could stand in
	var wall := StaticBody3D.new()
	for part: Array in [[Vector3(12, 3, 0.4), Vector3(0, 2.7, 0)], [Vector3(12, 0.1, 0.4), Vector3(0, 0.02, 0)]]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = part[0]
		c.shape = b
		c.position = part[1]
		wall.add_child(c)
	world.add_child(wall)
	wall.global_position = Vector3(player.global_position.x, -11.03, player.global_position.z - 3.0)
	player.yaw = 0.0
	key(KEY_W, true)
	await seconds(3.0)
	key(KEY_W, false)
	check("and you fit through a gap one metre high", player.global_position.z < wall.global_position.z - 1.0, "%.1f m past it" % (wall.global_position.z - player.global_position.z))
	wall.queue_free()
	key(KEY_SPACE, true)
	await seconds(5.0)
	key(KEY_SPACE, false)
	await seconds(1.5)
	check("at the top you are upright again", player.flat == 0.0 and absf(player.depth - player.float_line) < 0.25, "%.2f, %.2f" % [player.flat, player.depth])
