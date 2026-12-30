class_name RivalBoat
extends AdriftBoat
## The raiders' launch, with two people in it and an engine you hear long before you see it. It finds its own way over deep water,
## so it can't follow a raft into the shallows. twist_rivals.gd tells it where to go and what to say.
##   go_to(where, keep)   go there and stop this far off. Call it again whenever the place moves
##   ask(price)           now you can pay them, or look them in the eye until they lose their nerve
##   go_away()            back to where they came from

signal paid(who: Player)
signal scared(who: Player)

const FAST := 5.0 ## metres a second
const EASY_NOW := 2.4 ## near the end of the way
const GRIP := 2.6 ## how hard it pulls away and stops
const EYES := 13.0 ## metres that a stare works over
const NERVE := 5.0 ## seconds that one person has to look at them. Two are quicker, and a spear helps
const HAIL := 11.0 ## metres that you can hand something across

var goal := Vector2.INF
var keep := 5.0
var goal_moves := Vector2.ZERO ## how fast the place they go to is moving itself
var asking := false
var price := 0
var nerve := 0.0 ## 0 is brave. At NERVE they go
var stuck := 0.0 ## seconds that they could not get any nearer
var chart: SeaChart

var _route: PackedVector2Array = []
var _until_plan := 0.0
var _away := false
var _looker: Player = null
var _half := false
var _engine: AudioStreamPlayer3D
var _said_at := -99.0

@onready var front: Body = $Front
@onready var driver: Body = $Driver
@onready var wake: MeshInstance3D = $Wake


func _ready() -> void:
	super()
	tight = true
	anchored = false
	add_to_group(&"hailable")
	for i in 2:
		var one: Body = [front, driver][i]
		one.wear(Raid.LOOKS[i])
		one.dress(Raid.WORN[1 - i])
		one.act = &"sit"
	front.hold(&"spear")
	_engine = WorldSounds.loop(&"outboard", self, 2.0, 10.0, 260.0)


func _is_far() -> bool:
	return false


# ---------------------------------------------------------------- what they are told

func go_to(where: Vector2, how_near := 5.0, moves := Vector2.ZERO) -> void:
	if _away:
		return
	if goal.distance_to(where) > 9.0 or not goal.is_finite():
		_until_plan = 0.0
	goal = where
	keep = how_near
	goal_moves = moves


func ask(how_much: int) -> void:
	asking = true
	price = how_much


func go_away() -> void:
	if _away:
		return
	_away = true
	asking = false
	front.act = &"sit"
	var at := Vector2(global_position.x, global_position.z)
	var out := _away_from()
	var best := at + out * 420.0
	var least := INF
	for i in 14:
		var way := out.rotated((i / 2 + i % 2) * 0.28 * (1.0 if i % 2 else -1.0))
		var to := at + way * 420.0
		var cost := i * 0.06 + (1.0 - chart.open_line(at + way * 12.0, to)) * 3.0 if chart else 0.0
		if cost < least:
			least = cost
			best = to
	goal = best
	keep = 0.0
	goal_moves = Vector2.ZERO
	_until_plan = 0.0


func is_going() -> bool:
	return _away


## Away from the nearest of the crew.
func _away_from() -> Vector2:
	var who := nearest()
	var at := Vector2(global_position.x, global_position.z)
	if who == null:
		return Vector2.RIGHT
	var out := at - Vector2(who.global_position.x, who.global_position.z)
	return out.normalized() if out.length() > 0.5 else Vector2.RIGHT


func nearest() -> Player:
	var best: Player = null
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if best == null or who.global_position.distance_squared_to(global_position) < best.global_position.distance_squared_to(global_position):
			best = who
	return best


## Everybody near enough hears it. "gap" keeps them from saying two things at once.
func say(line: String, seconds := 4.5, within := 34.0) -> void:
	_said_at = _clock
	front.also = &"wave"
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.global_position.distance_to(global_position) < within:
			var card := SpeechCard.of(who)
			if card:
				card.show_line("Raider", line, seconds)


# ---------------------------------------------------------------- hands on

func can_hail(who: Player) -> bool:
	if not asking or _away:
		return false
	var to := front.global_position + Vector3.UP * 1.0 - who.camera.global_position
	return to.length() < HAIL and (-who.camera.global_basis.z).dot(to.normalized()) > 0.94


func usable(who: Player) -> bool:
	return can_hail(who)


func prompt(who: Player) -> String:
	if not asking or _away:
		return ""
	return "Pay them $%d     or keep looking at them" % price if Crew.of(self).money >= price else "You don't have the $%d. Keep looking at them" % price if who else ""


func use(who: Player) -> void:
	if not asking or _away:
		return
	if not Crew.of(self).spend(price):
		who.sounds.play("cant", -18.0)
		return
	WorldSounds.play_at(&"coins", global_position + Vector3.UP, -6.0)
	Feel.play(who, &"latch", 0.6)
	paid.emit(who)


# ---------------------------------------------------------------- every step

func _physics_process(delta: float) -> void:
	if not going_down:
		_steer(delta)
		_lose_their_nerve(delta)
	super(delta)


func _steer(delta: float) -> void:
	var at := _spot
	var ahead := Vector2(-sin(_yaw), -cos(_yaw))
	var want := Vector2.ZERO
	var turn := 0.0
	if goal.is_finite():
		_until_plan -= delta
		if _until_plan <= 0.0:
			_until_plan = 1.5
			_find_way()
		while _route.size() > 1 and at.distance_to(_route[0]) < 6.0:
			_route.remove_at(0)
		var aim := _route[0] if not _route.is_empty() else goal
		var left := at.distance_to(goal)
		if left > keep + 1.0:
			turn = angle_difference(_yaw, atan2(-(aim - at).x, -(aim - at).y))
			var go := lerpf(EASY_NOW, FAST, smoothstep(keep + 8.0, keep + 34.0, left))
			go *= clampf(1.2 - absf(turn) * 0.75, 0.12, 1.0) * smoothstep(0.0, 5.0, left - keep)
			want = ahead * go + goal_moves
		else: # beside you, side on
			want = goal_moves
			var side := Vector2(goal - at).normalized()
			var across := atan2(-side.y, side.x)
			turn = angle_difference(_yaw, across)
			if absf(turn) > PI / 2.0:
				turn = angle_difference(_yaw, across + PI)
			turn *= 0.4
	velocity = velocity.move_toward(want, GRIP * delta)
	spin = move_toward(spin, clampf(turn * 1.5, -1.1, 1.1), 2.4 * delta)
	var fast := velocity.length() / FAST
	rest_lean = rest_lean.lerp(Vector2(-spin * 0.12 * fast, -0.10 * fast), 1.0 - exp(-2.0 * delta))
	if _engine:
		_engine.pitch_scale = lerpf(0.62, 1.25, clampf(fast, 0.0, 1.0))
	stuck = stuck + delta if goal.is_finite() and not _away and at.distance_to(goal) > keep + 3.4 and _at_the_end() else 0.0


## Is this as near as they can get, because the rest is too shallow for them?
func _at_the_end() -> bool:
	return chart != null and _route.size() <= 1 and (_route.is_empty() or _spot.distance_to(_route[0]) < 9.0)


func _find_way() -> void:
	var end := goal
	if chart == null or not chart.done:
		_route = PackedVector2Array([goal])
		return
	if chart.open_line(_spot, goal) > 0.999:
		_route = PackedVector2Array([goal])
		return
	var way := chart.way(_spot, end)
	if way.size() > 1 and not chart.is_open(goal): # only as far as it is deep
		while way.size() > 1 and not chart.is_open(way[way.size() - 1]):
			way.remove_at(way.size() - 1)
	var thin := PackedVector2Array()
	for i in range(0, way.size(), 3):
		thin.append(way[i])
	if way.size() > 0:
		thin.append(way[way.size() - 1])
	if thin.size() > 1:
		thin.remove_at(0) # that is where they are
	_route = thin


## A motor does not care much about the water, and the keel does the rest.
func _be_held_back(_kilos: float, _turning: float, _delta: float) -> void:
	pass


func _lose_their_nerve(delta: float) -> void:
	if not asking or _away:
		return
	var much := 0.0
	var face_at := front.global_position + Vector3.UP * 1.0
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.controls.asleep:
			continue
		var to := face_at - who.camera.global_position
		if to.length() > EYES or (-who.camera.global_basis.z).dot(to.normalized()) < 0.955:
			continue
		var armed: bool = who.hands.holding in [&"spear", &"spear_gun", &"axe"]
		much += 1.0 if not armed else (2.4 if who.controls.held(&"aim") else 1.5)
		_looker = who
		who.hint("Keep looking at them")
	nerve = maxf(nerve + (much if much > 0.0 else -0.5) * delta, 0.0)
	if nerve > NERVE * 0.45 and not _half:
		_half = true
		say(["What are you looking at?", "Stop that. Stop looking.", "Why isn't he blinking?"].pick_random())
	if nerve >= NERVE:
		scared.emit(_looker)


func _process(_delta: float) -> void:
	var who := nearest()
	var talks := _clock - _said_at < 3.0
	front.also = &"wave" if talks and _clock - _said_at < 1.6 else &""
	front.act = &"stand" if asking and not _away else &"sit"
	for one: Body in [front, driver]:
		one.look_at_spot(who.camera.global_position if who and who.global_position.distance_to(global_position) < 45.0 else null)
	if front.act == &"stand" and who: # up at the bow, turned to you
		var to := to_local(who.global_position) - front.position
		front.rotation.y = lerp_angle(front.rotation.y, atan2(-to.x, -to.z), 0.08)
	else:
		front.rotation.y = lerp_angle(front.rotation.y, 0.0, 0.08)
	var foam := wake.material_override as ShaderMaterial
	foam.set_shader_parameter(&"amount", clampf(velocity.length() / FAST, 0.0, 1.0))
