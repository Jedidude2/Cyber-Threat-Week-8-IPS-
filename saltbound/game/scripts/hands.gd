class_name Hands
extends Node3D
## What one person is holding, as they see it in front of them. They swap between the tools they have, and the
## hammer comes out while they are building. In the water they swim with their hands, unless what they hold works there.
##
## A new tool needs three things: a node here with its name and a script that extends HandTool, a node called
## "<Name>InHand" under Right (and Left, if that hand holds something too), and its name in ORDER.
##
## How the hands find it: Right and Left are places on a handle, not hands. The handle runs along z with the thumb end at
## -z, and goes through the middle of the fist, so put the model of the tool where its grip is at 0, 0, 0. The arms
## (arm.gd) take hold there by themselves. Fists go round the handle whichever way suits the elbow, so only the middle and
## the way of the handle matter in pose(). The grips are:
##   hold    a fist round 3.5 cm         thick  round 7 cm            fist   round a rope, 2.5 cm, or tight round a handle
##   pinch   finger and thumb, the thing runs along z                 rest   relaxed, fingers along -z, palm in
##   open    flat, fingers along -z, palm in, 0 is the palm           cradle palm up, fingers along -z, 0 is on the palm
##   fore    round the fore end of a gun, 4.5 cm, open on top   none   out of the picture
## Your elbows take care of themselves: arm.gd keeps them below the edge of the picture, however wide or tall it is.

signal swapped(tool: StringName)

const ORDER: Array[StringName] = [&"hook", &"spear", &"axe", &"rod", &"spade", &"paddle", &"spear_gun", &"map"] ## every tool there is
const AWAY := Transform3D(Basis.IDENTITY, Vector3(-0.3, -0.9, -0.4)) ## out of sight

## One stroke of the right hand: where it is, the way the fingers point, and the way the palm faces. The first half pulls
## out and back, the second half slips in under the chin and shoots forward again. See Player.stroke.
const STROKE: Array[Array] = [
	[0.00, Vector3(0.085, -0.195, -0.60), Vector3(-0.10, 0.22, -1.0), Vector3(0.30, -0.90, 0.10)],
	[0.14, Vector3(0.235, -0.190, -0.57), Vector3(0.30, 0.12, -0.90), Vector3(0.45, -0.80, 0.40)],
	[0.30, Vector3(0.390, -0.240, -0.42), Vector3(0.62, -0.20, -0.70), Vector3(0.10, -0.60, 0.80)],
	[0.44, Vector3(0.290, -0.330, -0.31), Vector3(0.05, -0.10, -0.95), Vector3(-0.75, -0.20, 0.60)],
	[0.56, Vector3(0.105, -0.300, -0.34), Vector3(-0.25, 0.30, -0.93), Vector3(-0.80, -0.55, 0.10)],
	[0.72, Vector3(0.070, -0.235, -0.48), Vector3(-0.12, 0.26, -1.0), Vector3(-0.45, -0.88, 0.0)],
	[0.86, Vector3(0.080, -0.200, -0.59), Vector3(-0.12, 0.22, -1.0), Vector3(0.05, -1.0, 0.0)],
]

@onready var player: Player = owner
@onready var right: Node3D = $Right
@onready var left: Node3D = $Left
@onready var right_arm: Arm = $RightArm
@onready var left_arm: Arm = $LeftArm
@onready var hook: HookTool = $Hook
@onready var spear: SpearTool = $Spear

var sheathed := false: ## weapons stay sheathed in town, so no tool can be drawn there. See town_law.gd
	set(on):
		if on and not sheathed:
			drop_everything()
		sheathed = on
var tried := 0 ## how often they tried to all the same

var tools: Array[StringName] = [&"hook"]
var holding := &"hook"

var _shown := &"hook"
var _up := 0.0 # 0 is out of sight, 1 is ready
var _swing := 0.0 # the hammer
var _sway := Vector2.ZERO
var _last := Basis.IDENTITY
var _low := 1.0 # how far down the hands are, on a spring, so they settle after a swap
var _low_speed := 0.0
var _jolt := 0.0 # from landing, also on a spring
var _jolt_speed := 0.0
var _breath := 0.0


func _ready() -> void:
	process_priority = 10 # after the camera has moved
	process_physics_priority = 5
	_show(&"hook")
	Looks.colour(self, Looks.PLAYERS[player.number % Looks.PLAYERS.size()])
	player.landed.connect(func(speed: float) -> void: _jolt_speed -= clampf(speed * 0.055, 0.0, 0.42))
	var outfit := player.get_node("Outfit") as Outfit # the player isn't ready yet, only what is in it
	outfit.changed.connect(func() -> void: dress(outfit.worn))
	dress(outfit.worn)


## worn: slot -> kind, as in Outfit.
func dress(worn: Dictionary) -> void:
	right_arm.dress(worn)
	left_arm.dress(worn)


## The tool of this name, or null if there is no such thing (yet).
func tool_named(title: StringName) -> HandTool:
	return get_node_or_null(NodePath(String(title).to_pascal_case())) as HandTool


func has(tool: StringName) -> bool:
	return tools.has(tool)


## How much harder a tool bites because it has been on the grindstone, 1.0 to 1.35. Ask once for each hit, because every
## hit takes a little off the edge. See edges.gd.
func edge(tool: StringName) -> float:
	return Edges.of(player).spend(tool)


func give(tool: StringName) -> void:
	if not tools.has(tool):
		tools.append(tool)
	hold(tool)


## Tools that were in a bag.
func give_back(some: Array) -> void:
	for t: String in some:
		if not tools.has(StringName(t)):
			tools.append(StringName(t))
	swapped.emit(holding)


## Everything but the hook goes in the bag when you pass out. The hook is how you get the bag back.
func turn_out() -> Array:
	var out := []
	for t in tools:
		if t != &"hook":
			out.append(String(t))
	tools = [&"hook"]
	hold(&"hook")
	return out


func hold(tool: StringName) -> void:
	if holding != tool and tools.has(tool):
		drop_everything()
		holding = tool
	swapped.emit(holding)


## Whatever you were in the middle of is off.
func drop_everything() -> void:
	var now := tool_named(holding)
	if now:
		now.put_away()


## One knock of the hammer.
func swing() -> void:
	_swing = 1.0


## Is this the one in your hand to look at? It takes a moment to change over.
func shows(tool: StringName) -> bool:
	return _shown == tool


func ready_to_use() -> bool:
	return _up > 0.9 and _shown == _wanted()


## What should be in your hands: a tool, the hammer, a bandage, "load" for something big, or nothing when you need them to
## climb and swim.
func _wanted() -> StringName:
	if player.carrying:
		return &"load"
	if player.holding_on:
		return &"helm"
	if player.mode == Player.Mode.CLIMB:
		return &"climb"
	if player.mode == Player.Mode.DOWN:
		return &"nothing"
	if player.first_aid.busy > 0.0:
		return &"bandage"
	if sheathed:
		return &"nothing"
	if player.mode == Player.Mode.SWIM and not _can_work():
		return &"swim"
	return &"hammer" if player.builder.active else holding


## Can the tool in your hand be used where you are?
func _can_work() -> bool:
	var now := tool_named(holding)
	return player.mode == Player.Mode.WALK or (player.mode == Player.Mode.SWIM and now != null and now.in_water())


func _physics_process(delta: float) -> void:
	var c := player.controls
	if player.carrying:
		if c.take(&"use_tool", 0.2):
			player.carrying.used(player)
		elif c.take(&"aim", 0.2):
			player.put_down()
		return
	if sheathed:
		tried += int(c.take(&"use_tool", 0.2)) + int(c.take(&"next_tool")) + int(c.take(&"last_tool"))
		return
	if player.builder.active or not _can_work():
		drop_everything()
	if player.builder.active or player.holding_on:
		return
	var way := int(c.take(&"next_tool")) - int(c.take(&"last_tool"))
	if way != 0 and tools.size() > 1:
		hold(tools[posmod(tools.find(holding) + way, tools.size())])
	for i in 9:
		if c.take(StringName("tool_%d" % (i + 1))) and i < tools.size():
			hold(tools[i])
	var now := tool_named(holding)
	if _shown == holding and now:
		now.work(delta)


func _process(delta: float) -> void:
	var out := _shown == _wanted() and _shown != &"nothing" and not player.controls.asleep and player.mode != Player.Mode.DOWN
	_up = move_toward(_up, 1.0 if out else 0.0, delta * (9.0 if player.mode == Player.Mode.CLIMB else 5.0))
	if _up <= 0.0 and _shown != _wanted():
		_show(_wanted())
	visible = _up > 0.0
	_swing = move_toward(_swing, 0.0, delta * 4.5)

	var pose: Array[Transform3D] = _pose()
	var ease_in := 1.0 - exp(-20.0 * delta)
	right.transform = right.transform.interpolate_with(pose[0], ease_in)
	left.transform = left.transform.interpolate_with(pose[1], ease_in)
	left.visible = left.position.y > -0.7

	# Hands lag a little behind your eyes, move with your steps and your breath, and drop as you land.
	var turned := (_last.inverse() * player.camera.global_basis).get_euler()
	_last = player.camera.global_basis
	_sway = _sway.lerp(Vector2(clampf(turned.y / maxf(delta, 0.001), -4.0, 4.0), clampf(turned.x / maxf(delta, 0.001), -4.0, 4.0)) * 0.012, 1.0 - exp(-10.0 * delta))
	var step := player.stride()
	var left_over := minf(delta, 0.25)
	while left_over > 0.0: # springs fly apart if they are worked out in big steps
		var d := minf(left_over, 1.0 / 60.0)
		_low_speed += ((1.0 - smoothstep(0.0, 1.0, _up) - _low) * 420.0 - _low_speed * 26.0) * d
		_low += _low_speed * d
		_jolt_speed += (-_jolt * 170.0 - _jolt_speed * 17.0) * d
		_jolt += _jolt_speed * d
		left_over -= d
	_breath = fmod(_breath + delta * (1.5 + 0.9 * absf(step.x)), TAU)
	var still := 1.0 - clampf(player.velocity.length() / 2.5, 0.0, 1.0) * 0.7
	position = Vector3(_sway.x + step.x * 0.007, -_sway.y - _low * 0.42 - absf(step.y) * 0.008 + _jolt + sin(_breath) * 0.0026 * still, 0.0)
	rotation = Vector3(-_low * 0.5 + _jolt * 0.9 + cos(_breath) * 0.0035 * still, _sway.x * 1.4, step.x * 0.010)

	var grip := _grips()
	right_arm.visible = grip[0] != &"none"
	left_arm.visible = left.visible and grip[1] != &"none"
	if visible:
		right_arm.edge = tan(deg_to_rad(player.camera.fov * 0.5))
		left_arm.edge = right_arm.edge
		if right_arm.visible:
			right_arm.hold_on(right.transform, grip[0], delta)
		if left_arm.visible:
			left_arm.hold_on(left.transform, grip[1], delta)


## How each hand holds what is in it now.
func _grips() -> Array[StringName]:
	if _shown == &"load" and player.carrying:
		return player.carrying.grips()
	if _shown == &"helm" and is_instance_valid(player.holding_on):
		return player.holding_on.call(&"grips")
	var now := tool_named(_shown)
	if now:
		return now.grips()
	var free: Array[StringName] = [&"open", &"open"]
	var hammer: Array[StringName] = [&"hold", &"none"]
	return hammer if _shown == &"hammer" else free


func _pose() -> Array[Transform3D]:
	if _shown == &"load" and player.carrying:
		return player.carrying.pose()
	if _shown == &"helm" and is_instance_valid(player.holding_on):
		return player.holding_on.call(&"pose", player)
	var now := tool_named(_shown)
	if now:
		return now.pose()
	if _shown == &"swim":
		return _swimming()
	if _shown == &"climb":
		return _climbing()
	var s := sin((1.0 - _swing) * PI) * float(_swing > 0.0)
	return [at(Vector3(0.26 - s * 0.05, -0.20 - s * 0.045, -0.42 - s * 0.10), Vector3(58 - s * 84, 14 + s * 2, -8)), AWAY]


## Pulling yourself through the water, or just treading it.
func _swimming() -> Array[Transform3D]:
	var t := fposmod(player.stroke, 1.0)
	var i := STROKE.size() - 1
	while STROKE[i][0] > t:
		i -= 1
	var a: Array = STROKE[i]
	var b: Array = STROKE[(i + 1) % STROKE.size()]
	var before: Array = STROKE[posmod(i - 1, STROKE.size())]
	var after: Array = STROKE[(i + 2) % STROKE.size()]
	var k: float = (t - a[0]) / (fposmod(b[0] - a[0], 1.0))
	var spot: Vector3 = (a[1] as Vector3).cubic_interpolate(b[1], before[1], after[1], k)
	var ahead: Vector3 = (a[2] as Vector3).lerp(b[2], k)
	var palm: Vector3 = (a[3] as Vector3).lerp(b[3], k)
	# hanging there: the hands draw slow circles out to the sides
	var clock := Time.get_ticks_msec() / 1000.0 * 2.1
	var work := smoothstep(0.05, 0.6, player.effort)
	spot = Vector3(0.27 + sin(clock) * 0.05, -0.27 + cos(clock * 2.0) * 0.008, -0.44 + cos(clock) * 0.045).lerp(spot, work)
	ahead = Vector3(0.25 + sin(clock) * 0.1, 0.05, -1.0).lerp(ahead, work)
	palm = Vector3(cos(clock) * 0.35, -1.0, 0.1).lerp(palm, work)
	return [facing(spot, ahead, palm, true), facing(spot * Vector3(-1, 1, 1), ahead * Vector3(-1, 1, 1), palm * Vector3(-1, 1, 1), false)]


## Both hands flat on whatever you are climbing onto, until you are up.
func _climbing() -> Array[Transform3D]:
	var spot := player._climb_to
	if player.ship:
		spot = player.ship.to_global(spot)
	var way := Basis(Vector3.UP, player.camera.global_rotation.y)
	var eyes := player.camera.global_transform.affine_inverse()
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		var there := eyes * (spot + way * Vector3(0.20 * side, 0.03, 0.16))
		out.append(facing(there, eyes.basis * way * Vector3(-0.12 * side, 0.0, -1.0), eyes.basis * Vector3.DOWN, side > 0.0))
	return out


## A place for a hand with nothing in it, from the way its fingers point and the way its palm faces.
static func facing(where: Vector3, ahead: Vector3, palm: Vector3, right_hand: bool) -> Transform3D:
	var z := -ahead.normalized()
	var x := -palm if right_hand else palm
	x = (x - z * x.dot(z)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), where)


## A place for a hand, turned by degrees.
static func at(where: Vector3, turned: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turned * PI / 180.0), where)


func _show(tool: StringName) -> void:
	_shown = tool
	var name_now := String(tool).to_pascal_case() + "InHand"
	for hand: Node3D in [right, left]:
		for n: Node3D in hand.find_children("*InHand", "Node3D", false, false):
			n.visible = n.name == name_now
	if tool == &"load" and player.carrying: # this near, it needs all its triangles
		for m: GeometryInstance3D in player.carrying.find_children("*", "GeometryInstance3D", true, false):
			m.lod_bias = 100.0
	var pose := _pose()
	left.visible = pose[1].origin.y > -0.7
	right.transform = pose[0]
	left.transform = pose[1]
