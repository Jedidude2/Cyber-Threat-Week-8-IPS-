extends "res://workshop/tests/test_danger.gd"
## The calm water of Container Town: nothing with teeth comes near the pontoons, not after somebody in the water and not after the raft.


func run() -> void:
	await fresh()
	var town: Vector2 = Places.ALL[&"town"].at
	var berth := Jobs.of(world).spot(&"Berth").origin
	check("the water at the berth belongs to the town", Dangers.is_town_water(berth) and Dangers.is_town_water(berth + Vector3(60, 0, 60)))
	check("and the open sea doesn't", not Dangers.is_town_water(Vector3(0, 0, 0)))
	var out := TownPlace.of(world).global_basis.z
	var wet := berth + out * 9.0 + Vector3.DOWN * 1.2
	ship.put_at(Vector2(berth.x + out.x * 4.0, berth.z + out.z * 4.0), TownPlace.of(world).global_rotation.y)
	await put(wet)
	var nearest := 999.0
	for kind: String in ["TigerShark", "BullShark", "Hammerhead"]: # as if all three had followed you here
		var s := one(kind) as Predator
		s.come(player, 34.0)
		s.bold = 1.0
	world.shark.clock = 900.0
	world.shark.call("_arrive")
	all.smell(wet, 1.0)
	for i in 60 * 40:
		stay_at(wet)
		await get_tree().physics_frame
		if i < 60 * 14: # so long they may take to turn round and go
			continue
		for s: Node3D in get_tree().get_nodes_in_group(&"sharks"):
			if s.visible:
				nearest = minf(nearest, s.global_position.distance_to(wet))
	check("nobody is bitten in forty seconds, with blood in the water", bites == 0, "%d bites" % bites)
	# 34 m is as far as you can see in the water
	check("and what had followed you there has turned back", nearest > 34.0, "nearest %.0f m, %.0f m from the middle of the town" % [nearest, Vector2(wet.x - town.x, wet.z - town.y).length()])
