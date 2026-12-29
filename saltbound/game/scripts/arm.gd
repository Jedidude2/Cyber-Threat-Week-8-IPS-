class_name Arm
extends Node3D
## One arm of a person as they see it in front of them, from above the elbow to the fingertips. hands.gd says where the
## handle is and how the fingers hold it. This finds the rest: how the hand turns round the handle, how far the wrist
## bends, and where the elbow has to be for that.
##
## Everything here is worked out for a right arm. The left one is the same arm in a mirror, so its node has a size of -1 in x.
## Bones rest without any turn of their own (tools/people_kit.py), so the turn of a bone is how far it has moved from rest.

const ELBOW := Vector3(0.36, -0.40, -0.06) ## where the elbow likes to be, measured from the eyes
const SHOULDER := Vector3(0.30, -0.52, 0.06) ## lower than a real one, so your upper arm never gets in the way of what you see
const OUTWARDS := Vector3(-0.85, -0.30, -0.1) ## the way a hand comes in when the handle points straight along the arm
const LONG := 0.2333 ## metres from the elbow to the wrist
const LONGEST := 1.45 ## how many times as long it can get, see _reach()
const ROUND: Array[StringName] = [&"hold", &"thick", &"fist", &"fore"] ## the fist can go any way round these
const MOST_OUT := 26.0 ## degrees the wrist can bend towards the little finger
const MOST_IN := 16.0 ## and towards the thumb
const BACK := 0.20 ## a gripping hand is bent back a little

const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

@export var grips: Dictionary ## grip: [seat, turns]. workshop/build/people.gd reads them from workshop/models/grips.json
@export var fore: Vector3 ## at rest, the way from the wrist to the elbow
@export var upper: Vector3 ## and on from the elbow to the shoulder
@export var fingers: PackedStringArray ## the bones that the turns in grips belong to

@onready var bones: Skeleton3D = $Bones

var edge := 0.6745 ## where the bottom of the picture is, for every metre ahead of the eyes. hands.gd keeps it right
var hand_at := Transform3D.IDENTITY ## where the hand is, seen from this node. Bodies copy it, see body.gd

var _turns: Array[Quaternion] = []
var _seat := Transform3D.IDENTITY
var _sits := Transform3D.IDENTITY # the same, with the hand rolled round the handle
var _wrist := Vector3(0.28, -0.24, -0.36)
var _which: Array[int] = []
var _part := {}
var _new := true


func _ready() -> void:
	for f in fingers:
		_which.append(bones.find_bone(f))
		_turns.append(Quaternion.IDENTITY)
	for n: String in ["UpperArm", "Forearm", "Twist", "Wrist", "Hand"]:
		_part[n] = bones.find_bone(n)


## What to wear, by slot. See Catalogue.WEAR. Only what covers the arms and hands matters here.
func dress(worn: Dictionary) -> void:
	var glove: StringName = worn.get(&"hands", &"")
	var top: StringName = worn.get(&"body", &"")
	var long: bool = top in [&"wetsuit", &"shark_suit"]
	var wrist := not long and glove != &"mesh_gloves" # nothing covers it
	var show := {"SkinTips": glove != &"mesh_gloves", "SkinPalm": glove == &"", "SkinFore": not long, "SkinElbow": not long and top != &"work_shirt",
		"Watch": scale.x < 0.0 and wrist, "Cord": scale.x > 0.0 and wrist}
	for m: MeshInstance3D in bones.get_children():
		m.visible = show.get(String(m.name), m.name == glove or m.name == top)


## Moves the arm so that this hand holds something. handle is measured from the eyes: it runs along z with the thumb end at -z.
func hold_on(handle: Transform3D, grip: StringName, delta: float) -> void:
	if scale.x < 0.0:
		handle = Transform3D(FLIP * handle.basis * FLIP, FLIP * handle.origin)
	handle = handle.orthonormalized()
	var quick := 1.0 if _new else 1.0 - exp(-16.0 * delta)
	if _new:
		_wrist = handle.origin + Vector3(0.05, -0.03, 0.06)
	_new = false
	var hand: Transform3D
	var way: Array # of the forearm: see _aim()
	var stretch := 1.0
	if grip in ROUND:
		var ahead := -handle.basis.z
		# a handle can lie more or less across the palm, which saves the wrist from bending too far
		var sorts: Array = [grips["hold_0"], grips["hold_1"], grips["hold_2"]] if grip == &"hold" else [grips[String(grip)]]
		var widest := _opens(sorts[0][0])
		var least := _opens(sorts[-1][0])
		way = _way(ahead, _wrist, least - MOST_OUT, widest + MOST_IN)
		stretch = _reach(_wrist, way)
		var lean := 0.0 if sorts.size() == 1 else clampf(inverse_lerp(widest, least, clampf(way[2] + 16.0, least, widest)), 0.0, 1.0) * (sorts.size() - 1)
		var a := int(minf(lean, sorts.size() - 1))
		var b := mini(a + 1, sorts.size() - 1)
		_bend(sorts[a], sorts[b], lean - a, quick)
		var knuckles := _seat.basis * Vector3.FORWARD
		var want := handle.basis.inverse() * (way[1] as Vector3).rotated(ahead, -BACK)
		var turn := atan2(want.y, want.x) - atan2(knuckles.y, knuckles.x)
		_sits = Transform3D(Basis(Vector3.BACK, turn), Vector3.ZERO) * _seat
		hand = handle * _sits
	else:
		var one: Array = grips.get(String(grip), grips["rest"])
		_bend(one, one, 0.0, quick)
		_sits = _seat
		hand = handle * _seat
		_wrist = hand.origin
		way = _way(hand.basis * Vector3.FORWARD, _wrist, -1.0, 54.0)
		stretch = _reach(_wrist, way)
	_wrist = _wrist.lerp(hand.origin, 0.5) # the hand turns with the elbow and the elbow follows the hand, so not too quick
	hand_at = hand
	_place(hand, -way[0], LONG * stretch)


# ---------------------------------------------------------------- nobody may ever see where an arm ends

## The way of the forearm. The elbow stays where it likes to be if it is out of the picture there, or else it goes down,
## just as far as it has to. So a tool can put your hands anywhere.
func _way(ahead: Vector3, wrist: Vector3, low: float, high: float) -> Array:
	var from := (wrist - ELBOW).normalized()
	var way := _aim(ahead, from, low, high)
	if _seen(wrist - way[0] * LONG) <= 0.0:
		return way
	var best := Vector3(-0.12, 1.0, -edge).normalized() # straight out over the bottom edge
	var furthest := _aim(ahead, best, low, high)
	if _seen(wrist - furthest[0] * LONG) >= 0.0:
		return furthest
	var a := 0.0
	var b := 1.0
	for i in 9:
		var middle := (a + b) * 0.5
		way = _aim(ahead, from.slerp(best, middle), low, high)
		if _seen(wrist - way[0] * LONG) > 0.0:
			a = middle
		else:
			b = middle
	return way


## Where a forearm can go that wants to go one way, for a wrist that only bends so far.
## Returns the way, which side of the handle it is on, and the angle between them in degrees.
func _aim(ahead: Vector3, from: Vector3, low: float, high: float) -> Array:
	if low < 0.0: # the hand is where it is, and the arm can be anywhere round it
		var bent := rad_to_deg(ahead.angle_to(from))
		return [ahead.slerp(from, high / bent).normalized() if bent > high else from, Vector3.ZERO, bent]
	var over := (from - ahead * from.dot(ahead)) + (OUTWARDS - ahead * OUTWARDS.dot(ahead)) * 0.3
	over = over.normalized()
	var angle := _soft(rad_to_deg(ahead.angle_to(from)), low, high)
	return [ahead * cos(deg_to_rad(angle)) + over * sin(deg_to_rad(angle)), over, angle]


## An arm that is held far out has its elbow in the picture wherever that goes. Then the forearm is a little longer.
func _reach(wrist: Vector3, way: Array) -> float:
	if _seen(wrist - way[0] * LONG) <= 0.0:
		return 1.0
	var falls: float = way[0].y - way[0].z * edge
	return clampf(_seen(wrist) / maxf(falls, 0.01) / LONG, 1.0, LONGEST)


## How far above the bottom edge of the picture a place is, in metres, with a bit to spare for the thickness of an arm.
func _seen(spot: Vector3) -> float:
	return spot.y + edge * maxf(-spot.z, 0.0) + 0.045


## How one finger bone is bent now, in the order of "fingers".
func bent(i: int) -> Quaternion:
	return _turns[i]


## Where the hand is on the handle now: takes the hand to the handle.
func seat_now() -> Transform3D:
	return _sits


## How wide the angle is between the handle and the back of the hand.
func _opens(seat: Transform3D) -> float:
	return rad_to_deg((seat.basis * Vector3.FORWARD).angle_to(Vector3.FORWARD))


static func _soft(x: float, low: float, high: float) -> float:
	const W := 5.0
	x = low + W * log(1.0 + exp(clampf((x - low) / W, -30.0, 30.0)))
	return high - W * log(1.0 + exp(clampf((high - x) / W, -30.0, 30.0)))


func _bend(a: Array, b: Array, part: float, quick: float) -> void:
	var seat := (a[0] as Transform3D).interpolate_with(b[0], part)
	_seat = seat if quick >= 1.0 else _seat.interpolate_with(seat, quick)
	for i in _which.size():
		var q: Quaternion = (a[1][i] as Quaternion).slerp(b[1][i], part)
		_turns[i] = _turns[i].slerp(q, quick)
		bones.set_bone_pose_rotation(_which[i], _turns[i])


## Sets the bones from the hand, and the way and the distance from the wrist back to the elbow.
func _place(hand: Transform3D, back: Vector3, long: float) -> void:
	var elbow := hand.origin + back * long
	var at_wrist := _between(hand.basis * fore, back) * hand.basis # turned with the hand, but in line with the arm
	# The twist of the forearm is shared out between the elbow, which can't turn, and the wrist.
	var side := (SHOULDER - elbow)
	side = (side - back * side.dot(back)).normalized()
	var rest := (upper - fore * upper.dot(fore)).normalized()
	var twist := clampf(side.signed_angle_to(at_wrist * rest, back), -1.7, 1.7)
	var at_elbow := Basis(back, -twist) * at_wrist
	var up := _between(at_elbow * upper, (SHOULDER - elbow).normalized()) * at_elbow
	# You never see your own shoulder, so the upper arm can stretch as far as it has to.
	up = up * _along(upper, maxf((SHOULDER - elbow).length() / 0.24, 1.0))
	var elbow_rest := bones.get_bone_rest(_part["Forearm"])
	var shoulder_rest := bones.get_bone_rest(_part["UpperArm"])
	bones.set_bone_pose(_part["UpperArm"], Transform3D(up * shoulder_rest.basis, elbow + up * (shoulder_rest.origin - elbow_rest.origin)))
	var longer := _along(fore, long / LONG) * elbow_rest.basis
	bones.set_bone_pose(_part["Forearm"], Transform3D(at_elbow * longer, elbow))
	bones.set_bone_pose(_part["Twist"], Transform3D(Basis(back, -twist * 0.5) * at_wrist * longer, hand.origin + back * long * 0.5))
	bones.set_bone_pose(_part["Wrist"], Transform3D(at_wrist, hand.origin))
	bones.set_bone_pose(_part["Hand"], hand)


## Stretches along one direction, which has to be a metre long.
static func _along(way: Vector3, much: float) -> Basis:
	var k := way * (much - 1.0)
	return Basis(Vector3.RIGHT + k * way.x, Vector3.UP + k * way.y, Vector3.BACK + k * way.z)


## The smallest turn that takes one direction to another.
static func _between(a: Vector3, b: Vector3) -> Basis:
	return Basis(Quaternion(a.normalized(), b.normalized()))
