class_name Body
extends Node3D
## A whole person, as other people see them: a player on the other half of the screen, or the skipper of a boat.
##
## For a player, set "player" before it goes into the tree and it does the rest. For anybody else leave that empty and use
##   wear(look)          their build and colours, see Looks            dress(worn)   what they have on, like Outfit.worn
##   act = &"stand"      or walk (with "speed"), carry, lean, wave, offer, sit
##   look_at_spot(at)    turns their head and chest to a place in the world, or null to stop      hold(&"spear")   a tool in the hand
## They stand with their feet at 0, 0, 0 and look along -z.
##
## Every bone rests without a turn of its own. Each frame this works out how the hips, back and head sit, then where the hands
## and feet should be, and bends the arms and legs to get there. A player's hands are wherever their own arms have them.

const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
const EYES := 1.62 ## how high a player's eyes are when they stand

@export var grips: Dictionary ## the same as in Arm
@export var fingers: PackedStringArray
@export var to_arm: Basis ## from the way a body holds its right hand at rest to the way an arm does
@export var eyes_at: Array[Vector3] ## for each build

var player: Player = null
var look: Dictionary = Looks.PLAYERS[0]
var act := &"stand"
var also := &"" ## something the hands do meanwhile, such as &"wave" while they sit
var speed := 0.0

var bones: Skeleton3D
var _eyes := Vector3(0, 1.575, -0.13)
var _at := {} # bone number by name
var _rest: Array[Vector3] = []
var _parent: Array[int] = []
var _spot: Array[Vector3] = [] # where each bone is now, and how it is turned, in the body
var _basis: Array[Basis] = []
var _finger: Array[Array] = [[], []]
var _curl: Array[Array] = [[], []] # how the fingers of each hand are bent
var _phase := 0.0
var _clock := 0.0
var _yaw := 0.0
var _turning := false
var _going := Vector3.ZERO # which way you walk, seen from the body, smoothed
var _low := 0.0
var _in_air := 0.0
var _arms := 0.0 # 1 when the hands are where a player's own arms have them
var _lie := 0.0
var _swims := 0.0
static var _swimmers := Vector4(1e5, 1e5, 1e5, 1e5) # x and z of the first player and then the second, while they swim
var _climbs := 0.0
var _down := 0.0 # 1 when they lie on their back
var _bed := 0.0 # 1 when that is in a bunk, which is shorter than they are, so the knees come up
var _tool := &""
var _stare: Variant = null
var _turned := Vector2.ZERO # head and chest: up and round
var _act_part := {} # how much of each act is showing
var _slope := Vector3.UP


func _ready() -> void:
	process_priority = 20 # after the hands, and what they carry
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player:
		top_level = true
		wear(Looks.PLAYERS[player.number % Looks.PLAYERS.size()])
		var outfit := player.get_node("Outfit") as Outfit
		dress(outfit.worn)
		outfit.changed.connect(func() -> void: dress(outfit.worn))
		_yaw = player.yaw
		if not player.is_node_ready():
			await player.ready
		for n: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
			n.layers = player.body_layer
	elif bones == null:
		wear(look)
		dress(Outfit.START)


## Their build and colours. "body" is a or b, the rest are colours: skin, hair, shirt, leather, trousers.
func wear(new_look: Dictionary) -> void:
	look = new_look
	var b: bool = look.get("body", &"a") == &"b"
	bones = $B if b else $A
	($A as Node3D).visible = not b
	($B as Node3D).visible = b
	_eyes = eyes_at[1 if b else 0]
	bones.scale = Vector3.ONE * (EYES - 0.02) / _eyes.y
	_eyes *= bones.scale.x
	_at.clear()
	_rest.clear()
	_parent.clear()
	for i in bones.get_bone_count():
		_at[bones.get_bone_name(i)] = i
		_rest.append(bones.get_bone_global_rest(i).origin)
		_parent.append(bones.get_bone_parent(i))
	_spot = _rest.duplicate()
	_basis.resize(_rest.size())
	_basis.fill(Basis.IDENTITY)
	for side in 2:
		_finger[side].clear()
		_curl[side].clear()
		for f in fingers:
			_finger[side].append(_at.get(f + ("R" if side == 0 else "L"), -1))
			_curl[side].append(Quaternion.IDENTITY)
	Looks.colour(self, look)


## worn: slot -> kind. See Catalogue.WEAR.
func dress(worn: Dictionary) -> void:
	var top: StringName = worn.get(&"body", &"")
	var legs: StringName = worn.get(&"legs", &"shorts")
	var feet: StringName = worn.get(&"feet", &"")
	var hand: StringName = worn.get(&"hands", &"")
	var hat: StringName = worn.get(&"head", &"")
	var suit := top in [&"wetsuit", &"shark_suit"] # covers arms and legs as well
	var bare := top in [&"", &"life_jacket", &"tyre_vest"]
	var guards := legs == &"tyre_guards"
	if guards or legs == &"":
		legs = &"shorts"
	var show := {
		"SkinHead": true, "SkinTorso": bare, "SkinArm": bare, "SkinFore": not suit, "SkinFingers": hand != &"mesh_gloves", "SkinPalm": hand not in [&"work_gloves", &"mesh_gloves"],
		"SkinThigh": legs == &"shorts" and not suit, "SkinShin": legs == &"shorts" and not suit, "SkinFoot": feet == &"", "SkinHips": false, "singlet": bare, "legs_top": not suit,
		"Hair": hat == &"", "HairLow": hat != &"welding_helmet", "Beard": hat != &"welding_helmet", "Tail": true,
	}
	var worn_now: Array[String] = [String(top), String(feet), String(hand), String(hat), String(worn.get(&"face", &"")), String(worn.get(&"back", &""))]
	if suit:
		worn_now.append(String(top) + "_leg")
	else:
		worn_now.append(String(legs))
	if guards:
		worn_now.append("tyre_guards")
	if feet == &"flippers":
		worn_now.append("flippers_blade")
	if worn.get(&"face", &"") == &"dive_mask":
		worn_now.append_array(["dive_mask_glass", "dive_mask_strap"])
	if worn.get(&"light", &"") == &"head_torch":
		worn_now.append_array(["head_torch", "head_torch_lamp", "head_torch_lens"])
	for m: MeshInstance3D in bones.get_children():
		var title := String(m.name).trim_suffix("_R").trim_suffix("_L")
		if title.begins_with("Skin"):
			title = title.trim_suffix("R").trim_suffix("L")
		m.visible = show.get(title, title in worn_now)


## A tool in their hand, by its name in Hands.ORDER. &"" puts it away. A player's body does this by itself.
func hold(tool: StringName) -> void:
	_tool = tool
	var title := String(tool).to_pascal_case() + "InHand"
	for side: Node3D in $Held.get_children():
		for n: Node3D in side.get_children():
			n.visible = n.name == title


## Turns their head, and a bit of their chest, to a place in the world. null lets them look ahead again.
func look_at_spot(at: Variant) -> void:
	_stare = at


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if bones == null or not is_visible_in_tree():
		return
	_clock += delta
	var hands: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	var how: Array[StringName] = [&"rest", &"rest"]
	if player:
		_follow(delta)
	else:
		_be_somebody(delta)
	_sit_the_back()
	_place_legs()
	_idle_hands(hands)
	if player:
		_players_hands(hands, how, delta)
	else:
		_others_hands(hands, how, delta)
	for side in 2:
		_place_arm(side, hands[side])
		if not (player and _arms > 0.5):
			_bend_fingers(side, how[side], delta)
	_place_tools()


func _ease(x: float, want: float, rate: float, delta: float) -> float:
	return lerpf(x, want, 1.0 - exp(-rate * delta))


## The sea is white where it meets something, but not across the chest of a swimmer. See ocean.gdshader.
func _tell_the_sea(swims: bool, at: Vector3) -> void:
	var before := _swimmers
	_swimmers[player.number * 2] = at.x if swims else 1e5
	_swimmers[player.number * 2 + 1] = at.z if swims else 1e5
	if _swimmers != before:
		RenderingServer.global_shader_parameter_set(&"swimmers", _swimmers)


func _exit_tree() -> void:
	if player:
		_tell_the_sea(false, Vector3.ZERO)


## Where a player is and what they are up to.
func _follow(delta: float) -> void:
	var cam := player.camera
	var way := cam.global_rotation.y
	var feet := player.get_global_transform_interpolated().origin
	var swim := player.mode == Player.Mode.SWIM
	var walk := player.velocity * Vector3(1, 0, 1)
	var fast := walk.length()
	speed = 0.0 if player.mode != Player.Mode.WALK else fast
	_tell_the_sea(player.mode != Player.Mode.WALK and player.depth > 0.4, feet + Basis(Vector3.UP, _yaw).z * 0.5 * _lie)
	# Standing still, the feet stay put until you have turned a good way round. Then they step after you.
	var off := wrapf(way - _yaw, -PI, PI)
	if fast > 0.4 or swim:
		_yaw = lerp_angle(_yaw, way, 1.0 - exp(-10.0 * delta))
		_turning = false
	else:
		if absf(off) > 0.85:
			_turning = true
		elif absf(off) < 0.08:
			_turning = false
		if _turning:
			_yaw = lerp_angle(_yaw, way, 1.0 - exp(-6.0 * delta))
			_phase += delta * 1.5
		off = wrapf(way - _yaw, -PI, PI)
		_yaw += off - clampf(off, -1.2, 1.2) # never further than a neck can turn
	off = wrapf(way - _yaw, -PI, PI)
	_going = _going.lerp(Basis(Vector3.UP, -_yaw) * walk, 1.0 - exp(-10.0 * delta))
	_in_air = _ease(_in_air, 1.0 if player.mode == Player.Mode.WALK and not player.is_on_floor() and absf(player.velocity.y) > 1.2 else 0.0, 9.0, delta)
	_swims = _ease(_swims, float(swim), 7.0, delta)
	_climbs = _ease(_climbs, float(player.mode == Player.Mode.CLIMB), 12.0, delta)
	_down = _ease(_down, float(player.mode == Player.Mode.DOWN), 6.0, delta)
	_bed = _ease(_bed, float(player.in_bed and player.mode == Player.Mode.DOWN), 6.0, delta)
	_lie = _ease(_lie, maxf(player.flat, 0.55 * clampf(fast / 2.0, 0.0, 1.0)) if swim else 0.0, 5.0, delta)
	_low = _ease(_low, clampf(EYES - (cam.global_position.y - feet.y), 0.0, 0.75) if not swim and _climbs < 0.1 and _down < 0.1 else 0.0, 16.0, delta)
	_turned = Vector2(lerpf(player.pitch, clampf(player.pitch - PI * 0.5, -0.4, 0.2), _down), off)
	var ship := player.ship
	_slope = _slope.lerp(ship.global_basis.y if ship and player.mode == Player.Mode.WALK else Vector3.UP, 1.0 - exp(-14.0 * delta))
	var facing := Basis(Vector3.UP, _yaw)
	global_transform = Transform3D(facing, feet)
	if _swims > 0.01: # hang from the eyes, with the legs behind
		var over := _lie * 1.42 - player.pitch * _lie
		var lying := facing * Basis(Vector3.RIGHT, -over)
		var hang := Transform3D(lying, cam.global_position - lying * (_eyes + Vector3(0, 0.02, 0)))
		global_transform = global_transform.interpolate_with(hang, _swims)
	if _down > 0.01: # flat on their back, with the feet where they look
		var flat := facing * Basis(Vector3.RIGHT, PI * 0.5)
		global_transform = global_transform.interpolate_with(Transform3D(flat, cam.global_position - flat * (_eyes + Vector3(0.0, 0.02, -0.10))), _down)
		global_position.y -= 0.15 * _bed # into the mattress, not on top of the frame


## Anybody else.
func _be_somebody(delta: float) -> void:
	_going = _going.lerp(Vector3(0, 0, -speed) if act == &"walk" else Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	for a: StringName in [&"carry", &"lean", &"wave", &"offer", &"sit"]:
		_act_part[a] = _ease(_act_part.get(a, 0.0), float(act == a or also == a), 7.0, delta)
	var want := Vector2.ZERO
	if _stare is Vector3:
		var p := to_local(_stare) - _eyes
		want = Vector2(clampf(atan2(p.y, Vector2(p.x, p.z).length()), -0.6, 0.5), clampf(atan2(-p.x, -p.z), -1.25, 1.25))
	_turned = _turned.lerp(want, 1.0 - exp(-4.5 * delta))


func _part(a: StringName) -> float:
	return _act_part.get(a, 0.0)


# ---------------------------------------------------------------- the back and the head

func _turn(bone: String, basis_now: Basis) -> void:
	var i: int = _at[bone]
	var up := _parent[i]
	_basis[i] = basis_now
	if up >= 0:
		_spot[i] = _spot[up] + _basis[up] * (_rest[i] - _rest[up])
		bones.set_bone_pose_rotation(i, (_basis[up].inverse() * basis_now).get_rotation_quaternion())


func _sit_the_back() -> void:
	var fast := _going.length()
	if fast > 0.05:
		_phase += get_process_delta_time() * fast / (2.0 * _step(fast))
	var w := clampf(fast / 1.0, 0.0, 1.0) * (1.0 - _swims)
	var a := _phase * TAU
	var sit := _part(&"sit")
	var lean := _part(&"lean")
	var i: int = _at["Hips"]
	var breath := sin(_clock * 1.7) * 0.5 + 0.5
	var shift := sin(_clock * 0.43) * (1.0 - w) * (1.0 - _swims) * (1.0 - sit)
	var drop := w * (0.018 + 0.012 * fast) + _low * 0.86 + sit * 0.44 + lean * 0.03
	_spot[i] = _rest[i] + Vector3(shift * 0.022 + sin(a) * 0.016 * w, -drop + absf(sin(a)) * 0.012 * fast * w, _low * 0.26 + lean * 0.12)
	bones.set_bone_pose_position(i, _spot[i])
	var ahead := clampf(-_going.z, -4.0, 6.0) * 0.022
	var over := ahead + _low * 0.75 + lean * 0.30 + _in_air * 0.10
	var hips := Basis.from_euler(Vector3(-over * 0.45, sin(a) * 0.13 * w, shift * 0.035 + cos(a) * 0.03 * w))
	_turn("Hips", hips)
	var up := _turned.x
	var round := _turned.y
	var lying := (_lie * 1.42 - up * _lie) * _swims # the back lies along the water, and the head looks where you look
	var back := lerpf(up * 0.34, 0.0, _swims)
	_turn("Spine", Basis.from_euler(Vector3(-over * 0.75 + back * 0.5, -sin(a) * 0.05 * w + round * 0.18, shift * 0.015)))
	_turn("Chest", Basis.from_euler(Vector3(-over * 0.95 + back - breath * 0.012, -sin(a) * 0.16 * w + round * 0.40, 0.0)))
	var chin := up + lying
	_turn("Neck", Basis.from_euler(Vector3(clampf(chin * 0.55 - over * 0.3 * (1.0 - _swims), -1.1, 1.0), round * 0.72, 0.0)))
	_turn("Head", Basis.from_euler(Vector3(clampf(chin * 0.92, -1.3, 1.35), round, 0.0)))
	for side in 2:
		var n := "ShoulderR" if side == 0 else "ShoulderL"
		_turn(n, _basis[_at["Chest"]])


# ---------------------------------------------------------------- legs

## The way up out of the deck, seen from the body.
func _up_here() -> Vector3:
	return global_basis.inverse() * _slope


## Metres from one footfall to the next.
func _step(fast: float) -> float:
	return clampf(0.34 + 0.21 * fast, 0.4, 1.6)


func _place_legs() -> void:
	var fast := _going.length()
	var w := clampf(fast / 0.8, 0.0, 1.0) * (1.0 - _swims)
	var stance := lerpf(0.62, 0.40, clampf((fast - 1.5) / 4.0, 0.0, 1.0))
	var half := _step(fast) * stance
	var way := _going / fast if fast > 0.05 else Vector3.FORWARD
	var sit := _part(&"sit")
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var tail := "R" if side == 0 else "L"
		var ankle := _rest[_at["Foot" + tail]]
		var foot := Vector3(ankle.x * 1.10, ankle.y, ankle.z)
		var p := fposmod(_phase + (0.0 if side == 0 else 0.5), 1.0)
		var along := 0.0
		var lift := 0.0
		var tip := 0.0 # of the foot: toes up is above 0
		if p < stance:
			var k := p / stance
			along = half * (1.0 - 2.0 * k)
			tip = 0.30 * (1.0 - smoothstep(0.0, 0.18, k)) - 0.62 * smoothstep(0.62, 1.0, k)
		else:
			var k := (p - stance) / (1.0 - stance)
			along = -half + 2.0 * half * smoothstep(0.0, 1.0, k)
			lift = sin(PI * pow(k, 0.75)) * (0.07 + 0.045 * fast)
			tip = lerpf(-0.75, 0.30, smoothstep(0.05, 0.95, k))
		if _turning and fast < 0.4: # shuffling round on the spot
			lift = maxf(sin(p * TAU), 0.0) * 0.05
			foot.y += lift
		foot += (way * along + Vector3.UP * (lift + maxf(-tip, 0.0) * 0.10)) * w
		foot.x -= s * 0.03 * w
		# standing on a tilting deck
		var n := _up_here()
		foot.y -= (n.x * foot.x + n.z * foot.z) / maxf(n.y, 0.5) * (1.0 - _swims) * (1.0 - _in_air) * (1.0 - _down)
		foot = foot.lerp(Vector3(s * 0.10, 0.20 + 0.10 * s, -0.10 - 0.14 * s), _in_air)
		foot = foot.lerp(Vector3(s * 0.12, ankle.y + 0.02, -0.44), sit)
		foot.z += 0.10 * _part(&"lean") * (0.6 if side == 0 else 1.5)
		var pole := Vector3(s * 0.16, 0.0, -1.0)
		tip = lerpf(tip * w, -0.5, maxf(_in_air, _down))
		foot.x += s * 0.05 * _down
		foot += Vector3(-s * 0.03, 0.40 + 0.05 * s, 0.06) * _bed
		tip = lerpf(tip, -1.15, _bed)
		if _climbs > 0.01: # one knee up, then stand on it
			foot = foot.lerp(Vector3(s * 0.12, 0.42 if side == 0 else 0.05, -0.30 if side == 0 else 0.10), _climbs)
		if _swims > 0.01:
			var kick := _kick(s)
			foot = foot.lerp(kick[0], _swims)
			pole = pole.lerp(kick[1], _swims)
			tip = lerpf(tip, -1.05, _swims)
		_limb("Thigh" + tail, "Shin" + tail, "Foot" + tail, foot, pole, Vector3.FORWARD, Basis.from_euler(Vector3(tip, -s * 0.12 * (1.0 - _swims), 0.0)))
		_turn("Toes" + tail, _basis[_at["Foot" + tail]] * Basis(Vector3.RIGHT, clampf(-tip, 0.0, 0.6) * (1.0 - _swims)))


## Legs in the water: slow circles while you hang there, frog kicks as you swim, and quick beats when you go flat out.
func _kick(s: float) -> Array[Vector3]:
	var hip := _rest[_at["ThighR"]]
	var effort := player.effort if player else 0.0
	var t := fposmod(player.stroke if player else 0.0, 1.0)
	var straight := Vector3(s * 0.09, hip.y - 0.84, 0.03)
	var tuck := smoothstep(0.42, 0.62, t) * (1.0 - smoothstep(0.62, 0.80, t))
	var wide := smoothstep(0.55, 0.68, t) * (1.0 - smoothstep(0.70, 0.90, t))
	var frog := straight.lerp(Vector3(s * 0.16, hip.y - 0.42, 0.24), tuck) + Vector3(s * 0.20 * wide, 0.0, 0.0)
	var beat := straight + Vector3(0.0, 0.05, sin(_clock * 13.0 + (0.0 if s > 0.0 else PI)) * 0.17)
	var tread := Vector3(s * (0.17 + 0.05 * cos(_clock * 2.6)), hip.y - 0.74, 0.02 + 0.14 * s * sin(_clock * 2.6))
	var foot := tread.lerp(frog.lerp(beat, clampf(effort - 1.0, 0.0, 1.0)), clampf(effort * 1.6, 0.0, 1.0))
	return [foot, Vector3(s * (0.3 + 0.9 * tuck), 0.0, -1.0)]


## Bends two bones to bring the end of them to a place. "pole" is the way the knee or elbow points, "rests" the way it does at rest.
func _limb(first: String, second: String, end: String, to: Vector3, pole: Vector3, rests: Vector3, end_turned: Basis, twist := 0.0) -> void:
	var a: int = _at[first]
	var b: int = _at[second]
	var c: int = _at[end]
	var up := _parent[a]
	var from := _spot[up] + _basis[up] * (_rest[a] - _rest[up])
	var u0 := _rest[b] - _rest[a]
	var l0 := _rest[c] - _rest[b]
	var long := u0.length()
	var rest := l0.length()
	var d := to - from
	var far := clampf(d.length(), absf(long - rest) + 0.02, (long + rest) * 0.998)
	var ahead := d.normalized()
	var out := (pole - ahead * pole.dot(ahead)).normalized()
	var bend := clampf((long * long + far * far - rest * rest) / (2.0 * long * far), -1.0, 1.0)
	var mid := from + ahead * long * bend + out * long * sqrt(1.0 - bend * bend)
	var u1 := (mid - from) / long
	var l1 := (from + ahead * far - mid) / rest
	var hinge := ahead.cross(out)
	var hinge0 := u0.normalized().cross(rests)
	var upper := _frame(u1, hinge) * _frame(u0.normalized(), hinge0).inverse()
	var lower := _frame(l1, hinge) * _frame(l0.normalized(), hinge0).inverse()
	if twist > 0.0: # part of the way the hand is rolled comes from the forearm
		var hand := lower.inverse() * end_turned
		var q := hand.get_rotation_quaternion()
		var along := l0.normalized()
		var roll := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w)
		lower = lower * Basis(along, wrapf(roll, -PI, PI) * twist)
	_turn(first, upper)
	_turn(second, lower)
	_turn(end, end_turned)


static func _frame(way: Vector3, hinge: Vector3) -> Basis:
	var x := (hinge - way * hinge.dot(way)).normalized()
	return Basis(x, way.cross(x), way)


# ---------------------------------------------------------------- arms

## Arms that hang and swing. Hands are given as the bone wants them: at rest in the body when nothing is turned.
func _idle_hands(hands: Array[Transform3D]) -> void:
	var fast := _going.length()
	var w := clampf(fast / 1.0, 0.0, 1.0) * (1.0 - _swims)
	var chest: int = _at["Chest"]
	var hips: int = _at["Hips"]
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var tail := "R" if side == 0 else "L"
		var shoulder := _spot[chest] + _basis[chest] * (_rest[_at["UpperArm" + tail]] - _rest[chest])
		var swing := -sin(_phase * TAU) * s * w * (0.10 + 0.045 * fast)
		var bent := clampf(fast * 0.05, 0.0, 0.28) * w
		var hang := Vector3(s * (0.085 + 0.02 * sin(_clock * 1.7)), -0.49 + bent * 0.55, -0.045 - swing * 1.5 - bent * 0.55)
		var turned := Basis.from_euler(Vector3(0.0, s * 0.35, 0.0)) * Basis(Vector3.BACK, -s * 0.62) # palms to the sides
		turned = Basis(Vector3.RIGHT, swing * 1.2 + bent * 1.6) * turned
		hands[side] = Transform3D(_basis[hips].orthonormalized() * turned, shoulder + hang)


func _players_hands(hands: Array[Transform3D], how: Array[StringName], delta: float) -> void:
	var theirs := player.hands
	_arms = _ease(_arms, float(theirs.visible) * clampf(theirs._up * 1.4, 0.0, 1.0), 14.0, delta)
	var show := theirs._shown
	var thing := theirs.get_node_or_null("Right/%sInHand" % String(show).to_pascal_case()) as Node3D
	if thing and not thing.visible: # a hook or a spear that has left the hand
		show = &""
	if show != _tool:
		hold(show)
	if _arms < 0.01:
		return
	var here := global_transform.affine_inverse()
	for side in 2:
		var arm := theirs.right_arm if side == 0 else theirs.left_arm
		if not arm.visible:
			continue
		var there := here * arm.global_transform * arm.hand_at * Transform3D(to_arm, Vector3.ZERO)
		if side == 1:
			there.basis = there.basis * FLIP
		there.basis = there.basis.orthonormalized()
		hands[side] = Transform3D(Basis(hands[side].basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), _arms)), hands[side].origin.lerp(there.origin, _arms))
		for i in fingers.size():
			var q := _turn_of(arm.bent(i), side)
			var b: int = _finger[side][i]
			if b >= 0:
				bones.set_bone_pose_rotation(b, q)
	_closer(hands, _arms)
	how[0] = &"rest"


## Someone with shorter arms holds a tool closer, or one of their hands would miss it. Both hands move together.
func _closer(hands: Array[Transform3D], much: float) -> void:
	var chest: int = _at["Chest"]
	for i in 4:
		var side := i % 2
		var tail := "R" if side == 0 else "L"
		var upper: int = _at["UpperArm" + tail]
		var fore: int = _at["Forearm" + tail]
		var long := _rest[upper].distance_to(_rest[fore]) + _rest[fore].distance_to(_rest[_at["Hand" + tail]])
		var way := hands[side].origin - (_spot[chest] + _basis[chest] * (_rest[upper] - _rest[chest]))
		var back := way.normalized() * maxf(way.length() - long, 0.0) * much
		hands[0].origin -= back
		hands[1].origin -= back


## How a finger of the arm model is bent, for one of this body.
func _turn_of(q: Quaternion, side: int) -> Quaternion:
	var m := to_arm.inverse() * Basis(q) * to_arm
	if side == 1:
		m = FLIP * m * FLIP
	return m.get_rotation_quaternion()


func _bend_fingers(side: int, how: StringName, delta: float) -> void:
	var one: Array = grips.get(String(how), grips["rest"])
	for i in fingers.size():
		var b: int = _finger[side][i]
		if b < 0:
			continue
		_curl[side][i] = (_curl[side][i] as Quaternion).slerp(_turn_of(one[1][i], side), 1.0 - exp(-10.0 * delta))
		bones.set_bone_pose_rotation(b, _curl[side][i])


## A hand of the body, for a handle here held like this. handle is in the body, with its thumb end at -z.
func _on_handle(handle: Transform3D, how: StringName, side: int) -> Transform3D:
	var seat: Transform3D = (grips.get(String(how), grips["rest"]) as Array)[0]
	if side == 1:
		handle = Transform3D(FLIP * handle.basis * FLIP, FLIP * handle.origin)
	var hand := handle * seat * Transform3D(to_arm, Vector3.ZERO)
	return hand if side == 0 else Transform3D(FLIP * hand.basis * FLIP, FLIP * hand.origin)


func _others_hands(hands: Array[Transform3D], how: Array[StringName], delta: float) -> void:
	var chest: int = _at["Chest"]
	var middle := Transform3D(_basis[chest], _spot[chest]) * Transform3D(Basis.IDENTITY, -_rest[chest]) # things measured from a straight body, but moving with the chest
	if _tool != &"":
		how[0] = &"hold_1"
		hands[0] = _on_handle(middle * Hands.at(Vector3(0.27, 1.06, -0.30), Vector3(62, 8, -6)), how[0], 0)
	var wave := _part(&"wave")
	var offer := _part(&"offer")
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		for one: Array in [
			[_part(&"carry"), &"cradle", Hands.facing(Vector3(s * 0.17, 1.02, -0.36), Vector3(-s * 0.35, 0.1, -1.0), Vector3(-s * 0.3, 1.0, 0.0), side == 0)],
			[_part(&"lean"), &"open", Hands.facing(Vector3(s * 0.24, 0.97, -0.42), Vector3(-s * 0.25, 0.0, -1.0), Vector3.DOWN, side == 0)],
			[_part(&"sit"), &"rest", Hands.facing(Vector3(s * 0.17, 0.60, -0.40), Vector3(-s * 0.2, -0.35, -1.0), Vector3(-s * 0.2, -1.0, 0.0), side == 0)],
			[wave if side == 0 else 0.0, &"open", Hands.facing(Vector3(0.33 + 0.09 * sin(_clock * 8.5), 1.66, -0.16), Vector3(0.45 * sin(_clock * 8.5 - 0.5), 1.0, 0.05), Vector3(-0.1, 0.0, -1.0), true)],
			[offer if side == 0 else 0.0, &"cradle", Hands.facing(Vector3(0.10, 1.06, -0.46), Vector3(-0.1, 0.05, -1.0), Vector3(-0.25, 1.0, 0.0), true)],
		]:
			if one[0] < 0.01:
				continue
			var seat: Transform3D = (grips[String(one[1])] as Array)[0]
			var spot: Transform3D = one[2]
			if one[1] == &"cradle": # its place is given on the palm, with the palm already up
				spot = spot * Transform3D(Basis(Vector3.BACK, s * PI / 2.0), Vector3.ZERO)
			var there := _on_handle(middle * spot, one[1], side)
			if one[0] > 0.5:
				how[side] = one[1]
			hands[side] = Transform3D(Basis(hands[side].basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), one[0])), hands[side].origin.lerp(there.origin, one[0]))
			if seat == Transform3D.IDENTITY:
				push_warning("no seat for " + str(one[1]))


func _place_arm(side: int, hand: Transform3D) -> void:
	var s := 1.0 if side == 0 else -1.0
	var tail := "R" if side == 0 else "L"
	var chest := _basis[_at["Chest"]]
	var shoulder := _spot[_at["Shoulder" + tail]]
	# the collarbone goes some of the way along with the arm
	var way := hand.origin - (shoulder + chest * (_rest[_at["UpperArm" + tail]] - _rest[_at["Shoulder" + tail]]))
	var up := clampf((way.normalized().y + 0.35) * 0.45, 0.0, 0.6) * s
	var front := clampf((-way.z - 0.30) * 0.9, 0.0, 0.5) * s
	_turn("Shoulder" + tail, chest * Basis.from_euler(Vector3(0.0, front, up)))
	var pole := chest * Vector3(s * 0.55, -0.55, 0.85)
	_limb("UpperArm" + tail, "Forearm" + tail, "Hand" + tail, hand.origin, pole, Vector3.BACK, hand.basis, 0.5)


## Puts whatever is held where the hands are.
func _place_tools() -> void:
	for side in 2:
		var holder := $Held.get_child(side) as Node3D
		var i: int = _at["HandR" if side == 0 else "HandL"]
		var hand := bones.transform * Transform3D(_basis[i], _spot[i])
		hand.basis = hand.basis.orthonormalized()
		var seat: Transform3D
		if player:
			var arm := player.hands.right_arm if side == 0 else player.hands.left_arm
			seat = arm.seat_now()
			for n: Node3D in holder.get_children():
				var own := (player.hands.right if side == 0 else player.hands.left).get_node_or_null(NodePath(String(n.name))) as Node3D
				n.visible = own != null and own.visible and arm.visible and _arms > 0.4
		else:
			seat = (grips["hold_1"] as Array)[0]
		if side == 0:
			holder.transform = Transform3D(hand.basis * to_arm.inverse(), hand.origin) * seat.affine_inverse()
		else:
			var there := Transform3D(FLIP * hand.basis * FLIP * to_arm.inverse(), FLIP * hand.origin) * seat.affine_inverse()
			holder.transform = Transform3D(FLIP * there.basis * FLIP, FLIP * there.origin)
