class_name ShipBell
extends TreasureItem
## The freighter's bell. Far too heavy to swim up with, so it takes bags of air to lift it. It rings if you swing it,
## if you put it down hard, and by itself when the sea is rough and it hangs at home.

var _ring := 0.0 # how far the clapper swings
var _phase := 0.0

@onready var _clapper := $Look/Clapper as Node3D


func used(who: Player) -> void:
	ring(who)


func words(who: Player) -> String:
	return "[%s]  ring it      [%s]  put down" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")] if _look <= 0.0 else ""


func ring(who: Player = null) -> void:
	if _ring > 0.75:
		return
	_ring = 1.0
	_phase = 0.0
	WorldSounds.play_at(&"ship_bell", global_position, -6.0, randf_range(0.98, 1.02))
	if who:
		who.controls.rumble(0.0, 0.4, 0.25)


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed)
	if speed.length() > 1.5:
		ring()


func _process(delta: float) -> void:
	super(delta)
	_ring = move_toward(_ring, 0.0, delta * 0.45)
	_phase += delta * 7.5
	_clapper.rotation.x = sin(_phase) * _ring * 0.42
