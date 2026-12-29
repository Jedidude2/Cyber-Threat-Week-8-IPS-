extends "res://workshop/tests/test_sail.gd"
## A trader meets a raft that is under sail, one that drops its anchor in time, and one that sails off while it lies there.

var least := INF


func run() -> void:
	var visits := world.get_node("Traders") as Visits
	visits.until_next = 9999.0
	steady_wind(Vector2(6.5, 0.0))
	await out_at_sea(Vector2(-160, 200), -PI / 2.0) # before the wind, with nothing but water ahead
	await raft(2, 4)
	var sail := rig(&"sail", Vector2i(0, -1), 0) as Sail
	await haul_up()
	sail.up = 1.0
	sail.angle = yaw_to_boom(-PI / 2.0, PI / 2.0)
	await seconds(12.0)

	var boat := send(visits, &"nola")
	await watch(boat, 120.0, func() -> bool: return boat.state in [Visitor.Way.GOING, Visitor.Way.AWAY])
	check("a trader keeps well clear of a raft under sail", ship.speed() > 1.0 and least > 20.0, "%.1f m, at %.1f m/s" % [least, ship.speed()])
	check("and gives up in the end", boat.state in [Visitor.Way.GOING, Visitor.Way.AWAY])
	boat.put_away()
	visits.on_the_way = null

	boat = send(visits, &"boof")
	await watch(boat, 25.0)
	check("another one waits for you to stop", boat.state == Visitor.Way.WAITING, Visitor.Way.keys()[boat.state])
	sail.up = 0.0
	anchor_of().let_go_anchor()
	await watch(boat, 90.0, func() -> bool: return boat.state == Visitor.Way.LYING)
	check("drop the anchor and it comes alongside", boat.state == Visitor.Way.LYING and least > 4.0, "%s, never nearer than %.1f m" % [Visitor.Way.keys()[boat.state], least])

	await haul_up()
	sail.up = 1.0
	await watch(boat, 120.0, func() -> bool: return boat.state in [Visitor.Way.GOING, Visitor.Way.AWAY])
	check("sail off from beside it and nothing touches", least > 4.0, "%.1f m" % least)


## Sets one out and brings it to where you can see it, without the long wait.
func send(visits: Visits, kind: StringName) -> Visitor:
	visits.send(kind)
	var boat := visits.trader(kind).boat
	for i in 30 * 200:
		if boat.distance_to(ship.global_position) < 90.0:
			break
		boat._physics_process(1.0 / 30.0)
	return boat


func watch(boat: Visitor, for_seconds: float, enough := Callable()) -> void:
	least = INF
	for i in roundi(for_seconds * 10.0):
		await ticks(6)
		least = minf(least, boat.distance_to(ship.global_position))
		if enough.is_valid() and enough.call():
			return
