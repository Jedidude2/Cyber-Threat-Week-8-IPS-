class_name SeaTalk
extends TalkPage
## Talking to somebody in another boat, on the same paper as in the town. "mate" has choices(who), face(), me() and says what it likes.

const ACROSS := 13.0 ## metres of water you can still hear them over

var mate: Skiff


func enter() -> void:
	_fill()


func _process(delta: float) -> void:
	if screen == null or not screen.open or screen.page() != self:
		return
	if not is_instance_valid(mate) or mate.is_queued_for_deletion() or mate.global_position.distance_to(player.global_position) > ACROSS:
		screen.close()
		return
	_clock += delta
	_letters = minf(_letters + delta * PACE, line.length())
	_look_at_them(delta)
	queue_redraw()


func _look_at_them(delta: float) -> void:
	var way := mate.face() - player.camera.global_position
	var high := tan(deg_to_rad(player.camera.fov) * 0.5)
	var up := atan2(way.y, Vector2(way.x, way.z).length())
	var round_ := atan2(-way.x, -way.z) - (player.ship.global_rotation.y if player.ship else 0.0)
	if _low:
		round_ -= atan(high * player.hud.size.x / maxf(player.hud.size.y, 1.0) * 0.40)
		up -= atan(high * 0.10)
	else:
		up -= atan(high * 0.50)
	var ease_in := 1.0 - exp(-6.0 * delta)
	player.yaw = wrapf(player.yaw + angle_difference(player.yaw, round_) * ease_in, -PI, PI)
	player.pitch = lerpf(player.pitch, clampf(up, -1.2, 1.2), ease_in)


func _next() -> void:
	line = _after.pop_front() if not _after.is_empty() else ""
	_letters = 0.0
	if line != "":
		screen.sound("page_talk", -20.0, "page", randf_range(0.95, 1.1))
	at = 0
	_fill()


func _fill() -> void:
	_choices.clear()
	if _after.is_empty():
		_choices.append_array(mate.choices(player))
	else:
		_choices.append({"say": "Go on"})
	at = clampi(at, 0, _choices.size() - 1)
	_place_rows()


func refresh() -> void:
	if is_instance_valid(mate):
		_fill()


func press(which: StringName) -> void:
	if which != &"main" or at >= _choices.size():
		return
	player.sounds.play("tick", -18.0)
	if not _after.is_empty():
		_next()
		return
	var one := _choices[at]
	_said = one.say
	if one.get("bye", false):
		screen.close()
		return
	var answer: Variant = (one["do"] as Callable).call() if one.has("do") else one.get("answer", "")
	if answer is String and answer != "":
		hear([answer])


func _draw() -> void:
	if not is_instance_valid(mate) or screen == null:
		return
	draw_style_box(BagCard.paper(), _paper)
	var inside := _paper.grow_individual(-26, -18, -24, -14)
	var y := inside.position.y
	if _said != "" and not _low:
		Letters.write(self, "You: " + _said, Vector2(inside.position.x, y), Letters.fitting("You: " + _said, 22, inside.size.x), Letters.FADED, 0)
		y += 28.0
	var size_now := Letters.size_for(line, BIG, Vector2(inside.size.x, inside.end.y - y))
	var left := int(_letters)
	for part in Letters.break_up(line, size_now, inside.size.x):
		if left <= 0:
			break
		Letters.write(self, part.substr(0, left), Vector2(inside.position.x, y), size_now, Letters.INK, 0)
		left -= part.length() + 1
		y += Letters.high(size_now) * 0.98
	for i in _rows.size():
		var which := _first + i
		var box := _rows[i]
		var words_here: String = _choices[which].say
		var there := Vector2(box.position.x + 16.0, box.position.y + (box.size.y - Letters.high(28)) * 0.5)
		if which == at:
			draw_style_box(BagCard.paper(), box.grow_individual(9.5 + 1.5 * sin(_clock * 5.0), 3, 4, 4))
			Letters.write(self, words_here, there, Letters.fitting(words_here, 28, box.size.x - 40.0), Letters.INK, 0)
		else:
			Letters.write(self, words_here, there, Letters.fitting(words_here, 28, box.size.x - 40.0), Letters.GOLD if _choices[which].get("first", false) else Letters.PAPER, 8)
