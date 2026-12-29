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
const ROUND: Array[StringName] = [&"hold", &"thick", &"fist"] ## the fist can go any way round these
const MOST_OUT := 26.0 ## degrees the wrist can bend towards the little finger
const MOST_IN := 16.0 ## and towards the thumb
const BACK := 0.20 ## a gripping hand is bent back a little

const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

@export var grips: Dictionary ## grip: [seat, turns]. workshop/build/people.gd reads them from workshop/models/grips.json
@export var fore: Vector3 ## at rest, the way from the wrist to the elbow
@export var upper: Vector3 ## and on from the elbow to the shoulder
@export var fingers: PackedStringArray ## the bones that the turns in grips belong to

@onready var bones: Skeleton3D = $Bones

var _turns: Array[Quaternion] = []
var _seat := Transform3D.IDENTITY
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
	var show := {"SkinTips": glove != &"mesh_gloves", "SkinPalm": glove == &"", "SkinFore": not long, "SkinElbow": not long and top != &"work_shirt",
		"Watch": scale.x < 0.0 and not long, "Cord": scale.x > 0.0 and not long}
	for m: MeshInstance3D in bones.get_children():
		m.visible = show.get(String(m.name), m.name == glove or m.name == top)


## Moves the arm so that this hand holds something. handle is measured from the eyes: it runs along z with the thumb end at -z.
func hold_on(handle: Transform3D, grip: StringName, delta: float) -> void:
	if scale.x < 0.0:
		handle = Transform3D(FLIP * handle.basis * FLIP, FLIP * handle.origin)
	handle = handle.orthonormalized()
	var quick := 1.0 if _new else 1.0 - exp(-16.0 * delta)
	_new = false
	var hand: Transform3D
	var way: Vector3 # of the forearm, from the elbow to the wrist
	if grip in ROUND:
		var ahead := -handle.basis.z
		var from := (_wrist - ELBOW).normalized()
		var angle := rad_to_deg(ahead.angle_to(from))
		var over := (from - ahead * from.dot(ahead)) + (OUTWARDS - ahead * OUTWARDS.dot(ahead)) * 0.3
		over = over.normalized()
		# a handle can lie more or less across the palm, which saves the wrist from bending too far
		var sorts: Array = [grips["hold_0"], grips["hold_1"], grips["hold_2"]] if grip == &"hold" else [grips[String(grip)]]
		var widest := _opens(sorts[0][0])
		var least := _opens(sorts[-1][0])
		angle = _soft(angle, least - MOST_OUT, widest + MOST_IN)
		var lean := 0.0 if sorts.size() == 1 else clampf(inverse_lerp(widest, least, clampf(angle + 8.0, least, widest)), 0.0, 1.0) * (sorts.size() - 1)
		var a := int(minf(lean, sorts.size() - 1))
		var b := mini(a + 1, sorts.size() - 1)
		_bend(sorts[a], sorts[b], lean - a, quick)
		var knuckles := _seat.basis * Vector3.FORWARD
		var want := handle.basis.inverse() * over.rotated(ahead, -BACK)
		var turn := atan2(want.y, want.x) - atan2(knuckles.y, knuckles.x)
		hand = handle * Transform3D(Basis(Vector3.BACK, turn), Vector3.ZERO) * _seat
		way = ahead * cos(deg_to_rad(angle)) + over * sin(deg_to_rad(angle))
	else:
		var one: Array = grips.get(String(grip), grips["rest"])
		_bend(one, one, 0.0, quick)
		hand = handle * _seat
		var ahead := hand.basis * Vector3.FORWARD
		way = (hand.origin - ELBOW).normalized()
		var bent := ahead.angle_to(way)
		if bent > 0.85:
			way = ahead.slerp(way, 0.85 / bent).normalized()
	_wrist = hand.origin
	_place(hand, -way)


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


## Sets the bones from the hand, and the way from the wrist back to the elbow.
func _place(hand: Transform3D, back: Vector3) -> void:
	var elbow := hand.origin + back * LONG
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
	var elbow_rest := bones.get_bone_global_rest(_part["Forearm"]).origin
	var shoulder_rest := bones.get_bone_global_rest(_part["UpperArm"]).origin
	bones.set_bone_global_pose(_part["UpperArm"], Transform3D(up, elbow + up * (shoulder_rest - elbow_rest)))
	bones.set_bone_global_pose(_part["Forearm"], Transform3D(at_elbow, elbow))
	bones.set_bone_global_pose(_part["Twist"], Transform3D(Basis(back, -twist * 0.5) * at_wrist, hand.origin + back * LONG * 0.5))
	bones.set_bone_global_pose(_part["Wrist"], Transform3D(at_wrist, hand.origin))
	bones.set_bone_global_pose(_part["Hand"], hand)


## Stretches along one direction, which has to be a metre long.
static func _along(way: Vector3, much: float) -> Basis:
	var k := way * (much - 1.0)
	return Basis(Vector3.RIGHT + k * way.x, Vector3.UP + k * way.y, Vector3.BACK + k * way.z)


## The smallest turn that takes one direction to another.
static func _between(a: Vector3, b: Vector3) -> Basis:
	return Basis(Quaternion(a.normalized(), b.normalized()))
