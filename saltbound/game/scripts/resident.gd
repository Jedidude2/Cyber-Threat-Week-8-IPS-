class_name Resident
extends AnimatableBody3D
## One person of the town: where they stand, what they do there, who they look at, and what happens when you press the button.
## residents.gd looks after all of them and calls tick() as often as they are worth: every frame close by, and hardly ever
## when nobody sees them.
##
##   say_to(who, "Mind the plank", 4.0)     on that person's own screen, or on the page they are talking on
##   is_here()                              Cutter is only there after dark

const ROOM := 0.58 ## metres. Nearer than this you are pushed gently round them
const WALK := 1.15 ## metres a second
const TURNS := 3.2 ## radians a second
const NOTICE := 5.5 ## metres from which they look up as you pass
const GREET := 3.4 ## and from which they may say a word
const ASIDE := 0.5 ## metres they step aside for one of the crew

@export var who_is := &"nan"
@export var title := "Nan Odell"
@export var figure: Folk
@export var stall: Stall ## if they buy and sell
@export var at: PackedStringArray = PackedStringArray(["", ""]) ## for the crowd: the names of their spots by day and by night
@export var can_do: Array[StringName] = [&"stand"] ## and the sorts of spot that suit them, if those are not there
@export var words: PackedStringArray = PackedStringArray() ## for the crowd: what they say. The last one is for somebody nobody deals with
@export var is_guest := false ## somebody who was rescued and stayed
@export var asleep_there := false ## they don't look up
@export var sits_with := &"" ## whose table they are at
@export var is_watch := false ## walks the pontoon at night, with a lamp

var folk: Residents
var does := &"stand"
var day_spot: Marker3D = null
var night_spot: Marker3D = null
var beat_to: Marker3D = null ## the watch walks from their spot to this one and back
var shift := Transform3D.IDENTITY ## where they are, seen from the spot
var wait := 0.0 ## seconds until they are looked after again
var late := 0.0 ## seconds they have wanted to be somewhere else
var near := INF ## metres to the nearest of the crew
var nearest: Player = null

var _here := false
var _at_night := false
var _placed := false
var _waited := 0.0 # how long they were told to wait last time
var _until_feel := 0.0 # seconds until the way ahead of them is felt out
var _home := Transform3D.IDENTITY
var _turn := 0.0
var _until_word := 6.0
var _next_word := 0
var _lives_here := false # a guest who has moved in
var _way: PackedVector3Array = [] # the points they walk along, there and back
var _along := 0.0 # metres of it that are behind them
var _long := 0.0
var _forth := 1.0
var _rests := 0.0
var _leaving := false # on the way to where they are at this hour, and not on their beat
var _aside := Vector3.ZERO # how far they have stepped off the line they walk
var _held_up := 0.0 # seconds somebody has stood in front of them
var _talkers: Array[Player] = [] # who has a page open with them


func _ready() -> void:
	collision_layer = 8 # you can talk to them, but nobody is ever a wall. See _make_room
	collision_mask = 0
	sync_to_physics = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_until_word = randf_range(2.0, 14.0)
	_be_here(false)


func is_here() -> bool:
	return _here


func over_the_head() -> Vector3:
	var f := figure.face()
	return Vector3(f.x, f.y + 0.36, f.z)


func is_busy() -> bool:
	_talkers = _talkers.filter(func(who: Player) -> bool: return is_instance_valid(who) and TalkPage.with(who, self) != null)
	return not _talkers.is_empty()


# ---------------------------------------------------------------- where they go

func _spot(night: bool) -> Marker3D:
	return night_spot if night else day_spot


## Where they want to be at this hour, or INF if they are at home.
func where_to(night: bool) -> Vector3:
	var s := _spot(night)
	return s.global_position if s else Vector3.INF


## Is it time to be somewhere else?
func is_late(night: bool) -> bool:
	return _placed and night != _at_night


## They set off on foot, because somebody might see them. False if there is no way there.
func walk_to_work(night: bool) -> bool:
	if _leaving or is_guest or folk.place == null or not folk.place.has_method(&"path"):
		return _leaving
	var to := _spot(night)
	if to == null: # home is up in the Stacks
		to = folk.home_mark
	if to == null or folk.home_mark == null:
		return false
	if not _here: # and that is where they come from
		global_position = folk.home_mark.global_position
		figure.put_things(to.global_transform.orthonormalized() * shift, false)
		_be_here(true)
	_way = folk.place.call(&"path", global_position, (to.global_transform * shift).origin if _spot(night) else to.global_position)
	_way.insert(0, global_position)
	_measure()
	_leaving = _long > 0.5 and _long < 260.0
	_forth = 1.0
	_along = 0.0
	_rests = randf_range(0.0, 4.0)
	return _leaving


func go_to_work(night: bool) -> void:
	late = 0.0
	_leaving = false
	_placed = true
	_at_night = night
	var s := _spot(night)
	_be_here(s != null and (not is_guest or _lives_here))
	if s == null:
		return
	if s.has_meta(&"does"):
		does = StringName(str(s.get_meta(&"does")))
	_home = s.global_transform.orthonormalized() * shift
	_turn = _home.basis.get_euler().y
	global_transform = Transform3D(Basis(Vector3.UP, _turn), _home.origin)
	_way.clear()
	_long = 0.0
	_aside = Vector3.ZERO
	wait = 0.0
	_until_feel = 0.6
	var left: bool = night and day_spot and figure.moves_for.get(&"leaves_things", false)
	figure.put_things(day_spot.global_transform.orthonormalized() * shift if left else _home, left)
	figure.begin(does, night)
	figure.walk(0.0)


func _be_here(yes: bool) -> void:
	_here = yes
	visible = yes
	collision_layer = 8 if yes else 0


## Somebody who was pulled out of the sea, or nobody yet.
func move_in(look: Dictionary) -> void:
	_lives_here = not look.is_empty()
	if _lives_here:
		title = str(look.get("name", title))
		figure.wear(look)
	if _placed:
		_be_here(_lives_here and _spot(_at_night) != null)


func wake(on: bool) -> void:
	wait = 0.0
	if not on:
		near = INF
		figure.rest()


# ---------------------------------------------------------------- looked after

## residents.gd calls this when their turn has come.
func tick() -> void:
	var delta := clampf(_waited - wait, 0.0, 0.5)
	if not _here:
		_sleep_for(0.6)
		return
	_find_nearest()
	var seen := near < 9.0 or _is_in_view()
	_until_word -= delta
	if _leaving or is_watch or does == &"carry" or _until_feel > 0.0:
		_walk_about(delta)
	_mind_people(delta)
	if near < ROOM:
		_make_room(delta)
	figure.think(delta, near, seen)
	_sleep_for(0.45 if not seen else (0.0 if near < 11.0 else (0.045 if near < 18.0 else (0.12 if near < 45.0 else 0.25))))


## You slip round them as you would in a crowd. It is a push and not a wall, so nobody can block a stair or a door.
func _make_room(delta: float) -> void:
	for who in folk.world.players:
		var d := who.global_position - global_position
		var far := Vector2(d.x, d.z).length()
		if far > ROOM or absf(d.y) > 1.4 or who.velocity.length_squared() < 0.01:
			continue
		var side := Vector3(d.x, 0.0, d.z) / far if far > 0.05 else who.global_basis.x
		who.move_and_collide(side * minf((ROOM - far) * 7.0, 2.0) * delta)


func _sleep_for(seconds: float) -> void:
	_waited = seconds
	wait = seconds


func _find_nearest() -> void:
	near = INF
	for who in folk.world.players:
		var d := who.global_position.distance_to(global_position)
		if d < near:
			near = d
			nearest = who


func _is_in_view() -> bool:
	var middle := global_position + Vector3.UP
	for who in folk.world.players:
		var way := middle - who.camera.global_position
		if way.dot(-who.camera.global_basis.z) > way.length() * 0.35: # well outside the edges of the picture as well
			return true
	return false


## They look up as you come by, turn to you when you talk to them, and may say a word.
func _mind_people(delta: float) -> void:
	var at: Variant = null
	var turn_to := _home.basis.get_euler().y
	if is_busy():
		var who := _talkers[-1]
		at = who.camera.global_position
		if figure.may_turn():
			var d := who.global_position - global_position
			turn_to = atan2(-d.x, -d.z)
	elif near < NOTICE and nearest and not asleep_there:
		at = nearest.camera.global_position
		if near < GREET and _until_word <= 0.0 and not words.is_empty() and folk.may_speak(nearest):
			_until_word = randf_range(45.0, 100.0)
			say_to(nearest, a_word(Town.of(self).is_banned()))
	figure.look_at_spot(at)
	if _long <= 0.0 or is_busy():
		_turn = rotate_toward(_turn, turn_to, TURNS * delta)
		if absf(angle_difference(rotation.y, _turn)) > 0.002:
			global_rotation = Vector3(0.0, _turn, 0.0)


## To the other end of their beat and back, with a rest at each end, or to where they want to be now.
func _walk_about(delta: float) -> void:
	if _until_feel > 0.0:
		_until_feel -= maxf(delta, 0.05)
		if _until_feel <= 0.0:
			_find_a_beat()
		return
	if _long <= 0.0:
		return
	_rests -= delta
	_held_up = _held_up + delta if _somebody_ahead() else 0.0
	if is_busy() or _rests > 0.0 or (_held_up > 0.0 and _held_up < 2.0): # after that they squeeze past
		figure.walk(0.0)
		return
	_along += _forth * WALK * delta
	if _along >= _long and _leaving:
		go_to_work(Weather.is_night())
		return
	if _along >= _long or _along <= 0.0:
		_along = clampf(_along, 0.0, _long)
		_forth = -1.0 if _along > 0.0 else 1.0
		_rests = randf_range(3.0, 9.0)
	var left := _along
	var i := 0
	while i < _way.size() - 2 and left > _way[i].distance_to(_way[i + 1]):
		left -= _way[i].distance_to(_way[i + 1])
		i += 1
	var part := _way[i + 1] - _way[i]
	var way := part * _forth * Vector3(1, 0, 1)
	if way.length() > 0.01:
		_turn = rotate_toward(_turn, atan2(-way.x, -way.z), TURNS * delta)
	_aside = _aside.move_toward(_room_for_others(part), 0.9 * delta)
	global_transform = Transform3D(Basis(Vector3.UP, _turn), _way[i] + part * clampf(left / maxf(part.length(), 0.001), 0.0, 1.0) + _aside)
	figure.walk(WALK)


## A step to the side for one of the crew who comes along the same way, to the side away from them, if there is anything to stand on.
func _room_for_others(part: Vector3) -> Vector3:
	if near > 2.8 or nearest == null or absf(nearest.global_position.y - global_position.y) > 1.6:
		return Vector3.ZERO
	var right := (part * Vector3(1, 0, 1)).cross(Vector3.UP).normalized()
	var side := -1.0 if (nearest.global_position - global_position).dot(right) > 0.0 else 1.0
	var from := global_position + Vector3.UP * 1.0
	for way: float in [side, -side]:
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + right * way * (ASIDE + 0.25), 1, [get_rid()])).is_empty():
			return right * way * ASIDE
	return Vector3.ZERO


func _measure() -> void:
	_long = 0.0
	for i in _way.size() - 1:
		_long += _way[i].distance_to(_way[i + 1])


## Is one of the crew right in front of them?
func _somebody_ahead() -> bool:
	if near > 1.3 or nearest == null:
		return false
	var off := nearest.global_position - global_position
	return off.dot(-global_basis.z) > 0.0 and absf(off.dot(global_basis.x)) < 0.4


## The watch has a round to walk. Whoever carries things goes as far as there are boards with nothing on them. Whoever leans looks for
## something to lean on.
func _find_a_beat() -> void:
	if is_watch and beat_to:
		if folk.place.has_method(&"path"):
			_way = folk.place.call(&"path", _home.origin, beat_to.global_position)
			_way.insert(0, _home.origin)
		else:
			_way = [_home.origin, beat_to.global_position]
		_measure()
	elif does == &"carry":
		var far := _feel_ahead()
		if far > 0.0:
			_way = [_home.origin, _home.origin - _home.basis.z * far]
			_measure()
	elif does == &"lean":
		if _hits(1.0, 0.85, -1.0): # a rail or a counter in front
			return
		if _hits(1.1, 0.95, 1.0): # a wall behind
			figure.settle(&"wall")
		elif figure.moves_for.get(&"lean") == &"rail":
			figure.settle(&"cross")


func _hits(up: float, far: float, way: float) -> bool:
	var from := _home.origin + Vector3.UP * up
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _home.basis.z * way * far, 1, [get_rid()])).is_empty()


## How far they can walk ahead on level boards with nothing in the way.
func _feel_ahead() -> float:
	var space := get_world_3d().direct_space_state
	var dir := -_home.basis.z
	var most := 9.0
	var far := 0.0
	while far < most:
		var next := minf(far + 0.5, most)
		var from := _home.origin + dir * far
		var to := _home.origin + dir * next
		for up: float in [0.45, 1.3]:
			for side: float in [-0.32, 0.32]:
				var off := dir.cross(Vector3.UP) * side + Vector3.UP * up
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, to + off + dir * 0.35, 1 | 2, [get_rid()])).is_empty():
					return far if far > 2.5 else 0.0
		var floor_at := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.5, to + Vector3.DOWN * 0.3, 1, [get_rid()]))
		if floor_at.is_empty() or absf((floor_at.position as Vector3).y - _home.origin.y) > 0.12:
			return far - 0.5 if far > 3.0 else 0.0
		far = next
	return far


# ---------------------------------------------------------------- talking

func prompt(_who: Player) -> String:
	return "Talk to %s" % title if Residents.WHO.has(who_is) else "Say hello to %s" % title


func usable(_who: Player) -> bool:
	return _here


func use(who: Player) -> void:
	folk.talk(self, who)


func began_to_talk(who: Player) -> void:
	if not _talkers.has(who):
		_talkers.append(who)
	wait = 0.0


## One of the few things that somebody in the crowd says, each in its turn.
func a_word(banned := false) -> String:
	if words.is_empty():
		return "Morning." if Weather.hour < 12.0 else "Afternoon."
	if banned or words.size() == 1:
		return words[-1]
	_next_word = (_next_word + 1) % (words.size() - 1)
	return words[_next_word]


func say_to(who: Player, line: String, seconds := 0.0) -> void:
	if line == "":
		return
	var long := seconds if seconds > 0.0 else clampf(2.2 + line.length() * 0.055, 3.0, 9.0)
	figure.talk(minf(long * 0.7, line.length() * 0.05 + 0.6))
	var page := TalkPage.with(who, self)
	if page:
		page.hear([line])
		return
	var card := SpeechCard.of(who)
	if card:
		card.show_line(title, line, long)


## Did something go through them, or close by?
func hit_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if not _here:
		return false
	var tall := figure.tall
	var two := Geometry3D.get_closest_points_between_segments(from, to, global_position + Vector3.UP * 0.25, global_position + Vector3.UP * (tall - 0.15))
	return two[0].distance_to(two[1]) < radius + 0.26
