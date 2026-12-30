class_name TreasureItem
extends Find
## One of the eight treasures. See treasures.gd for the list and treasure_hunt.gd for where they are hidden.
##
## The first time anybody picks one up they bring it up to their eyes and turn it once in the light. The scene of each kind
## is scenes/loose/treasure_<id>.tscn. A mesh called Needle finds north, and Hour and Minute tell the time.

const NORTH := Vector3(0.469, 0.0, 0.883) ## the sun goes down in the west, over the wreck
const LOOK_FOR := 3.3 ## seconds for the first good look
const AGAIN := 2.2 ## and for another one later

@export var what := &"" ## its name in Treasures.ALL
@export var both := false ## it takes both arms
@export var held := Vector3(0.17, -0.17, -0.44) ## where its middle is in your hand, measured from your eyes
@export var face := Vector3.ZERO ## how it is turned in your hand, in degrees
@export var close := Vector3(0.0, -0.05, -0.36) ## where it goes while you look at it
@export var under := 0.05 ## how far below its middle your hand is

var _look := 0.0 # seconds of looking that are left
var _long := 1.0 # out of this many
var _from := Transform3D.IDENTITY # where it was when you took it, measured from your eyes
var _swing := 0.0 # of the needle
var _turning := 0.0
var _was := 0.0

@onready var _needle := get_node_or_null(^"Look/Needle") as Node3D
@onready var _hour := get_node_or_null(^"Look/Hour") as Node3D
@onready var _minute := get_node_or_null(^"Look/Minute") as Node3D
@onready var _glint := get_node_or_null(^"Glint") as Node3D


func _ready() -> void:
	super()
	title = String(Treasures.ALL[what].name).to_lower() if Treasures.ALL.has(what) else title
	if _glint:
		_glint.visible = state != State.HELD


func taken(who: Player) -> void:
	_from = who.camera.global_transform.affine_inverse() * global_transform
	super(who)
	if _glint:
		_glint.hide()
	var first := is_new(who)
	_start_look(LOOK_FOR if first else 0.45)
	if first:
		who.sounds.play("new_catch", -14.0)
		who.controls.rumble(0.25, 0.35, 0.3)
		show_it(who, who.hud.get_node_or_null(^"FindCard") if who.hud else null)


## Has nobody of the crew ever had it in their hands?
func is_new(who: Player) -> bool:
	return Crew.of(who) != null and not Crew.of(who).treasure.has(what)


## The first time: write it down, and a card for whoever found it.
func show_it(who: Player, card: Node) -> void:
	Crew.of(who).found(what, who)
	if card:
		card.call(&"show_treasure", what)


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed)
	if _glint:
		_glint.show()


func _start_look(seconds: float) -> void:
	_long = seconds
	_look = seconds


## The use button turns it in the light again.
func used(_who: Player) -> void:
	if _look <= 0.0:
		_from = Transform3D(Basis.from_euler(face * PI / 180.0), held)
		_start_look(AGAIN)


func words(who: Player) -> String:
	if _look > 0.0:
		return ""
	return "[%s]  look closer      [%s]  put down" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")]


## It moves with your eyes, up and down as well.
func _follow() -> void:
	if is_instance_valid(holder):
		var eyes := holder.camera.global_transform
		if both and _look <= 0.0: # heavy things hang lower when you look up
			eyes.basis = Basis.from_euler(Vector3(holder.camera.global_basis.get_euler().x * 0.55, eyes.basis.get_euler().y, 0.0))
		global_transform = eyes * held_at()


## Up to your eyes, once round in the light, and down into your hand.
func held_at() -> Transform3D:
	var rest := Transform3D(Basis.from_euler(face * PI / 180.0), held)
	if _look <= 0.0:
		return rest
	var t := 1.0 - _look / _long
	if _long < 1.0:
		return _between(_from, rest, smoothstep(0.0, 1.0, t))
	var up := smoothstep(0.0, 0.20, t)
	var down := smoothstep(0.80, 1.0, t)
	var turn := smoothstep(0.12, 0.84, t) * TAU
	var near := Transform3D(Basis(Vector3.RIGHT, 0.20) * Basis(Vector3.UP, turn) * rest.basis, close)
	return _between(_between(_from, near, up), rest, down)


static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var from := a.orthonormalized()
	var to := b.orthonormalized()
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), from.origin.lerp(to.origin, k))


func pose() -> Array[Transform3D]:
	var at := held_at().origin
	if both:
		var wide := size.x * 0.5 + 0.02
		return [Hands.at(at + Vector3(wide, -under, 0.06), Vector3(24, 34, 0)), Hands.at(at + Vector3(-wide, -under, 0.06), Vector3(24, -34, 0))]
	return [Hands.at(at + Vector3(0.012, -under, 0.045), Vector3(18, 16, 0)), Hands.AWAY]


func grips() -> Array[StringName]:
	if both:
		return [&"cradle", &"cradle"]
	return [&"cradle", &"none"]


func _process(delta: float) -> void:
	_look = maxf(_look - delta, 0.0)
	if state == State.HELD:
		_follow()
	elif not is_on_screen():
		return
	if _needle:
		_point(delta)
	if _hour:
		var clock := get_node_or_null(^"/root/Weather")
		var now: float = clock.get(&"hour") if clock else 17.0
		_hour.rotation.z = -now / 12.0 * TAU
		_minute.rotation.z = -now * TAU


## Is anybody near enough to see it move?
func is_on_screen() -> bool:
	return (_needle != null or _hour != null) and get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_squared_to(global_position) < 36.0)


## The needle swings past north a few times before it settles.
func _point(delta: float) -> void:
	var home := (_needle.get_parent() as Node3D).global_basis.orthonormalized()
	var north := home.inverse() * NORTH
	var want := atan2(-north.x, -north.z)
	var d := minf(delta, 0.05)
	var off := wrapf(want - _turning, -PI, PI)
	_swing += (off * 26.0 - _swing * 1.9) * d
	_turning = wrapf(_turning + _swing * d, -PI, PI)
	_needle.rotation.y = _turning


## How far above the floor its middle is when it stands there.
func lies_at() -> float:
	var solid := get_node_or_null(^"Shape") as CollisionShape3D
	return (solid.shape as BoxShape3D).size.y * 0.5 + 0.004 if solid else size.y * 0.5
