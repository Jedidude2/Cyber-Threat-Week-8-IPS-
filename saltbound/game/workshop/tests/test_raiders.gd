extends "res://workshop/tests/test_kit.gd"
## Raiders: a warning well before, a shut door, what they take, and what drives them off.

var land: Land
var raid: Raid
var plot: Plot
var chest: Locker
var door: Door


func _init() -> void:
	peaceful = true


func run() -> void:
	land = Land.of(player)
	raid = world.get_node("Raid")
	if not Raid.ON or not raid.is_processing():
		print("        raids are switched off")
		return
	build_a_house()
	await seconds(0.5)
	await nobody_home()
	await a_shut_door()
	await an_open_door()
	await facing_them()
	await a_spear()
	await saving()


# ---------------------------------------------------------------- helpers

## Two rooms wide and one deep, on posts, with a doorway at the front and a locker inside.
func build_a_house() -> void:
	var at := Vector3(-30, 0, -54)
	plot = land.new_plot(Transform3D(Basis.IDENTITY, Vector3(at.x, land.ground_at(at) + 0.7, at.z)))
	for x in 2:
		plot.deck.add_floor(&"floor", Vector2i(x, 0))
		plot.deck.frame.put(&"wall", Frame.edge(Vector2i(x, 0), 0, 0))
	plot.deck.frame.put(&"wall", Frame.edge(Vector2i(0, 0), 3, 0))
	plot.deck.frame.put(&"wall", Frame.edge(Vector2i(1, 0), 1, 0))
	plot.deck.frame.put(&"window", Frame.edge(Vector2i(1, 0), 2, 0))
	door = plot.deck.frame.put(&"doorway", Frame.edge(Vector2i(0, 0), 2, 0)).node as Door
	plot.deck.frame.put(&"steps", Vector4i(0, 0, Frame.Place.SIDE + 2, 0))
	chest = plot.deck.add_thing(&"locker", Vector2i(1, 0), 0) as Locker
	chest.goods = {&"timber": 40, &"rope": 12, &"raw_fish": 5}


func stand_in(at: Vector3, facing := 0.0) -> void:
	let_go()
	player.go_home(Transform3D(Basis(Vector3.UP, plot.global_rotation.y + facing), plot.to_global(at + Vector3.UP * 0.05)))
	player.pitch = 0.0
	await seconds(0.4)


## Waits until this is so, and says how many seconds it took.
func until(what: Callable, most: float) -> float:
	for i in int(most * 60.0):
		if what.call():
			return i / 60.0
		await ticks(1)
	return most


## A raid from the start, with the way in cut short.
func bring_them() -> void:
	raid.wait = 1.0
	await until(func() -> bool: return raid.stage == Raid.Stage.COMING, 6.0)
	raid._along = 2.0
	await until(func() -> bool: return raid.stage == Raid.Stage.ASHORE, 10.0)


func see_them_off() -> void:
	await until(func() -> bool: return raid.stage == Raid.Stage.LEAVING, 90.0)
	raid._along = Raid.OUT - 2.0
	await until(func() -> bool: return raid.stage == Raid.Stage.QUIET, 10.0)


# ---------------------------------------------------------------- the tests

func nobody_home() -> void:
	raid.wait = 2.0
	player.global_position += Vector3(300, 0, 0)
	await seconds(3.0)
	check("raiders don't come while you are away", raid.stage == Raid.Stage.QUIET and raid.wait > 0.0, "%.1f" % raid.wait)


func a_shut_door() -> void:
	await stand_in(Deck.centre_of(Vector2i(0, 0)))
	raid.wait = 1.0
	await until(func() -> bool: return raid.stage == Raid.Stage.COMING, 6.0)
	check("at home, a boat comes into sight far out", raid.stage == Raid.Stage.COMING and raid.boat.global_position.distance_to(plot.global_position) > 100.0, str(raid.stage))
	var took := await until(func() -> bool: return raid.stage != Raid.Stage.COMING, 100.0)
	check("and you have a minute", took > 50.0, "%.0f s" % took)
	await seconds(2.0)
	check("a shut door keeps them out", raid.stage == Raid.Stage.ASHORE and chest.goods[&"timber"] == 40 and raid.raiders.is_empty())
	await see_them_off()
	check("and they leave again", raid.stage == Raid.Stage.QUIET and raid.boat == null and chest.goods[&"timber"] == 40 and raid.wait > 600.0)


func an_open_door() -> void:
	door.swing(true, true)
	await bring_them()
	check("with the door open they come ashore", raid.raiders.size() == 2, "%d of them" % raid.raiders.size())
	var out := plot.to_global(Vector3(-6.0, 0, -4.0))
	player.go_home(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(out.x, land.ground_at(out) + 0.1, out.z)))
	var took := await until(func() -> bool: return raid.stage == Raid.Stage.LEAVING, 120.0)
	check("they take some plain goods, and nothing else", chest.goods.get(&"timber", 0) < 40 and chest.goods.get(&"timber", 0) >= 18 and chest.goods.get(&"rope", 0) >= 5 and chest.goods.get(&"raw_fish", 0) == 5, "%s left after %.0f s" % [chest.goods, took])
	await see_them_off()


func facing_them() -> void:
	chest.goods = {&"timber": 40}
	await stand_in(Deck.centre_of(Vector2i(0, 0)) + Vector3(0, 0, -0.3), PI)
	await bring_them()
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
	check("they run from somebody who faces them", raid.raiders.size() == 2 and raid.raiders.all(func(r: Raider) -> bool: return r.scared), "%d of them" % raid.raiders.size())
	await until(func() -> bool: return raid.stage == Raid.Stage.LEAVING, 60.0)
	var lying := 0
	for thing in Loose.of(player).all():
		if thing is Sack:
			lying += (thing as Sack).goods.get(&"timber", 0)
	check("and nothing is gone", chest.goods.get(&"timber", 0) + lying == 40, "%d in the locker, %d in sacks" % [chest.goods.get(&"timber", 0), lying])
	await see_them_off()


func a_spear() -> void:
	chest.goods = {&"timber": 40}
	await bring_them()
	var out := plot.to_global(Vector3(-6.0, 0, -4.0))
	player.go_home(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(out.x, land.ground_at(out) + 0.1, out.z)))
	await seconds(3.0)
	if raid.raiders.is_empty():
		check("a spear can touch them", false, "nobody came")
		return
	var one := raid.raiders[0]
	check("a spear can touch them", one.touched_by(one.global_position + Vector3(1, 1.2, 0), one.global_position + Vector3(-1, 1.2, 0), 0.3) and not one.touched_by(one.global_position + Vector3(3, 1.2, 0), one.global_position + Vector3(2, 1.2, 0), 0.3))
	one.bag = {&"scrap": 5}
	one.hurt(player)
	await seconds(1.0)
	var sacks := 0
	for thing in Loose.of(player).all():
		if thing is Sack and (thing as Sack).goods.get(&"scrap", 0) == 5:
			sacks += 1
	check("and then they drop what they have and run", one.scared and one.bag.is_empty() and sacks == 1, "%d sacks" % sacks)
	await see_them_off()
	check("and it ends", raid.stage == Raid.Stage.QUIET)


func saving() -> void:
	chest.goods = {&"timber": 40}
	await bring_them()
	raid.raiders[0].bag = {&"timber": 7}
	var kept: Dictionary = JSON.parse_string(JSON.stringify(raid.pack()))
	raid._leave()
	raid.unpack(kept)
	await seconds(0.2)
	check("what they held when you stopped playing is in the locker again", chest.goods[&"timber"] == 47, str(chest.goods))
	raid.unpack({"wait": "soon", "carried": [1]})
	await seconds(0.2)
	check("a damaged one does no harm", raid.wait == Raid.FIRST and chest.goods[&"timber"] == 47)
