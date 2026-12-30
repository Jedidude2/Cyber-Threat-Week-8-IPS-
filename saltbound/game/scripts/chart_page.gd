class_name ChartPage
extends Control
## The sea chart in the log book. On the right is the sea as the crew knows it, north up: true coasts, a little picture for every
## place, what the job has marked, and the raft and which way it points. A place that is new is drawn while you look. On the left
## is the note you have, which you can let go of here, or else the places you know and how far they are.

const PEN := 1.5 ## seconds to draw a new place
const HAND := &"pip" ## the town's own chart maker writes the names
const SEA := Rect2(536, 4, 494, 576)
const PENCIL := Color(0.30, 0.30, 0.34, 0.85)
const NAMES_BELOW := {&"home": 30.0, &"sandbar": 32.0, &"rocks": 26.0, &"town": -58.0} ## where the name goes, when it isn't right under the picture

var player: Player

var _live := Control.new() # what moves, over what doesn't
var _drawing: Array[StringName] = [] # new ones, the first is under the pen
var _pen := 0.0
var _sure := 0.0
var _clock := 0.0
var _until_list := 0.0
var _list: Array[Dictionary] = []
var _off := 0 # the first place in the list that shows


func _init() -> void:
	_live.set_anchors_preset(Control.PRESET_FULL_RECT)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_live)
	_live.draw.connect(_draw_live)


func _ready() -> void:
	visibility_changed.connect(_opened)


func _opened() -> void:
	if not is_visible_in_tree() or not is_instance_valid(player):
		return
	var chart := Chart.of(player)
	for id in chart.fresh:
		if chart.has(id) and not _drawing.has(id):
			_drawing.append(id)
	chart.fresh.clear()
	_pen = -0.35 # the page is still turning
	_sure = 0.0
	_until_list = 0.0
	queue_redraw()


## The button that drops things lets a job go here, so the book must not turn the page with it.
func wants_drop() -> bool:
	return is_instance_valid(player) and Jobs.of(player).current != null


func turn(way: Vector2i) -> void:
	if way.y != 0:
		_off = clampi(_off + way.y, 0, maxi(_list.size() - 9, 0))
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(player):
		return
	_clock += delta
	_sure -= delta
	_until_list -= delta
	if not _drawing.is_empty():
		var before := _pen
		_pen += delta / PEN
		if before <= 0.0 and _pen > 0.0:
			player.sounds.play("sketch", -13.0, 0.08)
		if _pen >= 1.0:
			_drawing.pop_front()
			_pen = 0.0
		queue_redraw()
	if _until_list <= 0.0:
		_until_list = 0.5
		_measure()
		queue_redraw()
	var jobs := Jobs.of(player)
	if jobs.current and player.controls.take(&"drop", 0.3, true):
		if _sure > 0.0:
			_sure = 0.0
			jobs.give_up()
			player.sounds.play("note_pin", -14.0, 0.05, 0.8)
		else:
			_sure = 3.0
			player.sounds.play("tick", -22.0)
		queue_redraw()
	_live.queue_redraw()


func _measure() -> void:
	_list.clear()
	var chart := Chart.of(player)
	var here := Vector2(player.global_position.x, player.global_position.z)
	for id in chart.all():
		var by := chart.spot_of(id) - here
		_list.append({"id": id, "name": chart.name_of(id), "far": by.length(), "way": Chart.way_in_words(Vector3(by.x, 0, by.y))})
	if chart.rumour and not chart.has(&"town"):
		var by: Vector2 = (Places.ALL[&"town"].at as Vector2) - here
		_list.append({"id": &"rumour", "name": "A town, they say", "far": by.length(), "way": Chart.way_in_words(Vector3(by.x, 0, by.y))})
	_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	_off = clampi(_off, 0, maxi(_list.size() - 9, 0))


# ---------------------------------------------------------------- the sea

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var ink: Color = JobNote.HANDS[HAND].ink
	var s := ChartInk.scale_of(SEA)
	draw_rect(SEA, Color(0.46, 0.74, 0.84, 0.40))
	for i in range(1, 8): # a line every hundred metres
		var x := ChartInk.spot(Vector2(-200 + i * 100, 0), SEA).x
		var y := ChartInk.spot(Vector2(0, -600 + i * 100), SEA).y
		if x > SEA.position.x and x < SEA.end.x:
			draw_line(Vector2(x, SEA.position.y), Vector2(x, SEA.end.y), Color(ink, 0.09), 1.4)
		if y > SEA.position.y and y < SEA.end.y:
			draw_line(Vector2(SEA.position.x, y), Vector2(SEA.end.x, y), Color(ink, 0.09), 1.4)
	draw_rect(SEA, Color(ink, 0.8), false, 3.0)
	draw_rect(SEA.grow(-6.0), Color(ink, 0.4), false, 1.4)
	ChartInk.picture(self, &"rose", SEA.end - Vector2(56, 62), 36.0, Color(ink, 0.65), 2.0)
	JobNote.write(self, HAND, "N", SEA.end - Vector2(56, 128), 26, ink, Letters.MIDDLE, true)
	ChartInk.picture(self, &"serpent", SEA.position + Vector2(62, 66), 38.0, Color(ink, 0.45), 2.0)
	const FROM := 296.0 # where nothing else is
	draw_line(SEA.position + Vector2(FROM, SEA.size.y - 20), SEA.position + Vector2(FROM + 100.0 * s, SEA.size.y - 20), ink, 2.4, true)
	for x: float in [FROM, FROM + 100.0 * s]:
		draw_line(SEA.position + Vector2(x, SEA.size.y - 26), SEA.position + Vector2(x, SEA.size.y - 14), ink, 2.4, true)
	JobNote.write(self, HAND, "100 m", SEA.position + Vector2(FROM + 50.0 * s, SEA.size.y - 50), 22, ink, Letters.MIDDLE)
	var chart := Chart.of(player)
	for id in chart.known:
		if not _drawing.has(id):
			_place(chart, id, ink, 1.0)
	for id in chart.marks:
		if not _drawing.has(id):
			_place(chart, id, ink, 1.0)
	if not _drawing.is_empty() and _pen > 0.0:
		_place(chart, _drawing[0], ink, _pen)
	if chart.rumour and not chart.has(&"town"): # only in pencil
		var there := ChartInk.spot(Places.ALL[&"town"].at, SEA)
		ChartInk.picture(self, &"rumour", there, 25.0, PENCIL, 3.0)
		for i in 9:
			draw_arc(there, 40.0, TAU * i / 9.0, TAU * (i + 0.6) / 9.0, 6, Color(PENCIL, 0.55), 2.0, true)
		JobNote.write(self, HAND, "They say there is a town", there + Vector2(-40, 42), 23, PENCIL, Letters.MIDDLE)
	_left_page(ink)


func _place(chart: Chart, id: StringName, ink: Color, upto: float) -> void:
	var at := ChartInk.spot(chart.spot_of(id), SEA)
	var own := chart.marks.has(id)
	var big := 13.0 if own else (27.0 if id == &"town" else 20.0)
	if own:
		ChartInk.picture(self, chart.look_of(id), at, big, ink, 2.0, upto)
	else:
		if not ChartInk.shore(self, id).is_empty(): # sand and shallows
			var s := ChartInk.scale_of(SEA)
			for line: PackedVector2Array in ChartInk.shore(self, id):
				var flat := Transform2D(0.0, Vector2(s, s), 0.0, ChartInk.spot(Vector2.ZERO, SEA)) * line
				if flat.size() > 4 and not Geometry2D.triangulate_polygon(flat).is_empty():
					draw_colored_polygon(flat, Color(0.86, 0.72, 0.44, 0.55 * upto))
		ChartInk.place(self, id, id, SEA, big, ink, 2.4, upto)
	if upto < 1.0:
		return
	var below: float = 13.0 if own else NAMES_BELOW.get(id, 19.0)
	var called := chart.name_of(id).trim_prefix("The ").capitalize() if not own else chart.name_of(id)
	var half := JobNote.pen(HAND).get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if own else 23).x * 0.5
	at.x = clampf(at.x, SEA.position.x + half + 8.0, SEA.end.x - half - 8.0)
	JobNote.write(self, HAND, called, at + Vector2(0, below - 2.0), 19 if own else 23, ink, Letters.MIDDLE)


func _draw_live() -> void:
	if not is_instance_valid(player):
		return
	var jobs := Jobs.of(player)
	var marks := jobs.marks() if jobs else ([] as Array[Dictionary])
	for i in marks.size():
		var at := ChartInk.spot(Vector2(marks[i].at.x, marks[i].at.z), SEA).clamp(SEA.position + Vector2(14, 14), SEA.end - Vector2(14, 14))
		if marks[i].what == &"job":
			var big := 11.0 + sin(_clock * 3.0) * 0.8
			_live.draw_arc(at, big * 2.1, 0.3, TAU + 0.05, 24, JobNote.RED, 3.0, true)
			ChartInk.cross(_live, at, big, 4.6)
		else:
			_live.draw_arc(at, 12.0, 0.0, TAU, 18, JobNote.RED, 2.4, true)
	var raft := Drift.of(player).ship if Drift.of(player) else null
	var here := ChartInk.spot(Vector2(player.global_position.x, player.global_position.z), SEA).clamp(SEA.position + Vector2(10, 10), SEA.end - Vector2(10, 10))
	if raft:
		var at := ChartInk.spot(Vector2(raft.global_position.x, raft.global_position.z), SEA).clamp(SEA.position + Vector2(14, 14), SEA.end - Vector2(14, 14))
		var bow := -raft.global_basis.z
		var turned := Transform2D(atan2(bow.x, -bow.z), at)
		var hull: PackedVector2Array = [Vector2(0, -17), Vector2(9, -5), Vector2(8, 12), Vector2(-8, 12), Vector2(-9, -5)]
		hull = turned * hull
		var shut := hull.duplicate()
		shut.append(hull[0])
		_live.draw_colored_polygon(hull, Color(0.10, 0.52, 0.56))
		_live.draw_polyline(shut, Letters.INK, 3.0, true)
		_live.draw_line(turned * Vector2(-7, -2), turned * Vector2(7, -2), Letters.PAPER, 3.0, true) # the sail
		_live.draw_line(turned * Vector2(0, -22), turned * Vector2(0, -36.0 - 2.0 * sin(_clock * 3.0)), Color(0.10, 0.52, 0.56), 3.0, true)
		if here.distance_to(at) > 12.0: # you, off the raft
			_live.draw_circle(here, 7.0, Letters.INK, true, -1.0, true)
			_live.draw_circle(here, 4.5, Letters.GOLD, true, -1.0, true)


# ---------------------------------------------------------------- the left hand page

func _left_page(ink: Color) -> void:
	var jobs := Jobs.of(player)
	if jobs.current:
		JobNote.draw(self, Rect2(62, 12, 388, 506), jobs.current.offer)
		var key := player.controls.button_name(&"drop")
		var words := "[%s]  let this job go" % key if _sure <= 0.0 else "Press [%s] again to let it go" % key
		Letters.write(self, words, Vector2(256, 542), 28, Letters.RUST if _sure > 0.0 else Letters.FADED, 0, Letters.MIDDLE)
		return
	Letters.write(self, "Places we know", Vector2(16, 0), 44, Letters.INK, 0, Letters.LEFT, true)
	var y := 68.0
	for i in range(_off, mini(_off + 9, _list.size())):
		var one := _list[i]
		ChartInk.picture(self, Chart.of(player).look_of(one.id), Vector2(38, y + 25), 19.0, ink, 2.0)
		Letters.write(self, one.name, Vector2(74, y), 30, Letters.INK, 0)
		var far: float = one.far
		var words := "right here" if far < 30.0 else "%d m, %s" % [roundi(far / 10.0) * 10, one.way]
		Letters.write(self, words, Vector2(74, y + 28), 24, Letters.FADED, 0)
		y += 56.0
	if _list.size() > 9:
		Letters.write(self, "%d of %d" % [mini(_off + 9, _list.size()), _list.size()], Vector2(470, 14), 24, Letters.FADED, 0, Letters.RIGHT)
	elif _list.size() < 4:
		Letters.write_all(self, "Sail close to a place and it goes on here by itself. The people in town know a few more.", Vector2(16, y + 14), 26, 440.0, Letters.FADED)
