class_name PayDay
extends Control
## The moment after a job is paid, on each player's own screen: coins, the sum in big figures, what the town got out of it, and
## what there is to do next. It lasts about three seconds, takes no buttons and nothing stops for it.

const LASTS := 3.6
const COINS := 16
const FALLS := 1500.0
const GREW: Dictionary[StringName, String] = {
	&"smokehouse": "Nan has a smokehouse now", &"fish_tubs": "There are tubs of live fish on the dock", &"scrap_arch": "Your scrap is an arch now. Walk under it",
	&"bell_post": "The dock has a bell", &"tea_stall": "There is a tea stall on the dock", &"parcel_shelf": "Parcels have a shelf of their own",
	&"new_home": "Somebody has moved into the Stacks", &"washing_lines": "Washing hangs across the Stacks", &"jaw_gate": "The jaw hangs over the gate",
	&"crane_lights": "The crane has lights", &"water_wheel": "A water wheel turns under the town", &"boat_cafe": "The boat you towed is a cafe now",
	&"night_watch": "There is another lamp on the dock at night", &"wall_chart": "Pip has painted your sea on a wall",
	&"garden_1": "The Garden has a tomato", &"garden_2": "The Garden has beans", &"garden_3": "The Garden has a third bed", &"garden_4": "The Garden goes from end to end",
	&"stack_lights_1": "More lights in the Stacks", &"stack_lights_2": "More lights in the Stacks", &"stack_lights_3": "The Stacks are bright from end to end",
	&"bunting": "There are flags across the dock. Nobody will say who",
}

var pay := 0
var said := 0 ## what the note promised
var lines: Array[String] = []

var _age := INF
var _coins: Array[Dictionary] = []
var _grew := &""
var _door := &""
var _ticked := 0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


func _ready() -> void:
	hide()
	var jobs := Jobs.of(self)
	var town := Town.of(self)
	if jobs:
		jobs.finished.connect(_on_paid)
	if town: # these come just before the job says that it is finished
		town.grew.connect(func(what: StringName) -> void: _grew = what)
		town.opened.connect(func(door: StringName) -> void: _door = door)


func is_on() -> bool:
	return _age < LASTS


func _on_paid(job: Job, sum: int) -> void:
	lines.clear()
	if _grew != &"" and GREW.has(_grew):
		lines.append(GREW[_grew])
	if _door == &"bridge":
		lines.append("Ines Marrow will see you now, up on the bridge")
	elif _door == &"berth":
		lines.append("You have a berth of your own")
	_grew = &""
	_door = &""
	var jobs := Jobs.of(self)
	if not jobs.desk.is_empty() and Town.of(self).bridge_is_open():
		lines.append("On Marrow's desk: %s, $%d" % [jobs.desk.title, int(jobs.desk.pays)])
	elif not jobs.offers.is_empty():
		var best := jobs.offers[0]
		for one in jobs.offers:
			if int(one.pays) > int(best.pays):
				best = one
		lines.append("Still on the board: %s, $%d" % [best.title, int(best.pays)])
	else:
		lines.append("New notes go up in the morning")
	if sum <= 0:
		return
	pay = sum
	said = int(job.offer.get("pays", sum))
	_age = 0.0
	_ticked = 0
	_coins.clear()
	for i in COINS:
		_coins.append({"at": Vector2(randf_range(-70, 70), randf_range(-10, 30)), "by": Vector2(randf_range(-420, 420), randf_range(-760, -300)), "turn": randf() * TAU, "fast": randf_range(9.0, 17.0), "wait": randf() * 0.25})
	player.sounds.play("coins", -9.0, 0.04)
	player.controls.rumble(0.15, 0.35, 0.12)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if _age >= LASTS:
		hide()
		return
	for c in _coins:
		if _age > c.wait:
			c.by += Vector2(0, FALLS) * delta
			c.at += c.by * delta
			c.turn += c.fast * delta
	queue_redraw()


func _draw() -> void:
	var s := minf(1.0, minf(size.x / 940.0, size.y / 620.0))
	var mid := Vector2(size.x * 0.5, 292.0)
	if hud.is_narrow():
		mid.y = 330.0
	elif hud.is_low(): # somebody they talk to has the right half
		mid = Vector2(size.x * 0.22, 190.0)
	var out := clampf((LASTS - _age) / 0.45, 0.0, 1.0)
	var pop := 1.0 + 0.55 * exp(-_age * 9.0) * cos(_age * 26.0)
	for c in _coins:
		if _age > c.wait and c.at.y < 420.0:
			var thin := absf(cos(c.turn))
			draw_set_transform(mid + c.at * s, 0.25 * sin(c.turn * 0.5), Vector2(maxf(thin, 0.12), 1.0) * s)
			var dim := out * clampf((420.0 - c.at.y) / 120.0, 0.0, 1.0)
			draw_circle(Vector2.ZERO, 19.0, Color(Letters.INK, dim), true, -1.0, true)
			draw_circle(Vector2.ZERO, 15.0, Color(Letters.GOLD.lerp(Color.WHITE, 0.35 * thin), dim), true, -1.0, true)
			draw_arc(Vector2.ZERO, 9.5, 0.0, TAU, 16, Color(0.72, 0.42, 0.06, dim), 2.4, true)
	draw_set_transform(mid, 0.0, Vector2(s, s) * pop)
	var now := roundi(pay * clampf(_age / 0.7, 0.0, 1.0))
	var words := "$%d" % now
	Letters.write(self, words, Vector2(0, -64), 112, Color(Letters.GOLD, out), 22, Letters.MIDDLE, true)
	draw_set_transform(mid, 0.0, Vector2(s, s))
	var y := 60.0
	if pay < said - 3:
		Letters.write(self, "of $%d" % said, Vector2(0, y + 4.0), 30, Color(Letters.PAPER, out), 9, Letters.MIDDLE)
		y += 42.0
	for i in lines.size():
		var up := clampf((_age - 0.55 - i * 0.28) / 0.25, 0.0, 1.0)
		if up > 0.0:
			var big := Letters.fitting(lines[i], 36 if i < lines.size() - 1 or lines.size() == 1 else 30, 900.0)
			Letters.write(self, lines[i], Vector2(0, y + 14.0 * (1.0 - up)), big, Color(Letters.PAPER, up * out), 10, Letters.MIDDLE)
		y += 42.0
