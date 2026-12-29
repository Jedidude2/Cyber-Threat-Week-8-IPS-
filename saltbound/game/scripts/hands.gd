class_name Hands
extends Node3D
## What one person is holding, as they see it in front of them. The hook and the spear are swapped between, and the
## hammer comes out while they are building. Hands stay down while they swim, unless it is the spear they have.

signal swapped(tool: StringName)

@onready var player: Player = owner
@onready var right: Node3D = $Right
@onready var left: Node3D = $Left
@onready var hook: HookTool = $Hook
@onready var spear: SpearTool = $Spear

var tools: Array[StringName] = [&"hook"]
var holding := &"hook"

var _shown := &"hook"
var _up := 0.0 # 0 is out of sight, 1 is ready
var _swing := 0.0 # the hammer
var _sway := Vector2.ZERO
var _last := Basis.IDENTITY


func _ready() -> void:
	process_priority = 10 # after the camera has moved
	process_physics_priority = 5
	_show(&"hook")


func has(tool: StringName) -> bool:
	return tools.has(tool)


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
		hook.put_away()
		holding = tool
	swapped.emit(holding)


## One knock of the hammer.
func swing() -> void:
	_swing = 1.0


## Is this the one in your hand to look at? It takes a moment to change over.
func shows(tool: StringName) -> bool:
	return _shown == tool


func ready_to_use() -> bool:
	return _up > 0.9 and _shown == _wanted()


func _wanted() -> StringName:
	return &"hammer" if player.builder.active else holding


func _physics_process(delta: float) -> void:
	var c := player.controls
	if player.mode != Player.Mode.WALK:
		hook.put_away()
	if player.builder.active:
		hook.put_away()
		return
	var way := int(c.take(&"next_tool")) - int(c.take(&"last_tool"))
	if way != 0 and tools.size() > 1:
		hold(tools[posmod(tools.find(holding) + way, tools.size())])
	if c.take(&"tool_1"):
		hold(&"hook")
	if c.take(&"tool_2"):
		hold(&"spear")
	if _shown == holding:
		match holding:
			&"hook": hook.work(delta)
			&"spear": spear.work(delta)


func _process(delta: float) -> void:
	var free := player.mode == Player.Mode.WALK or (player.mode == Player.Mode.SWIM and _shown == &"spear")
	var out := free and _shown == _wanted() and not player.controls.asleep
	_up = move_toward(_up, 1.0 if out else 0.0, delta * 5.0)
	if _up <= 0.0 and _shown != _wanted():
		_show(_wanted())
	visible = _up > 0.0
	_swing = move_toward(_swing, 0.0, delta * 4.5)

	var pose: Array[Transform3D] = _pose()
	var ease_in := 1.0 - exp(-20.0 * delta)
	right.transform = right.transform.interpolate_with(pose[0], ease_in)
	left.transform = left.transform.interpolate_with(pose[1], ease_in)

	# Hands lag a little behind your eyes and move with your steps.
	var turned := (_last.inverse() * player.camera.global_basis).get_euler()
	_last = player.camera.global_basis
	_sway = _sway.lerp(Vector2(clampf(turned.y / maxf(delta, 0.001), -4.0, 4.0), clampf(turned.x / maxf(delta, 0.001), -4.0, 4.0)) * 0.012, 1.0 - exp(-10.0 * delta))
	var step := player.stride()
	var down := 1.0 - smoothstep(0.0, 1.0, _up)
	position = Vector3(_sway.x + step.x * 0.007, -_sway.y - down * 0.42 - absf(step.y) * 0.008, 0.0)
	rotation = Vector3(-down * 0.5, _sway.x * 1.4, step.x * 0.010)


func _pose() -> Array[Transform3D]:
	match _shown:
		&"hook": return hook.pose()
		&"spear": return spear.pose()
	var s := sin((1.0 - _swing) * PI) * float(_swing > 0.0)
	return [at(Vector3(0.27 - s * 0.05, -0.225 - s * 0.045, -0.46 - s * 0.10), Vector3(56 - s * 82, 14 + s * 2, -8)), at(Vector3(-0.3, -0.9, -0.4), Vector3.ZERO)]


## A place for a hand, turned by degrees.
static func at(where: Vector3, turned: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turned * PI / 180.0), where)


func _show(tool: StringName) -> void:
	_shown = tool
	for pair: Array in [[&"hook", "HookInHand"], [&"spear", "SpearInHand"], [&"hammer", "HammerInHand"]]:
		(right.get_node(pair[1] as String) as Node3D).visible = pair[0] == tool
	(left.get_node("Coil") as Node3D).visible = tool == &"hook"
	left.visible = tool == &"hook"
	var pose := _pose()
	right.transform = pose[0]
	left.transform = pose[1]
