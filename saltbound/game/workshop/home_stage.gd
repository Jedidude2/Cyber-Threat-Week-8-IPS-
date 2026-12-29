extends RefCounted
## A furnished home on the home island, put up in one go for pictures. In shoot.gd:  home:x,z,degrees
## The front, with the steps and the porch, looks along +z before it is turned.

const WIDE := 4
const DEEP := 3 ## and one more row for the porch


static func build(world: Node, x: float, z: float, degrees: float) -> Plot:
	var land := world.get_node("Buildings") as Land
	var way := Basis(Vector3.UP, deg_to_rad(degrees))
	var high := -10.0
	for cx in WIDE:
		for cy in DEEP + 1:
			high = maxf(high, land.ground_under(Transform3D(way, Vector3(x, 0, z) + way * Deck.centre_of(Vector2i(cx, cy)))).y)
	var home := land.new_plot(Transform3D(way, Vector3(x, Land.level_for(Vector2(0, high)), z)))
	var deck := home.deck
	for cx in WIDE:
		for cy in DEEP + 1:
			deck.add_floor(&"floor", Vector2i(cx, cy))
	var f := deck.frame
	for cx in WIDE:
		f.put(&"window" if cx in [1, 2] else &"wall", Frame.edge(Vector2i(cx, 0), 0, 0))
		f.put([&"window", &"doorway", &"wall", &"window"][cx], Frame.edge(Vector2i(cx, DEEP - 1), 2, 0))
	for cy in DEEP:
		f.put(&"window" if cy == 1 else &"wall", Frame.edge(Vector2i(0, cy), 3, 0))
		f.put(&"window" if cy == 1 else &"wall", Frame.edge(Vector2i(WIDE - 1, cy), 1, 0))
		for cx in WIDE:
			f.put(&"roof_palm", Vector4i(cx, cy, Frame.Place.ROOF, 0))
	f.put(&"fence", Frame.edge(Vector2i(0, DEEP), 3, 0))
	f.put(&"fence", Frame.edge(Vector2i(WIDE - 1, DEEP), 1, 0))
	for cx in WIDE:
		if cx == 1:
			f.put(&"steps", Vector4i(cx, DEEP, Frame.Place.SIDE + 2, 0))
		else:
			f.put(&"fence", Frame.edge(Vector2i(cx, DEEP), 2, 0))
	# what is in it
	deck.add_thing(&"bunk", Vector2i(0, 0), 0)
	deck.add_thing(&"bunk", Vector2i(0, 2), 2)
	deck.add_thing(&"rug", Vector2i(1, 1), 0)
	deck.add_thing(&"table", Vector2i(1, 1), 0)
	deck.add_thing(&"stool", Vector2i(1, 2), 0, 0, 1)
	deck.add_thing(&"stool", Vector2i(2, 1), 0, 0, 0)
	deck.add_thing(&"torch", Vector2i(2, 2), 0, 0, 2)
	deck.add_thing(&"shelf", Vector2i(1, 0), 0)
	deck.add_thing(&"cabinet", Vector2i(3, 2), 1)
	for cx: int in [2, 3]:
		var tank := deck.add_thing(&"tank", Vector2i(cx, 0), 0)
		for one: Array in [[&"clownfish", 0.05], [&"blue_tang", 0.4], [&"butterflyfish", 0.2]]:
			tank.call(&"put_fish", {"kind": one[0], "kilos": one[1], "by": 0})
	# and on the porch
	deck.add_thing(&"seat", Vector2i(3, DEEP), 0)
	deck.add_thing(&"sign", Vector2i(0, DEEP), 0, 0, 2)
	deck.add_thing(&"torch", Vector2i(0, DEEP), 0, 0, 3)
	deck.add_thing(&"torch", Vector2i(2, DEEP), 0, 0, 2)
	deck.add_thing(&"flagpole", Vector2i(3, DEEP), 0, 0, 2)
	return home
