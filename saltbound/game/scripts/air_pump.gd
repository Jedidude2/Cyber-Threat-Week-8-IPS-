class_name AirPump
extends Bench
## A hand pump on the raft, with a tank and a long hose. One person works the bar while the other takes the mouthpiece and
## dives. For as long as there is air in the tank they breathe, as far down and as far out as the hose reaches. Alone you
## pump it full first, and that lasts a minute.
##
## Press again each time the bar comes up and every stroke is a deep one. Hold the button and it goes by itself, slower.

const MOST := 60.0 ## seconds of breathing in a full tank
const DEEP := 7.0 ## seconds of breathing in a stroke that keeps time
const POOR := 3.5 ## and in one that comes too early or too late
const DOWN := 0.40 ## seconds the bar takes to go down
const UP := 0.48 ## and to come up again
const IN_TIME := 0.34 ## a press this soon after it is up keeps time
const RESTED := 1.4 ## after this long the first stroke is a deep one as well
const LONG := 25.0 ## metres of hose
const SLIPS := 3.0 ## this far beyond the end of it, it slips out of your mouth
const LOW := 10.0 ## with this many seconds left everybody is told
const LEAVES := Vector3(-0.30, 0.20, -0.12) ## where the hose comes off its coil
const AT_IT := 0.988 ## look this straight at the hose (1 is dead on) and it is the hose you mean. About 9 degrees
const BAR := Vector3(0, 0.02, 0.60) ## the middle of the bar, measured from what the beam turns about

var air := 0.0 ## seconds of breathing in the tank
var user: Player = null ## who has the mouthpiece

var _stroke := -1.0 # seconds since the bar was pushed down, or -1 while it is up
var _idle := 9.0 # seconds it has been up
var _worth := 0.0 # of this stroke
var _early := false
var _told := false
var _taught := false
var _until_breath := 0.0
var _edge := Vector3.ZERO # where the hose goes over the side, measured from the ship

@onready var beam: Node3D = $Beam
@onready var skins: Array[Node3D] = [$Skin1, $Skin2]
@onready var needle: Node3D = $Needle
@onready var coil: Node3D = $Coil
@onready var mouthpiece: Node3D = $Mouthpiece
@onready var on_deck: RopeLine = $HoseOnDeck
@onready var hose: RopeLine = $Hose ## as whoever has it sees it, up from under their chin
@onready var seen: RopeLine = $HoseSeen ## as everybody else sees it, out of the mouth of their body

var _hangs := Transform3D.IDENTITY # where the mouthpiece hangs


func _ready() -> void:
	_hangs = mouthpiece.transform
	on_deck.top_level = true
	hose.top_level = true
	seen.top_level = true
	_show(0.0)


# ---------------------------------------------------------------- hands on

## Anywhere on it means the bar, unless they look straight at the hose.
func _means(who: Player) -> StringName:
	var eye := who.camera.global_transform
	for spot: Vector3 in [_hangs.origin, coil.position + Vector3.DOWN * 0.2]:
		if (to_global(spot) - eye.origin).normalized().dot(-eye.basis.z) > AT_IT:
			return &"hose"
	return &"bar"


func looked_at(_part: StringName, who: Player) -> void:
	super(_means(who), who)


func prompt_at(_part: StringName, who: Player) -> String:
	if _means(who) == &"bar":
		return "The tank is full" if air >= MOST - 0.1 else "Pump     %d seconds of air" % roundi(air)
	if user == who:
		return "Hang the mouthpiece up"
	return "Take the mouthpiece     %d seconds of air" % roundi(air) if user == null else ""


func use_at(_part: StringName, who: Player) -> void:
	if _means(who) == &"hose":
		if user == who:
			hang_up()
		elif user == null:
			_take(who)
	elif air >= MOST - 0.1:
		who.sounds.play("cant", -20.0)
	elif _stroke >= 0.0:
		_early = true # it was not up yet, and that breaks the rhythm
	else:
		_push(who, DEEP if (_idle <= IN_TIME or _idle > RESTED) and not _early else POOR)
		if not _taught:
			_taught = true
			who.say("Press [%s] again each time the bar comes up. Or hold it, and it goes slower" % who.controls.button_name(&"interact"), 5.0)


func _push(who: Player, worth: float) -> void:
	_stroke = 0.0
	_worth = worth
	_early = false
	var work := BenchWork.of(who)
	if work and (not work.is_busy() or work.bench != self) and not work.has_bar():
		work.begin(self)
	keep_hands(who, DOWN + UP + 0.5)
	var good := worth >= DEEP
	WorldSounds.play_at(&"pump", global_position + Vector3.UP * 0.6, -9.0 if good else -13.0, 1.0 if good else 1.12)
	Feel.play(who, &"stroke", 1.0 if good else 0.5)


## Both hands on the bar.
func hands_at(who: Player) -> Array[Transform3D]:
	var side := global_basis.x.normalized()
	return [reach_to(who, beam.global_transform * (BAR + Vector3(0.13, 0, 0)), -side), reach_to(who, beam.global_transform * (BAR - Vector3(0.13, 0, 0)), side)]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"hold"]


func _take(who: Player) -> void:
	for t in get_tree().get_nodes_in_group(&"things"):
		if t is AirPump and t.user == who:
			t.hang_up()
	user = who
	_told = air < LOW
	_until_breath = 0.0
	_edge = LEAVES
	who.sounds.play("hose", -12.0)
	Feel.play(who, &"latch", 0.6)
	if air < 1.0:
		who.say("There is no air in the tank. Somebody has to pump", 4.0)
	else:
		who.say("The hose is %d metres long" % roundi(LONG), 3.0)


## The mouthpiece goes back on its hook.
func hang_up() -> void:
	if is_instance_valid(user):
		user.needs.fed = 0.0
		user.sounds.play("hose", -16.0, 0.05, 1.1)
	user = null


# ---------------------------------------------------------------- air in, and air out

func _physics_process(delta: float) -> void:
	if _stroke >= 0.0:
		if _stroke < DOWN:
			air = minf(air + _worth * delta / DOWN, MOST)
		_stroke += delta
		if _stroke >= DOWN + UP:
			_stroke = -1.0
			_idle = 0.0
	else:
		_idle += delta
		if _idle > IN_TIME and air < MOST - 0.1:
			for who in people():
				if held_on(&"bar", who):
					_push(who, POOR)
					break
		if _idle > RESTED:
			_early = false
	let_go(delta)
	if user:
		_feed(delta)


func _feed(delta: float) -> void:
	if not is_instance_valid(user) or not user.is_inside_tree():
		user = null
		return
	var needs := user.needs
	needs.tank = air / MOST
	if user.eyes_under and air > 0.0:
		air = maxf(air - delta, 0.0)
		needs.fed = 0.3
		_until_breath -= delta
		if _until_breath <= 0.0:
			_until_breath = 3.4
			user.sounds.play("valve", -20.0)
	if air > LOW + 5.0:
		_told = false
	elif air < LOW and user.eyes_under and not _told:
		_told = true
		WorldSounds.play_at(&"valve", global_position + Vector3.UP * 0.6, -6.0, 0.8)
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p == user:
				p.say("The hose is running out of air", 3.0)
			elif p.global_position.distance_to(global_position) < 20.0:
				p.say("The tank is nearly empty. Pump!", 3.0)
	var way := global_position - user.head.global_position
	var over := way.length() - LONG
	if over <= 0.0:
		return
	if over > SLIPS or user.needs.is_out():
		user.say("The hose slipped away", 3.0)
		hang_up()
		return
	way = way.normalized()
	var off := -user.velocity.dot(way) # how fast they are going away from it
	user.velocity += way * (maxf(off, 0.0) * minf(over, 1.0) + over * 2.5 * delta)
	Feel.hold(user, &"strain", minf(over, 1.0) * 0.5)


# ---------------------------------------------------------------- what you see

func _process(delta: float) -> void:
	_show(delta)


func _show(delta: float) -> void:
	var low := 0.0
	if _stroke >= DOWN:
		low = 1.0 - smoothstep(0.0, 1.0, (_stroke - DOWN) / UP)
	elif _stroke >= 0.0:
		low = smoothstep(0.0, 1.0, _stroke / DOWN)
	beam.rotation.x = lerpf(-0.30, 0.32, low)
	for i in 2: # each hangs from its rod, and stands on its plate
		var at := beam.transform * Vector3(0, -0.16, -0.26 if i == 0 else 0.26)
		skins[i].scale.y = maxf(at.y - skins[i].position.y, 0.05)
	needle.rotation.z = lerpf(2.3, -2.3, clampf(air / MOST, 0.0, 1.0)) + (0.05 * sin(Time.get_ticks_msec() * 0.05) if _stroke >= 0.0 else 0.0)
	var out := user != null and is_instance_valid(user) and user.is_inside_tree()
	on_deck.visible = out
	hose.visible = out
	seen.visible = out
	if not out:
		mouthpiece.top_level = false
		mouthpiece.transform = _hangs
		coil.scale = Vector3.ONE
		for m: VisualInstance3D in mouthpiece.find_children("*", "VisualInstance3D", true, false):
			m.layers = 1
		return
	_draw_hose(delta)


func _draw_hose(delta: float) -> void:
	var ship := piece.deck.ship if piece else null
	var eyes := user.head.global_transform.orthonormalized()
	var mouth := eyes * Vector3(0.0, -0.12, -0.14)
	var body := user.get_node_or_null(^"Body") as Body
	mouthpiece.top_level = true
	mouthpiece.global_transform = _mouth_of(body) if body and body.bones else eyes * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.12, -0.10))
	for m: VisualInstance3D in mouthpiece.find_children("*", "VisualInstance3D", true, false) + [seen]:
		m.layers = user.body_layer
	hose.layers = user.own_layer
	var start := to_global(LEAVES)
	var sag := minf(0.10 * start.distance_to(mouth), 0.35)
	coil.scale = Vector3.ONE * lerpf(1.0, 0.45, clampf(start.distance_to(mouth) / LONG, 0.0, 1.0))
	on_deck.hide()
	if ship and (mouth.y < ship.global_position.y or not ship.deck.covers(ship.to_local(mouth), 0.2)): # over the boards and over the side first
		var side := _over_the_side(ship, ship.to_local(start), ship.to_local(mouth), delta)
		on_deck.show()
		on_deck.draw(start, side, 0.04)
		start = side
		sag = 0.25 + 0.05 * side.distance_to(mouth)
	elif ship:
		_edge = ship.to_local(start)
	hose.draw(start, mouth, sag)
	seen.visible = body != null
	if body:
		seen.draw(start, mouthpiece.global_transform * Vector3(0.0, 0.0, -0.045), sag)


## Where the hose leaves the deck on its way to somebody. It slides along the edge as they swim round.
func _over_the_side(ship: Ship, from: Vector3, to: Vector3, delta: float) -> Vector3:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	way = way.normalized() if way.length() > 0.2 else Vector3.RIGHT
	var rim := Vector3(from.x, 0.03, from.z)
	for i in 80:
		if not ship.deck.covers(rim):
			break
		rim += way * 0.25
	_edge = rim if delta <= 0.0 or _edge.distance_to(rim) > 6.0 else _edge.lerp(rim, 1.0 - exp(-7.0 * delta))
	return ship.to_global(_edge)


## The mouth of the body that other people see. It leans about more than your eyes do.
static func _mouth_of(body: Body) -> Transform3D:
	var bones := body.bones
	var head := bones.find_bone("Head")
	var eyes: Vector3 = body.eyes_at[1 if bones.name == &"B" else 0]
	return (bones.global_transform * bones.get_bone_global_pose(head) * bones.get_bone_global_rest(head).affine_inverse() * Transform3D(Basis.IDENTITY, eyes + Vector3(0.0, -0.075, -0.075))).orthonormalized()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"air": snappedf(air, 0.1)}


func unpack(d: Dictionary) -> void:
	air = Saves.number(d, "air", 0.0, 0.0, MOST)
