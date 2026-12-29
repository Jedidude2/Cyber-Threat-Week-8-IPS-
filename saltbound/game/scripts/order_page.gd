class_name OrderPage
extends Control
## A page in the log book: the notes the traders gave you, about what to bring them next time.

var visits: Visits


func _draw() -> void:
	var some := visits.open_orders() if is_instance_valid(visits) else []
	if some.is_empty():
		Letters.write_all(self, "Nobody has asked you for anything. When a trader comes by, look for a note among their goods.", Vector2(46, 60), 27, size.x * 0.5 - 80.0, Letters.FADED) # on one page, not over the fold
		return
	var y := 30.0
	var tall := minf((size.y - 60.0) / maxf(some.size(), 1.0), 190.0)
	for i in some.size():
		var o: Dictionary = some[i]
		draw_set_transform(Vector2(40, y), deg_to_rad(-0.9 if i % 2 else 0.7), Vector2.ONE)
		draw_style_box(BagCard.paper(), Rect2(0, 0, size.x - 80.0, tall - 14.0))
		draw_circle(Vector2((size.x - 80.0) / 2.0, 12.0), 7.0, Letters.RUST) # a pin
		Letters.write(self, o.who, Vector2(28, 14), 34, Letters.RUST, 0, Letters.LEFT, true)
		Letters.write(self, "$%d" % o.pays, Vector2(size.x - 110.0, 14), 34, Letters.GOOD, 0, Letters.RIGHT, true)
		Letters.write_all(self, o.words, Vector2(28, 62), 27, size.x - 150.0, Letters.INK)
		y += tall
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
