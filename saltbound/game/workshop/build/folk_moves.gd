extends Body
## Works out how the people of Container Town move, once, while the game is being built. It is the same body that players have, bent
## the same way, but what comes out is a short round of keys for each thing they do, and playing that back costs next to nothing.
## One library for each of the two bodies: scenes/people/folk_moves_a.res and _b.res, see scripts/folk.gd.

const EVERY := 1.0 / 12.0 ## seconds between keys
## Each thing they do, and how many seconds one round of it takes. Walking is one stride of each foot.
const LONG := {"idle": 9.0, "hips": 9.0, "cross": 9.0, "behind": 9.0, "think": 8.0, "talk": 4.0, "talk_left": 4.0, "talk_more": 5.0, "wave": 1.6, "stir": 3.6, "hammer": 1.5, "draw": 6.0, "rub": 5.0, "sell": 7.0,
	"sweep": 2.8, "carry": 5.0, "carry_walk": 1.0, "walk": 1.0, "lamp": 7.0, "lamp_walk": 1.0, "fish": 7.0, "cards": 8.0, "sleep": 5.0, "rail": 9.0, "wall": 9.0, "mend": 3.0, "wash": 6.0,
	"dig": 3.0, "drink": 9.0, "shop": 8.0}
const WALKS: Array[String] = ["carry_walk", "walk", "lamp_walk"]
const PACE := 1.15
const HANDS: Array[StringName] = [&"hold_1", &"thick", &"fist", &"cradle", &"open", &"rest", &"pinch"]

var long := 1.0
var t := 0.0
var hips := Vector3.ZERO # how far they are from where they rest
var hips_turn := Vector3.ZERO
var over := 0.0 # bent forward
var side := 0.0 # and to the right
var twist := 0.0
var head := Vector3.ZERO # up, round to the left, and tilted
var sits := 0.0
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var hand: Array = [null, null] # [grip, where, does it move with the chest, how much of it]


## Both libraries, for the builder to keep.
static func write_down(b: SceneTree) -> void:
	for build: String in ["a", "b"]:
		var from: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
		var had := {}
		for one: String in ["grips", "fingers", "to_arm", "eyes_at"]:
			had[one] = from.get(one)
		from.set_script(load("res://workshop/build/folk_moves.gd"))
		for one: String in had:
			from.set(one, had[one])
		from.set("look", {"body": StringName(build), "skin": Color.WHITE, "hair": Color.WHITE, "shirt": Color.WHITE, "leather": Color.WHITE, "trousers": Color.WHITE})
		b.root.add_child(from)
		from.call(&"wear", from.get("look"))
		b.keep(from.call(&"record"), "res://scenes/people/folk_moves_%s.res" % build)
		from.queue_free()


func _ready() -> void:
	set_process(false)


func record() -> AnimationLibrary:
	bones.scale = Vector3.ONE
	var lib := AnimationLibrary.new()
	var main: PackedInt32Array = []
	for i in bones.get_bone_count():
		if not _is_finger(bones.get_bone_name(i)):
			main.append(i)
	for what: String in LONG:
		long = LONG[what]
		var clip := Animation.new()
		clip.length = long
		clip.loop_mode = Animation.LOOP_LINEAR
		clip.step = EVERY
		var place := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(place, NodePath("Bones:Hips"))
		var tracks := {}
		for i in main:
			tracks[i] = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(tracks[i], NodePath("Bones:" + bones.get_bone_name(i)))
		var many := maxi(roundi(long / EVERY), 14)
		for k in many + 1: # the last key is the first one again
			t = long * (k % many) / many
			_one(what)
			var at := long * k / many
			clip.position_track_insert_key(place, at, bones.get_bone_pose_position(_at["Hips"]))
			for i in main:
				clip.rotation_track_insert_key(tracks[i], at, bones.get_bone_pose_rotation(i))
		for i: int in main: # what never moves needs one key
			var still := true
			for k in clip.track_get_key_count(tracks[i]):
				still = still and (clip.track_get_key_value(tracks[i], k) as Quaternion).angle_to(clip.track_get_key_value(tracks[i], 0)) < 0.004
			if still:
				while clip.track_get_key_count(tracks[i]) > 1:
					clip.track_remove_key(tracks[i], 1)
		clip.set_meta(&"hands", [hand[0][0] if hand[0] != null else &"rest", hand[1][0] if hand[1] != null else &"rest"])
		lib.add_animation(what, clip)
	var bent := {} # how the fingers are for each way to hold something: for the right hand and the left
	for how in HANDS:
		var both := []
		for s in 2:
			var turns := {}
			for i in fingers.size():
				if _finger[s][i] >= 0:
					turns[bones.get_bone_name(_finger[s][i])] = _turn_of(grips[String(how)][1][i], s)
			both.append(turns)
		bent[how] = both
	lib.set_meta(&"fingers", bent)
	return lib


static func _is_finger(title: String) -> bool:
	for one: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		if title.begins_with(one):
			return true
	return false


# ---------------------------------------------------------------- one moment of it

## Goes round this many times in one round of the move.
func _w(times: int, late := 0.0) -> float:
	return sin(TAU * (times * t / long + late))


## 1 in the middle of this part of the round and 0 outside of it.
func _in(from: float, to: float, soft := 0.05) -> float:
	var k := t / long
	return smoothstep(from - soft, from + soft, k) * (1.0 - smoothstep(to - soft, to + soft, k))


## A stick held upright leans forward by this many degrees more than 90.
func _stick(at: Vector3, tilt: float, turn := 0.0, roll := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(tilt)), at)


func _flat(at: Vector3, way: Vector3, palm: Vector3, s: int) -> Transform3D:
	return Hands.facing(at, way, palm, s == 0)


func _one(what: String) -> void:
	hips = Vector3(0.020 * _w(1), -0.006, 0.0)
	hips_turn = Vector3(0.0, 0.03 * _w(1), 0.030 * _w(1))
	over = 0.03 + 0.008 * _w(3)
	side = -0.018 * _w(1)
	twist = 0.03 * _w(1, 0.2)
	head = Vector3(0.03 * _w(2, 0.3), 0.05 * _w(1, 0.4), 0.0)
	sits = 0.0
	feet = [Vector3.ZERO, Vector3.ZERO]
	hand = [null, null]
	_going = Vector3.ZERO
	_phase = 0.0
	_clock = 0.0
	_act_part.clear()
	call("_" + what)
	if WALKS.has(what):
		_going = Vector3(0.0, 0.0, -PACE)
		_phase = t / long
		var a := _phase * TAU
		hips = Vector3(sin(a) * 0.016, -0.028 + absf(sin(a)) * 0.012, 0.0)
		hips_turn = Vector3(-0.02, sin(a) * 0.13, cos(a) * 0.03)
	_act_part[&"sit"] = sits
	_back()
	_place_legs()
	for s in 2: # feet that are not where they always are
		if feet[s] != Vector3.ZERO:
			var tail := "R" if s == 0 else "L"
			var to := _spot[_at["Foot" + tail]] + feet[s]
			_limb("Thigh" + tail, "Shin" + tail, "Foot" + tail, to, Vector3(0.16 - 0.32 * s, 0.0, -1.0), Vector3.FORWARD, _basis[_at["Foot" + tail]])
	var hang: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	_idle_hands(hang)
	var chest: int = _at["Chest"]
	var middle := Transform3D(_basis[chest], _spot[chest]) * Transform3D(Basis.IDENTITY, -_rest[chest])
	for s in 2:
		var to := hang[s]
		if hand[s] != null:
			var there: Transform3D = hand[s][1]
			if hand[s][0] == &"cradle":
				there = there * Transform3D(Basis(Vector3.BACK, (1.0 if s == 0 else -1.0) * PI / 2.0), Vector3.ZERO)
			there = _on_handle(middle * there if hand[s][2] else there, hand[s][0], s)
			var much: float = hand[s][3] if (hand[s] as Array).size() > 3 else 1.0
			to = Transform3D(Basis(to.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), much)), to.origin.lerp(there.origin, much))
		_place_arm(s, to)


func _up_here() -> Vector3:
	return Vector3.UP


func _back() -> void:
	var i: int = _at["Hips"]
	_spot[i] = _rest[i] + hips - Vector3(0.0, 0.44 * sits, 0.0)
	bones.set_bone_pose_position(i, _spot[i])
	_turn("Hips", Basis.from_euler(Vector3(-over * 0.35, 0.0, 0.0) + hips_turn))
	_turn("Spine", Basis.from_euler(Vector3(-over * 0.75, twist * 0.45, -side * 0.6)))
	_turn("Chest", Basis.from_euler(Vector3(-over, twist, -side)))
	_turn("Neck", Basis.from_euler(Vector3(head.x * 0.5 - over * 0.45, twist * 0.4 + head.y * 0.6, -head.z * 0.5)))
	_turn("Head", Basis.from_euler(Vector3(head.x, head.y, -head.z)))
	for n: String in ["ShoulderR", "ShoulderL"]:
		_turn(n, _basis[_at["Chest"]])


# ---------------------------------------------------------------- what they do. All places are in metres, on somebody 1.68 m tall

func _idle() -> void:
	var up := _in(0.45, 0.62) # scratches the back of the neck
	hand[0] = [&"rest", _flat(Vector3(0.10, 1.47, 0.03 + 0.012 * _w(18)), Vector3(-0.7, 0.35, 0.3), Vector3(-0.3, 0.0, -1.0), 0), true, up]
	head += Vector3(-0.10, -0.12, 0.10) * up


func _on_hip(s: int) -> Array:
	var q := 1.0 - 2.0 * s
	return [&"rest", _flat(Vector3(q * 0.185, 0.985, -0.015), Vector3(-q * 0.30, -0.42, -0.85), Vector3(-q, 0.0, -0.1), s), false]


func _hips() -> void:
	hand = [_on_hip(0), _on_hip(1)]
	over = -0.02
	head.y = 0.25 * _in(0.15, 0.40) - 0.30 * _in(0.55, 0.85)


func _cross() -> void:
	hand[0] = [&"rest", _flat(Vector3(-0.085, 1.135, -0.215), Vector3(-1.0, 0.30, 0.10), Vector3(0.05, -0.15, 1.0), 0), true]
	hand[1] = [&"rest", _flat(Vector3(0.095, 1.170, -0.190), Vector3(1.0, 0.15, 0.20), Vector3(0.0, -0.1, 1.0), 1), true]
	over = -0.03
	head = Vector3(0.05 * _w(2), 0.28 * _in(0.1, 0.4) - 0.22 * _in(0.6, 0.9), 0.05 * _w(1))


func _behind() -> void:
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"rest", _flat(Vector3(q * 0.055, 0.935 - 0.02 * s, 0.175 + 0.03 * s), Vector3(-q * 0.75, -0.62, 0.10), Vector3(0.0, 0.1, -1.0 if s == 0 else -1.0), s), false]
	over = -0.05
	head = Vector3(0.06 + 0.03 * _w(2), 0.32 * _w(1, 0.1), 0.0)


func _think() -> void: # a hand to the chin
	hand[0] = [&"fist", _flat(Vector3(0.035, 1.42, -0.19), Vector3(-0.55, 0.75, 0.10), Vector3(-0.3, 0.1, 1.0), 0), true]
	hand[1] = [&"rest", _flat(Vector3(0.12, 1.13, -0.20), Vector3(1.0, 0.10, 0.05), Vector3(0.0, 0.2, 1.0), 1), true]
	head = Vector3(-0.08 + 0.05 * _w(2), 0.30 * _w(1), 0.09 * _w(1, 0.2))


func _shop() -> void: # looks things over, and picks one up to see what is under it
	var take := _in(0.40, 0.72)
	hand[0] = [&"cradle", _flat(Vector3(0.12 + 0.03 * _w(3), 1.10, -0.42), Vector3(-0.15, 0.05, -1.0), Vector3(-0.3, 1.0, 0.0), 0), true, take]
	over = 0.10 + 0.08 * take
	head = Vector3(-0.34 + 0.10 * _w(1), 0.30 * _w(1, 0.25), 0.04 * _w(2))


func _talk() -> void: # one hand explains it
	var up := 0.75 + 0.25 * _w(2)
	hand[0] = [&"cradle", _flat(Vector3(0.20 + 0.05 * _w(2, 0.1), 1.05 + 0.06 * up, -0.34 - 0.04 * _w(1)), Vector3(-0.25 + 0.3 * _w(2), 0.25, -1.0), Vector3(-0.5, 1.0, 0.1), 0), true]
	head = Vector3(0.05 * _w(3), 0.07 * _w(1), 0.05 * _w(2, 0.2))
	twist = 0.05 * _w(1)


func _talk_left() -> void: # the other one has something in it
	hand[0] = [&"hold_1", _stick(Vector3(0.235, 1.03 + 0.012 * _w(2), -0.27), 104.0 + 5.0 * _w(2), -8.0), true]
	hand[1] = [&"cradle", _flat(Vector3(-0.21 + 0.05 * _w(2, 0.1), 1.10 + 0.05 * _w(3), -0.33), Vector3(0.25 - 0.3 * _w(2), 0.25, -1.0), Vector3(0.5, 1.0, 0.1), 1), true]
	head = Vector3(0.05 * _w(3), 0.07 * _w(1), 0.05 * _w(2, 0.2))
	twist = -0.05 * _w(1)


func _talk_more() -> void: # both of them do
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"open", _flat(Vector3(q * (0.19 + 0.06 * _w(2, 0.2 + s * 0.12)), 1.09 + 0.05 * _w(3, s * 0.2), -0.33), Vector3(-q * 0.10, 0.35 + 0.2 * _w(2, s * 0.1), -1.0), Vector3(-q, 0.45, 0.0), s), true]
	head = Vector3(0.06 * _w(4), 0.09 * _w(1), 0.05 * _w(2))
	over = 0.06 + 0.03 * _w(2)


func _wave() -> void:
	hand[0] = [&"open", _flat(Vector3(0.33 + 0.08 * _w(2), 1.66, -0.14), Vector3(0.45 * _w(2, -0.06), 1.0, 0.05), Vector3(-0.1, 0.0, -1.0), 0), true]
	side = 0.03 * _w(2)


func _stir() -> void: # a big pot, and a hand on the edge of it
	hand[0] = [&"hold_1", _stick(Vector3(0.09 + 0.055 * _w(2), 1.13 + 0.008 * _w(4), -0.40 + 0.055 * _w(2, 0.25)), 96.0 - 6.0 * _w(2, 0.25), 0.0, 7.0 * _w(2)), false]
	hand[1] = [&"rest", _flat(Vector3(-0.17, 0.985, -0.30), Vector3(0.2, -0.1, -1.0), Vector3(0.1, -1.0, 0.0), 1), false]
	over = 0.14
	twist = 0.05 * _w(2)
	head = Vector3(-0.32 + 0.20 * _in(0.6, 0.85), 0.45 * _in(0.6, 0.85), 0.0)


func _hammer() -> void: # up slowly and down fast
	var k := t / long
	var up := smoothstep(0.10, 0.62, k) * (1.0 - smoothstep(0.66, 0.78, k))
	var ring := 0.05 * exp(-maxf(k - 0.78, 0.0) * 30.0) * sin(maxf(k - 0.78, 0.0) * 90.0) if k > 0.78 else 0.0
	hand[0] = [&"hold_1", _stick(Vector3(0.10, 0.955 + 0.34 * up + ring, -0.28 + 0.04 * up), 2.0 + 96.0 * up + ring * 120.0, 14.0), false]
	hand[1] = [&"fist", _flat(Vector3(-0.17, 0.93, -0.42), Vector3(0.45, -0.1, -1.0), Vector3(0.1, -1.0, 0.0), 1), false]
	over = 0.20 - 0.10 * up
	twist = -0.12 * up
	head = Vector3(-0.42 + 0.06 * up, 0.0, 0.0)


func _draw() -> void: # a line, a look at the sea, and another line
	var looks := _in(0.55, 0.82)
	hand[1] = [&"cradle", _flat(Vector3(-0.045, 1.035, -0.245), Vector3(0.55, 0.06, -1.0), Vector3(0.0, 1.0, 0.22), 1), true]
	hand[0] = [&"hold_1", _stick(Vector3(0.085 + 0.035 * _w(5) * (1.0 - looks), 1.165 + 0.05 * looks, -0.335 + 0.022 * _w(4) * (1.0 - looks)), -52.0, 28.0), true]
	head = Vector3(-0.52 + 0.55 * looks, -0.02 + 0.30 * looks, 0.07 * (1.0 - looks))
	over = 0.08


func _rub() -> void: # hands together, over something good
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"rest", _flat(Vector3(q * 0.030, 1.135 + 0.010 * q * _w(5), -0.275 + 0.020 * q * _w(5)), Vector3(-q * 0.62, 0.28, -0.75), Vector3(-q * 0.9, -0.1, 0.5 * q), s), true]
	over = 0.09
	side = 0.03 * _w(1)
	head = Vector3(-0.06 + 0.03 * _w(3), 0.40 * _w(1, 0.15), 0.07 * _w(1))


func _sell() -> void: # moves things about on the counter until they look worth more
	hand[0] = [&"pinch", _flat(Vector3(0.18 + 0.10 * _w(1), 1.045 + 0.05 * absf(_w(2)), -0.42 - 0.04 * _w(2)), Vector3(-0.1, -0.35, -1.0), Vector3(-0.2, -1.0, 0.1), 0), false]
	hand[1] = [&"rest", _flat(Vector3(-0.21 + 0.08 * _w(1, 0.3), 1.02 + 0.03 * absf(_w(1, 0.1)), -0.38), Vector3(0.15, -0.2, -1.0), Vector3(0.1, -1.0, 0.0), 1), false]
	over = 0.13
	twist = -0.10 * _w(1)
	var up := _in(0.62, 0.92)
	head = Vector3(-0.30 + 0.36 * up, -0.18 * _w(1) * (1.0 - up) + 0.2 * up, 0.0)


func _sweep() -> void:
	var a := _w(1)
	var turn := 20.0 * a
	var top := Vector3(0.05 + 0.05 * a, 1.14, -0.16)
	var stick := _stick(top, 116.0 - 4.0 * absf(a), turn + 6.0, -10.0 - 6.0 * a)
	hand[0] = [&"hold_1", stick, false]
	hand[1] = [&"hold_1", stick * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.34)), false]
	over = 0.20
	twist = 0.20 * a
	hips_turn.y = 0.08 * a
	head = Vector3(-0.40, 0.18 * a, 0.0)


func _hold_crate(up := 0.0) -> void:
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"cradle", _flat(Vector3(q * 0.185, 0.955 + up, -0.375), Vector3(-q * 0.30, 0.05, -1.0), Vector3(-q * 0.2, 1.0, 0.0), s), true]
	over = -0.07


func _carry() -> void:
	_hold_crate()
	head = Vector3(0.04, 0.30 * _w(1), 0.0)


func _carry_walk() -> void:
	_hold_crate(0.006 * _w(2))
	twist = -0.05 * _w(1)


func _walk() -> void:
	twist = -0.14 * _w(1)
	over = 0.04


func _hold_lamp() -> void: # see _lamp in tools/folk_people.py: it hangs straight down when the hand is like this
	var y := Vector3(0.0, -0.55, 0.83).normalized()
	var z := Vector3.LEFT
	hand[1] = [&"hold_1", Transform3D(Basis(y.cross(z), y, z), Vector3(-0.20, 1.36 + 0.006 * _w(2), -0.42)), false]


func _lamp() -> void:
	_hold_lamp()
	head = Vector3(0.02, 0.55 * _w(1), 0.0)
	twist = 0.16 * _w(1, -0.03)


func _lamp_walk() -> void:
	_hold_lamp()
	twist = -0.08 * _w(1)


func _fish() -> void: # little pulls, and now and then a bite that isn't one
	var bite := _in(0.66, 0.76, 0.03)
	hand[0] = [&"hold_1", _stick(Vector3(0.14, 1.03 + 0.03 * bite, -0.27 + 0.05 * bite), 27.0 + 3.0 * _w(2) + 16.0 * bite, 4.0), false]
	hand[1] = [&"hold_1", _stick(Vector3(0.14, 1.03 + 0.03 * bite, -0.27 + 0.05 * bite), 27.0 + 3.0 * _w(2) + 16.0 * bite, 4.0) * Transform3D(Basis.IDENTITY, Vector3(-0.015, -0.02, 0.17)), false]
	over = 0.05 - 0.10 * bite
	head = Vector3(-0.10, -0.20 * _in(0.15, 0.4) + 0.05 * _w(1), 0.0)


func _sit_down() -> void:
	sits = 1.0
	hips = Vector3(0.0, 0.0, 0.05)
	hips_turn = Vector3.ZERO


func _on_knee(s: int) -> Array:
	var q := 1.0 - 2.0 * s
	return [&"rest", _flat(Vector3(q * 0.16, 0.615, -0.33), Vector3(-q * 0.15, -0.30, -1.0), Vector3(-q * 0.1, -1.0, 0.0), s), false]


func _cards() -> void: # holds them close, takes one, thinks again
	_sit_down()
	var plays := _in(0.50, 0.68)
	var takes := _in(0.36, 0.50)
	hand[1] = [&"hold_1", _stick(Vector3(-0.07, 0.945, -0.30), 104.0, 14.0), true]
	hand[0] = _on_knee(0)
	var at := Vector3(0.05, 0.985, -0.30).lerp(Vector3(0.09, 0.735, -0.52), plays)
	hand[0] = [&"pinch", _flat(at.lerp(Vector3(0.17, 0.72, -0.34), 1.0 - clampf(plays + takes, 0.0, 1.0)), Vector3(-0.35, -0.25, -1.0), Vector3(-0.3, -1.0, 0.1), 0), false]
	over = 0.14 + 0.08 * plays
	head = Vector3(-0.30 + 0.34 * _in(0.72, 0.95), 0.05 * _w(1), 0.06 * _w(1, 0.3))


func _sleep() -> void: # leaning back, hands on the belly
	_sit_down()
	hips.z = 0.02
	feet = [Vector3(0.03, 0.0, -0.22), Vector3(0.02, 0.0, -0.17)]
	over = -0.24 + 0.022 * _w(1)
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"rest", _flat(Vector3(q * 0.030, 1.035 - 0.035 * s, -0.190 - 0.006 * _w(1)), Vector3(-q, 0.02, -0.15), Vector3(0.0, -0.25, 1.0), s), true]
	head = Vector3(-0.42 + 0.02 * _w(1), 0.16, 0.20)


func _rail() -> void: # forearms on it, about a metre up
	over = 0.50
	hips = Vector3(0.012 * _w(1), -0.02, 0.17)
	for s in 2:
		var q := 1.0 - 2.0 * s
		hand[s] = [&"rest", _flat(Vector3(q * 0.045, 1.095 - 0.03 * s, -0.545), Vector3(-q * 0.85, -0.12, -0.55), Vector3(0.0, -1.0, 0.15), s), false]
	feet = [Vector3(0.02, 0.0, 0.10), Vector3(-0.02, 0.0, 0.26)]
	head = Vector3(0.06 + 0.04 * _w(2), 0.42 * _in(0.10, 0.42) - 0.40 * _in(0.55, 0.88), 0.0)


func _wall() -> void: # back against it, one foot up behind
	_cross()
	over = -0.10
	hips = Vector3(0.0, -0.03, 0.05)
	feet = [Vector3(0.0, 0.0, -0.12), Vector3(0.02, 0.21, 0.14)]


func _mend() -> void: # in, over, pull
	_sit_down()
	var pull := _in(0.45, 0.85, 0.08)
	hand[0] = [&"hold_1", _stick(Vector3(0.06 + 0.14 * pull, 0.775 + 0.20 * pull, -0.36 + 0.06 * pull), -35.0 + 50.0 * pull, 40.0 - 20.0 * pull), false]
	hand[1] = [&"pinch", _flat(Vector3(-0.07, 0.755 + 0.01 * _w(2), -0.36), Vector3(0.55, -0.15, -0.85), Vector3(0.3, -1.0, 0.1), 1), false]
	over = 0.24
	head = Vector3(-0.52, 0.03 * _w(1), 0.05)


func _wash() -> void: # up to the line with a peg
	for s in 2:
		var q := 1.0 - 2.0 * s
		var up := _in(0.12, 0.62, 0.08) if s == 0 else _in(0.12, 0.80, 0.08)
		hand[s] = [&"pinch", _flat(Vector3(q * (0.17 + 0.02 * _w(3)), lerpf(1.02, 1.70, up), lerpf(-0.30, -0.36, up)), Vector3(-q * 0.2, lerpf(-0.1, 0.9, up), -0.7), Vector3(-q * 0.6, 0.0, -0.5), s), false]
	head = Vector3(-0.15 + 0.40 * _in(0.12, 0.75), 0.05 * _w(1), 0.0)
	over = 0.06 - 0.08 * _in(0.12, 0.7)


func _dig() -> void: # bent over a tub of earth
	var down := _in(0.20, 0.55, 0.10)
	hand[0] = [&"hold_1", _stick(Vector3(0.12, 0.93 - 0.10 * down, -0.42), 70.0 + 25.0 * down, 10.0), false]
	hand[1] = [&"rest", _flat(Vector3(-0.12 + 0.03 * _w(2), 0.83, -0.42), Vector3(0.2, -0.45, -1.0), Vector3(0.1, -1.0, 0.0), 1), false]
	over = 0.55 + 0.05 * down
	hips.z = 0.10
	head = Vector3(-0.55, 0.08 * _w(1), 0.0)


func _drink() -> void: # a sip every now and then
	var up := _in(0.35, 0.52, 0.06)
	hand[0] = [&"thick", _stick(Vector3(0.16, 1.09, -0.30).lerp(Vector3(0.055, 1.475, -0.235), up), 90.0 + 52.0 * _in(0.41, 0.50, 0.04), 10.0 + 25.0 * up), true]
	hand[1] = _on_hip(1)
	head = Vector3(0.02 + 0.20 * _in(0.41, 0.50, 0.04), 0.30 * _in(0.6, 0.95), 0.0)
