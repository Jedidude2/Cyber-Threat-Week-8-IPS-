class_name BellBuoy
extends Floater
## One of the five bell buoys that lead to Container Town. It leans and rocks with the waves, its bell swings, and the clapper
## hits it: hardly ever on a calm day, all the time in a storm. A lamp blinks on top after dark.
##
## It lies on a long chain. A raft that comes by pushes it to one side, and never stops at it: people steer right for them.

const HEARD := 260.0 ## metres. Further off than this nobody needs its bell worked out
const LONG := 0.55 ## metres from the pin to the middle of the bell
const HITS_AT := 0.30 ## how far the clapper can lean away from the bell before it hits it, in radians
const BLINK := 4.0 ## seconds from one blink to the next
const SLIPS_AT := 14.0 ## metres that a raft can take it along before the line slips
const WIDE := 1.35 ## metres from its middle that a raft pushes it away from

@export var number := 1
@export var paint_on: Material
@export var paint_off: Material

var silent := false ## its bell hangs crooked and the lamp is dead, until somebody mends it. See job_repair.gd
var held: Node3D = null ## the raft it has been made fast to, while it is being worked on

var _beside := Vector3.ZERO # where it lies, measured from that raft
var _held_from := Vector3.ZERO
var _grip := 0.0 # how firmly the line holds it, 0 to 1
var _pulled_to := Vector3.ZERO
var _bell := Vector2.ZERO # how far the bell leans, and the clapper in it
var _bell_speed := Vector2.ZERO
var _clap := Vector2.ZERO
var _clap_speed := Vector2.ZERO
var _was_up := Vector3.UP
var _lean_speed := Vector2.ZERO
var _until_ring := 0.0
var _near := false
var _until_look := 0.0
var _belongs := Vector3.ZERO # where its anchor lies
var _pusher: Ship = null # a raft near enough to push it
var _heading := Vector2.RIGHT # where that one went when it last moved
var _side := 1.0 # and the side it is pushed to

@onready var bell: Node3D = $Bell
@onready var clapper: Node3D = $Bell/Clapper
@onready var lamp: MeshInstance3D = $Lamp
@onready var glow: Node3D = $Glow
@onready var _solid: AnimatableBody3D = $Solid


func _ready() -> void:
	super()
	add_to_group(&"bells")
	_belongs = _home


static func number_of(near: Node, which: int) -> BellBuoy:
	for b: BellBuoy in near.get_tree().get_nodes_in_group(&"bells"):
		if b.number == which:
			return b
	return null


## Ties it up beside this raft with its working side towards the deck, so that somebody aboard can get at its bell.
func make_fast(ship: Ship) -> void:
	held = ship
	_held_from = ship.global_position
	var way := ship.to_local(global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else Vector3.RIGHT
	var far := 0.4
	while far < 14.0 and ship.deck.covers(way * far):
		far += 0.1
	_beside = way * (far + 1.62)


func cast_off() -> void:
	if held == null:
		return
	held = null


## Slides aside for a raft, and back again when that is gone.
func _give_way(delta: float) -> void:
	var to := _belongs
	if is_instance_valid(_pusher):
		if _pusher.velocity.length() > 0.25:
			_heading = _pusher.velocity.normalized()
		var deck := _pusher.deck
		var middle := _pusher.to_global(Vector3(deck.middle.x, 0.0, deck.middle.y))
		var off := Vector2(_belongs.x - middle.x, _belongs.z - middle.z)
		var across := Vector2(-_heading.y, _heading.x)
		var past := off.dot(across)
		if absf(past) > 0.4 and _home.distance_to(_belongs) < 0.5:
			_side = signf(past)
		var gap := _reach(_pusher, across) + WIDE - past * _side
		if gap > 0.0:
			var long := _reach(_pusher, _heading)
			to += Vector3(across.x, 0.0, across.y) * _side * gap * (1.0 - smoothstep(long + 1.6, long + 5.5, absf(off.dot(_heading))))
	_home = _home.move_toward(Vector3(to.x, _home.y, to.z), (4.5 if to != _belongs else 1.0) * delta)


## How far a raft reaches from its middle, this way.
static func _reach(ship: Ship, way: Vector2) -> float:
	var own := ship.global_basis.inverse() * Vector3(way.x, 0.0, way.y)
	return absf(own.x) * ship.deck.half.x + absf(own.z) * ship.deck.half.y


## Beside the raft it goes where the raft goes. It is still on its own anchor, so a raft that sails away loses it.
func _stay_beside(delta: float) -> void:
	if not is_instance_valid(held) or held.global_position.distance_to(_held_from) > SLIPS_AT:
		cast_off()
		return
	_pulled_to = held.to_global(_beside)
	var ease_in := 1.0 - exp(-2.2 * delta)
	_home.x = lerpf(_home.x, _pulled_to.x, ease_in)
	_home.z = lerpf(_home.z, _pulled_to.z, ease_in)
	var back := held.global_position - global_position
	_yaw = lerp_angle(_yaw, atan2(back.x, back.z) - _base.get_euler().y, ease_in)


func _physics_process(delta: float) -> void:
	if held:
		_stay_beside(delta)
	else:
		_give_way(delta)
	super(delta)
	_grip = move_toward(_grip, 1.0 if held else 0.0, delta * 0.6)
	if _grip > 0.0: # a tight line, or the bell would swim away from under your hands
		var tight := smoothstep(0.0, 1.0, _grip)
		global_position.x = lerpf(global_position.x, _pulled_to.x, tight)
		global_position.z = lerpf(global_position.z, _pulled_to.z, tight)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		_near = get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(global_position) < HEARD)
		var world := get_tree().current_scene as World
		_pusher = world.ship if world and _near else null
		if _pusher and _pusher.global_position.distance_to(global_position) > _pusher.deck.half.length() + 22.0:
			_pusher = null
	if _near:
		_swing(delta)


## Two pendulums, one in the other. The buoy tips under them and shakes them, and gravity straightens them out.
func _swing(delta: float) -> void:
	var up := global_basis.y
	var tipped := (up - _was_up) / maxf(delta, 0.001)
	_was_up = up
	var lean := Vector2(up.x, up.z)
	var turned := Vector2(tipped.x, tipped.z)
	var jerk := ((turned - _lean_speed) / maxf(delta, 0.001)).limit_length(12.0)
	_lean_speed = _lean_speed.lerp(turned, 0.25)
	var heavy := 9.8 / LONG
	_bell_speed += (-(_bell + lean) * heavy * 0.5 - _bell * heavy * 0.35 - jerk * 0.35 - _bell_speed * 1.1) * delta
	_bell += _bell_speed * delta
	_clap_speed += (-(_clap + lean) * heavy - jerk * 0.9 - _clap_speed * 0.35) * delta
	_clap += _clap_speed * delta
	_until_ring -= delta
	var gap := _clap - _bell
	if gap.length() > HITS_AT:
		var way := gap.normalized()
		var hard := (_clap_speed - _bell_speed).dot(way)
		_clap = _bell + way * HITS_AT
		if hard > 0.0:
			_clap_speed -= way * hard * 1.45
			_bell_speed += way * hard * 0.30
			if hard > 0.22 and _until_ring <= 0.0:
				ring(clampf(hard / 2.2, 0.0, 1.0))
	if silent:
		bell.rotation = Vector3(0.0, 0.0, 0.62)
		clapper.rotation = Vector3(0.0, 0.0, -0.5)
	else:
		bell.rotation = Vector3(_bell.y, 0.0, -_bell.x)
		clapper.rotation = Vector3(gap.y, 0.0, -gap.x)


func ring(how_hard: float) -> void:
	_until_ring = 0.42
	if silent:
		return
	WorldSounds.play_at(&"buoy_bell", bell.global_position, lerpf(-17.0, -3.0, how_hard), 0.94 + 0.03 * number)


## Something hits it, a raft or a hammer.
func knock(way: Vector3, hard := 1.0) -> void:
	_clap_speed += Vector2(way.x, way.z) * hard * 3.0


func _process(_delta: float) -> void:
	var dark := Weather.is_night() or Weather.storm > 0.3 or Weather.daylight < 0.4
	var t := fposmod(Sea.time - number * 0.55, BLINK)
	var on := dark and not silent and (t < 0.5 or (t > 0.9 and t < 1.25))
	if glow.visible != on:
		glow.visible = on
		lamp.material_override = paint_on if on else paint_off
