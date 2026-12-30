extends "res://workshop/tests/test_kit.gd"
## Goes to a few places, does what a player does there and records what comes out of the speakers.
## Run it with ./listen.sh, which measures the recordings. It has to run at normal speed, so it takes a while.

const FOLDER := "user://listen/"
const OUT_TO_SEA := -1.224 ## facing the way the current goes

var _tape := AudioEffectRecord.new()


func _init() -> void:
	peaceful = true # so that it sounds the same every time


func run() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	seed(7) # so that what happens now and then happens at the same moments every time
	AudioServer.add_bus_effect(0, _tape)
	get_node("/root/Settings").set("volume", 0.7)
	get_node("/root/Settings").call("apply")
	var part := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "all"
	if part in ["all", "raft"]:
		await raft(4, 4)
		await put_on_deck(Vector3(-1.0, 0, 1.4))
		await seconds(1.0)
		await record("raft_still", 9.0)
		await record("raft_walking", 7.0, _pace_the_deck)
		await put_on_deck(Vector3(1.6, 0, 0.9), OUT_TO_SEA)
		await record("hook", 7.0, _use_the_hook)
		await put_on_deck(Vector3(0, 0, 2.55), PI)
		await record("falling_in", 3.0, func() -> void:
			key(KEY_W, true)
			await seconds(1.2)
			key(KEY_W, false))
		await record("swimming", 7.0, func() -> void:
			key(KEY_W, true)
			await seconds(7.0)
			key(KEY_W, false))
		player.global_position.y = -2.2
		await record("under_water", 8.0, func() -> void:
			key(KEY_C, true)
			await seconds(8.0)
			key(KEY_C, false))
	if part in ["all", "island"]:
		await stand_at(Vector3(-15.0, 0, -28.5), 0.6)
		await record("waters_edge_still", 7.0)
		await stand_at(Vector3(-30.0, 0, -44.0), 1.4)
		await record("sand_walking", 6.0, _wander.bind(KEY_W))
		await stand_at(Vector3(-30.0, 0, -44.0), 1.4)
		await record("sand_sprinting", 3.2, _wander.bind(KEY_W, true))
		await stand_at(Vector3(-24.0, 0, -44.0), 2.4)
		await record("island_still", 6.0)
		await record("jump_and_land", 3.0, func() -> void:
			for i in 3:
				await tap(KEY_SPACE)
				await seconds(0.9))
	var weather := get_node("/root/Weather")
	if part in ["all", "town"]:
		var town := TownPlace.of(player)
		player.go_home(Transform3D(Basis.IDENTITY, town.to_global(Vector3(-54.0, 0.95, 20.0))))
		weather.call("pose", "hour", "11.0")
		await seconds(2.0)
		await record("town_day", 14.0)
		await record("town_walking", 6.0, _pace_the_deck)
		weather.call("pose", "hour", "21.5")
		await seconds(2.0)
		await record("town_night", 14.0)
	if part in ["all", "storm"]:
		await raft(4, 4)
		await put_on_deck(Vector3(-1.0, 0, 1.4))
		weather.call("pose", "storm", "60")
		await seconds(3.0)
		await record("in_a_storm", 10.0)
		await record("thunder_above", 6.0, func() -> void:
			WorldSounds.play_at(&"thunder_near", player.global_position + Vector3(4.0, 4.0, -6.0), 0.0))


## Records while something happens.
func record(title: String, long: float, what := Callable()) -> void:
	_tape.set_recording_active(true)
	var until := Time.get_ticks_msec() + int(long * 1000.0)
	if what.is_valid():
		what.call()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	let_go()
	_tape.set_recording_active(false)
	_tape.get_recording().save_to_wav(FOLDER + title + ".wav")
	print("  recorded %s on %s" % [title, player.ground() if player.mode == Player.Mode.WALK else &"water"])
	await seconds(0.4)


## Three things in the water, one throw, and the rope pulled all the way in.
func _use_the_hook() -> void:
	for i in 3:
		var f := world.drift.make([&"plank", &"can", &"rope"][i])
		f.global_position = player.global_position + Vector3.FORWARD.rotated(Vector3.UP, player.yaw + ship.global_rotation.y) * (7.5 - i * 1.5)
		f.settle()
	look_at_spot(world.drift.all[0].global_position)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.40)
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(1.5)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(3.0)
	mouse(MOUSE_BUTTON_LEFT, false)


func _pace_the_deck() -> void:
	for i in 5:
		key(KEY_W if i % 2 == 0 else KEY_S, true)
		await seconds(1.0)
		let_go()
		await seconds(0.35)


func _wander(ahead: Key, sprint := false) -> void:
	if sprint:
		key(KEY_SHIFT, true)
	key(ahead, true)


## Puts the player on the land at this spot.
func stand_at(at: Vector3, facing: float) -> void:
	let_go()
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60.0, at + Vector3.DOWN * 20.0, Player.GROUND)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	player.go_home(Transform3D(Basis(Vector3.UP, facing), (hit.position if hit else at) + Vector3.UP * 0.05))
	await seconds(0.6)
