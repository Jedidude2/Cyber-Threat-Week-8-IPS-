class_name BenchWork
extends HandTool
## What your hands do at a bench. The bench says where they are and this shows what is in them: tongs, a hammer, a knife,
## a shuttle, or the tool you brought to sharpen. The tool you had out comes back by itself when you are done.

const HOT_FOR := 20.0 ## seconds a bar stays red enough to hammer

var bench: Bench = null
var bar := -1.0 ## how long ago the bar in your tongs came out of the fire, in seconds. Below 0 there is none

var _before := &"hook"
var _shows: Array[StringName] = [&"", &""]
var _copy: Node3D = null # the tool you brought, as your hands see it
var _copy_of := &""


static func of(who: Player) -> BenchWork:
	return who.hands.tool_named(&"bench_work") as BenchWork


func is_busy() -> bool:
	return player.hands.holding == &"bench_work"


## Begin at a bench, or go on with something else there. right and left are what each hand holds: tongs, hammer, knife,
## shuttle, fish, or nothing. For the tool that was in your hand say &"tool".
func begin(at: Bench, right := &"", left := &"") -> void:
	if not is_busy():
		_before = player.hands.holding
		player.hands.drop_everything()
		player.hands.holding = &"bench_work"
	if bench and bench != at:
		bench.left_by(player)
	bench = at
	_shows = [right, left]
	if &"tool" in _shows:
		_bring(_before)
	_dress()


## Done here. Back to the tool from before.
func finish() -> void:
	var was := bench
	bench = null
	if was:
		was.left_by(player)
	_cool_off()
	if is_busy():
		player.hands.holding = _before
		player.hands.swapped.emit(_before)


## The tool you had out before you started.
func brought() -> StringName:
	return _before if is_busy() else player.hands.holding


func take_bar(age: float, from: Bench) -> void:
	bar = age
	begin(from, &"tongs")


func has_bar() -> bool:
	return bar >= 0.0


func is_red() -> bool:
	return bar >= 0.0 and bar < HOT_FOR


## How a bar glows so many seconds after it came out. Give this to its paint as "heat".
static func glow_after(seconds: float) -> float:
	return 1.05 * exp(-seconds / 16.0)


# ---------------------------------------------------------------- as a tool

func work(_delta: float) -> void:
	if bench and player.controls.take(&"use_tool", 0.2):
		bench.strike(player)


func put_away() -> void:
	finish()


func pose() -> Array[Transform3D]:
	if _carries():
		return [Hands.at(Vector3(0.24, -0.27, -0.40), Vector3(16, 10, 0)), Hands.AWAY]
	return bench.hands_at(player) if bench else ([Hands.AWAY, Hands.AWAY] as Array[Transform3D])


func grips() -> Array[StringName]:
	if _carries():
		return [&"hold", &"none"]
	return bench.grips_at(player) if bench else ([&"none", &"none"] as Array[StringName])


## On the way from the furnace to the workbench with a bar in the tongs.
func _carries() -> bool:
	return bar >= 0.0


func _physics_process(delta: float) -> void:
	if bar >= 0.0:
		bar += delta
		_glow()
		if bar > HOT_FOR * 2.2: # black and cold. No need for the tongs any more
			finish()
	if not is_busy():
		return
	if bench == null or not is_instance_valid(bench) or not bench.is_inside_tree():
		bench = null
		if bar < 0.0:
			finish()
	elif bar < 0.0 and bench.global_position.distance_to(player.global_position) > Bench.NEAR:
		finish()


## Metal that nobody hammered is still metal.
func _cool_off() -> void:
	if bar < 0.0:
		return
	bar = -1.0
	player.pockets.add_or_drop({&"metal": 1})


func _glow() -> void:
	for hand: Node3D in [player.hands.right, player.hands.left]:
		var m := hand.get_node_or_null(^"BenchWorkInHand/Tongs/Bar") as MeshInstance3D
		if m:
			m.visible = true
			(m.material_override as ShaderMaterial).set_shader_parameter(&"heat", glow_after(bar))


func _dress() -> void:
	for i in 2:
		var hand: Node3D = player.hands.right if i == 0 else player.hands.left
		var all := hand.get_node_or_null(^"BenchWorkInHand")
		if all == null:
			continue
		for n: Node3D in all.get_children():
			n.visible = n.name == String(_shows[i]).to_pascal_case()
		var hot := all.get_node_or_null(^"Tongs/Bar") as Node3D
		if hot:
			hot.visible = bar >= 0.0


## A copy of the tool from before, so that it can be held where the bench says.
func _bring(tool: StringName) -> void:
	if _copy_of == tool:
		return
	if _copy:
		_copy.free()
		_copy = null
	_copy_of = tool
	var real := player.hands.right.get_node_or_null(NodePath(String(tool).to_pascal_case() + "InHand")) as Node3D
	if real == null:
		return
	_copy = real.duplicate(0) as Node3D
	_copy.name = "Tool"
	player.hands.right.get_node(^"BenchWorkInHand").add_child(_copy)
	player.only_mine(_copy)
