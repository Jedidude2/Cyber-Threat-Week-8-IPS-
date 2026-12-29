class_name Grindstone
extends Bench
## A stone that turns. Hold a tool with a blade against it until the sparks fly thick, and it bites harder for a while.

const TAKES := 3.0 ## seconds of holding for a full edge
const BLADES: Array[StringName] = [&"axe", &"spear", &"spade", &"hook"]

var _spin := 0.0 # turns a second
var _on: Dictionary[int, float] = {} # person -> seconds they have held it there
var _until_spark := 0.0
var _hum: AudioStreamPlayer3D

@onready var _wheel: Node3D = $Wheel


func prompt_at(_part: StringName, who: Player) -> String:
	var tool := _tool_of(who)
	if tool not in BLADES:
		return "Bring an axe, a spear or a spade to sharpen"
	var left := Edges.of(who).hits(tool)
	if left >= Edges.HITS:
		return "Your %s is as sharp as it gets" % String(tool)
	return "Hold %s to sharpen your %s%s" % [who.controls.button_name(&"interact"), String(tool), "" if left == 0 else "   (%d good hits left)" % left]


func use_at(_part: StringName, who: Player) -> void:
	if _tool_of(who) not in BLADES:
		who.sounds.play("cant", -20.0)


func _tool_of(who: Player) -> StringName:
	var work := BenchWork.of(who)
	return work.brought() if work else who.hands.holding


func _physics_process(delta: float) -> void:
	var busy := false
	for who in people():
		var tool := _tool_of(who)
		if held_on(&"stone", who) and tool in BLADES and Edges.of(who).hits(tool) < Edges.HITS:
			busy = true
			_grind(who, tool, delta)
		elif _on.has(who.number):
			_on.erase(who.number)
			var work := BenchWork.of(who)
			if work and work.bench == self:
				work.finish()
	_spin = move_toward(_spin, 2.6 if busy else 0.0, delta * (3.5 if busy else 0.7))
	_wheel.rotate_x(-_spin * TAU * delta)
	if busy and _hum == null:
		_hum = WorldSounds.loop(&"grind", self, -13.0, 3.0, 22.0)
	elif not busy and _hum:
		_hum.queue_free()
		_hum = null


func _grind(who: Player, tool: StringName, delta: float) -> void:
	var work := BenchWork.of(who)
	if work and work.bench != self:
		work.begin(self, &"tool")
	_on[who.number] = _on.get(who.number, 0.0) + delta * clampf(_spin / 2.0, 0.0, 1.0)
	who.controls.rumble(0.12, 0.05, 0.05)
	_until_spark -= delta
	if _until_spark <= 0.0 and _spin > 0.8:
		_until_spark = 0.07
		Fire.sparks(self, _touch(), global_basis * Vector3(0, 0.35, 1.0), 4, 3.2)
	if _on[who.number] >= TAKES:
		_on[who.number] = 0.0
		Edges.of(who).sharpen(tool)
		WorldSounds.play_at(&"ready", _touch(), -14.0)
		who.say("Sharp. The next %d hits do a third more" % Edges.HITS, 3.0)


## Where the blade meets the stone.
func _touch() -> Vector3:
	return _wheel.global_position + global_basis * Vector3(0, 0.17, 0.215)


func hands_at(who: Player) -> Array[Transform3D]:
	var tool := _tool_of(who)
	var long_way: float = {&"axe": 0.44, &"spear": 0.95, &"spade": 0.80, &"hook": 0.12}.get(tool, 0.4)
	var side := global_basis.x
	var ahead := (global_basis * Vector3(-0.30, -0.42, -0.86)).normalized()
	var wobble := 0.004 * sin(Time.get_ticks_msec() * 0.05)
	var at := reach_to(who, _touch() - ahead * long_way + side * 0.02 + Vector3.UP * wobble, ahead)
	return [at, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.26))]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"hold"]
