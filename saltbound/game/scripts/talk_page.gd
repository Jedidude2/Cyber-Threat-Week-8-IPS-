class_name TalkPage
extends BagPage
## Talking to somebody in the town: what they say on a slip of paper, and under it or beside it what you can say. It lies along the
## bottom of your screen, or on the right of a low one, and you look at them all the while, so their face stays in view.
##
## What there is to say comes from residents.gd. A line may be a list, and then each part waits until you go on.

const FAR := 4.6 ## metres you can walk away before they stop
const PACE := 62.0 ## letters a second
const BIG := 31

var them: Resident
var folk: Residents
var at := 0 ## the line you are on
var line := "" ## what they are saying

var _after: Array[String] = [] # the rest of it
var _said := "" # what you said last
var _choices: Array[Dictionary] = []
var _rows: Array[Rect2] = [] # where each line is on the page, for those that show
var _first := 0 # the first one that shows
var _letters := 0.0
var _paper := Rect2()
var _list := Rect2()
var _row := 44.0
var _low := false
var _clock := 0.0


## The page this person has open with somebody, or null.
static func with(who: Player, somebody: Resident) -> TalkPage:
	var bag := BagScreen.of(who)
	if bag and bag.open and bag.guest is TalkPage and (bag.guest as TalkPage).them == somebody:
		return bag.guest
	return null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Where the page lies on a screen this big.
func sheet_for(room: Vector2, low: bool) -> Rect2:
	if low:
		var beside := minf(room.x * 0.56, 1180.0)
		return Rect2(room.x - beside - 14.0, 8.0, beside, room.y - 16.0)
	var wide := minf(room.x - 32.0, 1500.0)
	var high := 440.0 if wide > 1200.0 else 580.0
	return Rect2((room.x - wide) * 0.5, room.y - high - 10.0, wide, high)


func enter() -> void:
	them.began_to_talk(player)
	_fill()


func lay_out(space: Vector2, low: bool) -> void:
	_low = low
	_row = 42.0 if low else 46.0
	if space.x > 1100.0:
		_paper = Rect2(-6, 0, space.x * 0.45, space.y - 4.0)
		_list = Rect2(space.x * 0.45 + 18.0, 0, space.x * 0.55 - 18.0, space.y)
	else:
		_paper = Rect2(-6, -2, space.x + 12.0, 128.0 if low else 158.0)
		_list = Rect2(0, _paper.end.y + 10.0, space.x, space.y - _paper.end.y - 10.0)
	_place_rows()


func _process(delta: float) -> void:
	if screen == null or not screen.open or screen.page() != self:
		return
	if not is_instance_valid(them) or not them.is_here() or them.global_position.distance_to(player.global_position) > FAR:
		screen.close()
		return
	_clock += delta
	_letters = minf(_letters + delta * PACE, line.length())
	_look_at_them(delta)
	queue_redraw()


## Turns your eyes so that their face is over the page, or to the left of it on a low screen.
func _look_at_them(delta: float) -> void:
	var eyes := player.camera.global_position
	var way := them.figure.face() - eyes
	var high := tan(deg_to_rad(player.camera.fov) * 0.5)
	var up := atan2(way.y, Vector2(way.x, way.z).length())
	var round := atan2(-way.x, -way.z) - (player.ship.global_rotation.y if player.ship else 0.0)
	if _low:
		round -= atan(high * player.hud.size.x / maxf(player.hud.size.y, 1.0) * 0.40)
		up -= atan(high * 0.10)
	else:
		up -= atan(high * 0.50)
	var ease_in := 1.0 - exp(-6.0 * delta)
	player.yaw = wrapf(player.yaw + angle_difference(player.yaw, round) * ease_in, -PI, PI)
	player.pitch = lerpf(player.pitch, clampf(up, -1.2, 1.2), ease_in)


# ---------------------------------------------------------------- what is said

## They say this. The parts of a longer speech come one at a time.
func hear(parts: Array) -> void:
	_after.assign(parts)
	_next()


func _next() -> void:
	line = _after.pop_front() if not _after.is_empty() else ""
	_letters = 0.0
	if line != "":
		them.figure.talk(clampf(line.length() * 0.045, 0.7, 5.0))
		screen.sound("page_talk", -20.0, "page", randf_range(0.95, 1.1))
	at = 0
	_fill()


func _fill() -> void:
	var were := _choices.size()
	_choices.clear()
	if _after.is_empty():
		_choices.append_array(folk.options(them, player))
	else:
		_choices.append({"say": "Go on"})
	at = clampi(at, 0, _choices.size() - 1)
	if were != _choices.size():
		_place_rows()


## Somebody else may have done something in the meantime. The line you are on stays the same one.
func refresh() -> void:
	if not is_instance_valid(them):
		return
	var on_now: String = _choices[at].say if at < _choices.size() else ""
	_fill()
	for i in _choices.size():
		if _choices[i].say == on_now:
			at = i
	_place_rows()


func press(which: StringName) -> void:
	if which != &"main" or at >= _choices.size():
		return
	player.sounds.play("tick", -18.0)
	if not _after.is_empty():
		_next()
		return
	var one := _choices[at]
	_said = one.say
	var keep_at := at
	var back: Variant = (one["do"] as Callable).call() if one.has("do") and (one["do"] as Callable).is_valid() else null
	if not is_instance_valid(screen) or not screen.open or screen.page() != self: # that opened something else, or said goodbye
		return
	var answer: Variant = back if back is String or back is Array else one.get("answer", "")
	var thanks := folk.thanks(them.who_is)
	if thanks != "" and (not answer is String or answer == ""):
		answer = thanks
	if answer is Array:
		hear(answer)
	elif answer is String and answer != "":
		hear([answer])
	at = keep_at
	_fill()


## The other button does the same as walking away.
func back() -> bool:
	return false


func words() -> String:
	var c := player.controls
	return "[%s]  say it      [%s]  walk away" % [screen.button(&"main"), c.button_name(&"bag")]


# ---------------------------------------------------------------- going up and down

func step(way: Vector2i) -> void:
	if way.y != 0 and _choices.size() > 1:
		at = posmod(at + signi(way.y), _choices.size())
		player.sounds.play("tick", -26.0)
		_place_rows()


func point(spot: Vector2) -> StringName:
	for i in _rows.size():
		if _rows[i].has_point(spot):
			if at != _first + i:
				at = _first + i
				player.sounds.play("tick", -30.0)
			return &"main"
	return &""


func _place_rows() -> void:
	var fit := maxi(int(_list.size.y / _row), 1)
	_first = clampi(_first, maxi(at - fit + 1, 0), at)
	_first = clampi(_first, 0, maxi(_choices.size() - fit, 0))
	_rows.clear()
	for i in mini(fit, _choices.size() - _first):
		_rows.append(Rect2(_list.position + Vector2(0, i * _row), Vector2(_list.size.x, _row - 4.0)))
	queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if not is_instance_valid(them) or screen == null:
		return
	var calling: String = Residents.WHO.get(them.who_is, {}).get("is", "")
	Letters.write(self, calling, Vector2(Letters.wide(them.title, 46, true) + 30.0, -52.0), 27, Letters.PAPER, 8)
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
		var room := box.size.x - 40.0
		if which == at:
			var out := 1.5 + 1.5 * sin(_clock * 5.0)
			draw_style_box(BagCard.paper(), box.grow_individual(8.0 + out, 3, 4, 4))
			Letters.write(self, words_here, Vector2(box.position.x + 16.0, box.position.y + (box.size.y - Letters.high(28)) * 0.5), Letters.fitting(words_here, 28, room), Letters.INK, 0)
		else:
			Letters.write(self, words_here, Vector2(box.position.x + 16.0, box.position.y + (box.size.y - Letters.high(28)) * 0.5), Letters.fitting(words_here, 28, room), Letters.GOLD if _choices[which].get("first", false) else Letters.PAPER, 8)
	if _first > 0:
		_more(_list.position + Vector2(_list.size.x - 20.0, 4.0), -1.0)
	if _first + _rows.size() < _choices.size():
		_more(_list.position + Vector2(_list.size.x - 20.0, _rows.size() * _row - 14.0), 1.0)


## A small arrow, where there is more to see that way.
func _more(where: Vector2, way: float) -> void:
	var points: PackedVector2Array = [where + Vector2(-9, -5 * way), where + Vector2(9, -5 * way), where + Vector2(0, 7 * way)]
	draw_colored_polygon(points, Letters.GOLD)
	points.append(points[0])
	draw_polyline(points, Letters.INK, 3.0, true)
