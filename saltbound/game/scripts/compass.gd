class_name Compass
extends Control
## A thin strip at the top of a player's own screen that says which way they look: letters, and small marks for the job, home, the
## raft when they are off it, and the town. It comes when it helps and goes when it doesn't.

const WIDE := 620.0
const SPAN := 2.5 ## radians from one end to the other
const HIGH := 62.0
const LETTERS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
const STAYS := 4.0 ## seconds it stays once it is not needed any more

var needed := 0.0 ## seconds left to show it
var shows := 0.0 ## how much of it you see, 0 to 1

var _yaw := 0.0
var _until_look := 0.0
var _marks: Array[Dictionary] = [] # {"what", "at": Vector3, "far"}
var _pulse := 0.0
var _clock := 0.0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


## Which way a point lies from another, in radians round from north. North is -z.
static func bearing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, -(to.z - from.z))


func _ready() -> void:
	_add_chart.call_deferred()
	var jobs := Jobs.of(self)
	if jobs:
		jobs.taken_on.connect(func(_j: Job) -> void: _call())
		jobs.moved_on.connect(func(_j: Job) -> void: _call())


## The whole sea is a page in the log book.
func _add_chart() -> void:
	var book := LogBook.of(player)
	if book:
		var page := ChartPage.new()
		page.name = "ChartPage"
		page.player = player
		book.add_page("Chart", page)


## Something about the job has changed, so look here.
func _call() -> void:
	_pulse = 1.0
	needed = maxf(needed, 8.0)
	_until_look = 0.0


func _process(delta: float) -> void:
	_clock += delta
	_until_look -= delta
	needed -= delta
	_pulse = move_toward(_pulse, 0.0, delta * 0.7)
	if _until_look <= 0.0:
		_until_look = 0.25
		_look()
	var in_way := player.controls.in_list or player.mode == Player.Mode.DOWN or player.builder.active
	shows = move_toward(shows, 1.0 if needed > 0.0 and not in_way else 0.0, delta * 3.0)
	visible = shows > 0.0
	if visible:
		var ahead := -player.camera.global_basis.z
		_yaw = atan2(ahead.x, -ahead.z)
		queue_redraw()


func _look() -> void:
	_marks.clear()
	var here := player.global_position
	var jobs := Jobs.of(self)
	var raft := Drift.of(player).ship if Drift.of(player) else null
	var to: Array[Dictionary] = jobs.marks() if jobs else ([] as Array[Dictionary])
	var job_at: Vector3 = to[0].at if not to.is_empty() else Vector3.INF
	var off := raft != null and player.ship != raft
	var from_raft := Vector2(raft.global_position.x - here.x, raft.global_position.z - here.z).length() if raft else 0.0
	_add(&"home", Vector3(Places.ALL[&"home"].at.x, 0, Places.ALL[&"home"].at.y), 45.0)
	var town := Town.of(self)
	var chart := Chart.of(self)
	if town and (town.seen or player.goals.which == &"voyage" or chart != null and chart.rumour): # and on the way there for the first time
		var berth := jobs.spot(&"OwnBerth" if town.berth else &"Berth").origin if jobs else Vector3.INF # where to tie up, and not the middle of the ship
		_add(&"town", berth if berth.is_finite() else Vector3(Places.ALL[&"town"].at.x, 0, Places.ALL[&"town"].at.y), 30.0)
	if off:
		_add(&"raft", raft.global_position, 12.0)
	for i in range(to.size() - 1, -1, -1): # the mark itself goes on top
		_add(to[i].what, to[i].at, 3.0)
	var steering := player.holding_on is Tiller or player.hands.holding == &"paddle"
	var sailing := raft != null and not off and raft.speed() > 0.7
	if steering or sailing or (off and from_raft > 25.0 and player.mode == Player.Mode.SWIM) or (job_at.is_finite() and (raft == null or here.distance_to(job_at) > 6.0)):
		needed = maxf(needed, STAYS)


func _add(what: StringName, at: Vector3, nearer: float) -> void:
	var far := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
	if far > nearer:
		_marks.append({"what": what, "at": at, "far": far})


func _draw() -> void:
	var s := minf(1.0, minf(size.x / 960.0, 1.0))
	var top := 22.0
	if hud.is_narrow():
		top = 124.0 # under what to do next
	var mid := Vector2(size.x * 0.5, top)
	draw_set_transform(mid, 0.0, Vector2(s, s))
	var half := WIDE * 0.5
	for i in 25: # it fades towards its ends
		var a := (i / 24.0 - 0.5) * WIDE
		var b := ((i + 1) / 24.0 - 0.5) * WIDE
		var dim := 1.0 - pow(absf(a) / half, 3.0)
		if i < 24:
			draw_line(Vector2(a, 30), Vector2(b, 30), Color(Letters.INK, 0.75 * dim * shows), 7.0)
			draw_line(Vector2(a, 30), Vector2(b, 30), Color(Letters.PAPER, 0.85 * dim * shows), 2.2)
	for degrees in range(0, 360, 15):
		var x := wrapf(deg_to_rad(degrees) - _yaw, -PI, PI) / SPAN * WIDE
		if absf(x) > half:
			continue
		var dim := (1.0 - pow(absf(x) / half, 3.0)) * shows
		if LETTERS.has(degrees):
			var major := degrees % 90 == 0
			Letters.write(self, LETTERS[degrees], Vector2(x, -7.0 if major else -2.0), 30 if major else 21, Color(Letters.PAPER, dim), 7, Letters.MIDDLE)
		else:
			draw_line(Vector2(x, 24), Vector2(x, 30), Color(Letters.PAPER, 0.8 * dim), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 40), Vector2(6, 40), Vector2(0, 32)]), Color(Letters.PAPER, shows))
	for m in _marks:
		var turn := wrapf(bearing(player.global_position, m.at) - _yaw, -PI, PI)
		var x := clampf(turn / SPAN * WIDE, -half - 14.0, half + 14.0)
		var beyond := absf(turn) > SPAN * 0.5
		_mark(m.what, Vector2(x, 30), m.far, beyond, signf(turn))


func _mark(what: StringName, at: Vector2, far: float, beyond: bool, side: float) -> void:
	var a := shows * (0.75 if beyond else 1.0)
	var ink := Color(Letters.INK, a)
	match what:
		&"job":
			var big := 11.0 + 4.0 * _pulse * absf(sin(_clock * 7.0))
			draw_colored_polygon(_diamond(at, big + 3.5), ink)
			draw_colored_polygon(_diamond(at, big), Color(Letters.GOLD, a))
			if beyond:
				var tip := at + Vector2(side * (big + 13.0), 0)
				draw_colored_polygon(PackedVector2Array([tip, tip - Vector2(side * 9.0, 7), tip - Vector2(side * 9.0, -7)]), Color(Letters.GOLD, a))
			Letters.write(self, "%d m" % (int(far) if far < 100.0 else roundi(far / 10.0) * 10), at + Vector2(0, 16), 24, Color(Letters.GOLD, a), 7, Letters.MIDDLE)
		&"other": # somebody else it could go to
			draw_colored_polygon(_diamond(at, 12.0), ink)
			draw_colored_polygon(_diamond(at, 8.5), Color(Letters.PAPER, a))
		&"offer": # a coin
			draw_circle(at, 13.5, ink)
			draw_circle(at, 10.5, Color(Letters.PAPER, a))
			Letters.write(self, "$", at + Vector2(0, -15), 24, ink, 0, Letters.MIDDLE)
			Letters.write(self, "%d m" % (int(far) if far < 100.0 else roundi(far / 10.0) * 10), at + Vector2(0, 16), 20, Color(Letters.PAPER, a), 7, Letters.MIDDLE)
		&"home": # a little house
			_shape(at, [Vector2(-8, 7), Vector2(-8, -1), Vector2(0, -9), Vector2(8, -1), Vector2(8, 7)], Color(Letters.PAPER, a), ink)
		&"raft": # a sail on a hull
			_shape(at, [Vector2(-9, 5), Vector2(9, 5), Vector2(6, 9), Vector2(-6, 9)], Color(0.45, 0.80, 0.86, a), ink)
			_shape(at, [Vector2(-1, 3), Vector2(-1, -10), Vector2(8, 3)], Color(0.45, 0.80, 0.86, a), ink)
		&"town": # a crane
			_shape(at, [Vector2(-9, 8), Vector2(-9, 0), Vector2(-3, 0), Vector2(-3, -9), Vector2(9, -9), Vector2(9, -5), Vector2(1, -5), Vector2(1, 0), Vector2(9, 0), Vector2(9, 8)], Color(0.95, 0.62, 0.45, a), ink)


static func _diamond(at: Vector2, big: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -big), at + Vector2(big, 0), at + Vector2(0, big), at + Vector2(-big, 0)])


func _shape(at: Vector2, points: Array, colour: Color, ink: Color) -> void:
	var out: PackedVector2Array = []
	for p: Vector2 in points:
		out.append(at + p)
	var shut := out.duplicate()
	shut.append(out[0])
	draw_polyline(shut, ink, 5.0, true)
	draw_colored_polygon(out, colour)
