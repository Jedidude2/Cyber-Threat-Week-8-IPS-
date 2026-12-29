class_name MapBottle
extends Carried
## A bottle with a map in it, in your hand. Pull the cork, and the map comes out and unrolls.

const PULL := 1.9 ## seconds from the first tug to the map in your hands

var _clock := -1.0
var _popped := false

@onready var _cork := $Look/Cork as Node3D
@onready var _roll := $Look/Roll as Node3D


func _init() -> void:
	super()
	precious = true
	swims = true


func prompt(_who: Player) -> String:
	return "Pick up the bottle. There is something in it"


func used(who: Player) -> void:
	if _clock < 0.0 and who.mode == Player.Mode.WALK:
		_clock = 0.0
		who.sounds.play("tug", -16.0, 0.04, 1.3)


func words(who: Player) -> String:
	return "" if _clock >= 0.0 else "[%s]  pull the cork      [%s]  put down" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")]


func _follow() -> void:
	if is_instance_valid(holder):
		global_transform = holder.camera.global_transform * held_at()


func _progress() -> float:
	return clampf(_clock / PULL, 0.0, 1.0)


func held_at() -> Transform3D:
	var rest := Transform3D(Basis.from_euler(Vector3(0.35, 0.0, 0.42)), Vector3(0.155, -0.165, -0.42))
	if _clock < 0.0:
		return rest
	var near := Transform3D(Basis.from_euler(Vector3(0.62, 0.0, 0.62)), Vector3(0.035, -0.125, -0.36))
	var t := _progress()
	var shiver := sin(_clock * 52.0) * 0.0025 * float(t > 0.12 and not _popped)
	var at := TreasureItem._between(rest, near, smoothstep(0.0, 0.16, t))
	at.origin.x += shiver
	return at


## One hand has the bottle and the other one goes for the cork.
func pose() -> Array[Transform3D]:
	var at := held_at()
	var right := Transform3D(at.basis * Basis.from_euler(Vector3(PI * 0.5, 0, 0)), at * Vector3(0.0, -0.075, 0.0))
	if _clock < 0.0:
		return [right, Hands.AWAY]
	var t := _progress()
	var cork := at * Vector3(0.0, 0.165, 0.0)
	var away := Vector3(-0.30, -0.22, -0.42)
	var from := Vector3(-0.24, -0.30, -0.44)
	var left := from.lerp(cork, smoothstep(0.0, 0.16, t)).lerp(away, smoothstep(0.36, 0.55, t))
	return [right, Hands.at(left, Vector3(35, -30, 20))]


func grips() -> Array[StringName]:
	return [&"thick", &"pinch" if _clock >= 0.0 else &"none"]


func _process(delta: float) -> void:
	super(delta)
	if _clock < 0.0:
		return
	if state != State.HELD:
		_clock = -1.0 if not _popped else _clock
		return
	_clock += delta
	var t := _progress()
	_cork.position.y = 0.012 * smoothstep(0.10, 0.36, t)
	if t > 0.36 and not _popped:
		_popped = true
		_cork.hide()
		holder.sounds.play("pop", -9.0, 0.02, 0.8)
		holder.controls.rumble(0.2, 0.5, 0.09)
	_roll.position.y = 0.19 * smoothstep(0.52, 0.94, t)
	if t >= 1.0:
		_open()


func _open() -> void:
	var who := holder
	var hunt := TreasureHunt.of(who)
	var which := hunt.open_bottle(who) if hunt else -1
	who.hand_over()
	queue_free()
	who.pockets.add_or_drop({&"glass": 1})
	if which < 0:
		who.say("The paper is blank. The sea has had it", 4.0)
		return
	who.hands.give(&"map")
	var tool := who.hands.tool_named(&"map") as MapTool
	if tool:
		tool.show_new(which)
