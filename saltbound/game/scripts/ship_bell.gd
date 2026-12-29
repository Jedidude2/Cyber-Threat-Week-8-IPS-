class_name ShipBell
extends TreasureItem
## The freighter's bell. It is so heavy that you swim very slowly with it. It rings if you swing it, and if you put it down hard.

var _ring := 0.0 # how far the clapper swings
var _phase := 0.0

@onready var lift: Lift = $Lift
@onready var _clapper := $Look/Clapper as Node3D


# In the water it takes bags of air to lift it, see lift.gd. On deck it is like any other treasure.

func usable(who: Player) -> bool:
	return lift.prompt(who) != "" and who.carrying == null if lift.wants(who) else super(who)


func prompt(who: Player) -> String:
	return lift.prompt(who) if lift.wants(who) else super(who)


func use(who: Player) -> void:
	if lift.wants(who):
		lift.use(who)
	else:
		super(who)


func hook_gap(at: Vector3) -> float:
	return lift.hook_gap(at)


func hook_place(_way: Vector3) -> Vector3:
	return lift.hook_place()


func pack() -> Dictionary:
	return super().merged({"bags": lift.pack()})


func unpack(d: Dictionary) -> void:
	super(d)
	lift.unpack(Saves.part(d, "bags"))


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
