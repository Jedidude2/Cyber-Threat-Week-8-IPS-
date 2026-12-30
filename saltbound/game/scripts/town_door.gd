class_name TownDoor
extends AnimatableBody3D
## A door in Container Town that opens and shuts by itself. "hold": the steel plate over the way into the ship, open after dark.
## "bridge": the gate at the foot of the stairs to the harbour office, open once the town knows you.

@export var kind := &"hold"
@export var opens_by := Vector3(3.1, 0.0, 0.0) ## how far it slides
@export var words := "" ## what it says when it is shut and you try it

var open := false

var _shut := Vector3.ZERO
var _how_far := 0.0
var _until_look := 0.0

@onready var town_place: TownPlace = TownPlace.of(self)


func _ready() -> void:
	sync_to_physics = false
	_shut = position
	open = _should_be_open()
	_how_far = 1.0 if open else 0.0
	position = _shut + opens_by * _how_far


func _should_be_open() -> bool:
	if kind == &"bridge":
		var town := Town.of(self)
		return town != null and town.lets_you_up() or open and _somebody_about()
	if town_place and town_place.hold_is_open():
		return true
	return open and _somebody_inside() # nobody gets locked in


## A job can open the way up for a while. It stays open until everybody has come down and gone.
func _somebody_about() -> bool:
	return get_tree().get_nodes_in_group(&"players").any(func(who: Player) -> bool: return who.global_position.distance_to(global_position) < 45.0)


func _somebody_inside() -> bool:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var p := town_place.to_local(who.global_position)
		if absf(p.z) < 17.5 and p.y < 8.0 and p.x > -27.0 and p.x < 7.0:
			return true
	return false


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		var want := _should_be_open()
		if want != open:
			open = want
			WorldSounds.play_at(&"gate_iron", global_position, -6.0)
	var to := 1.0 if open else 0.0
	if _how_far != to:
		_how_far = move_toward(_how_far, to, delta / 2.2)
		position = _shut + opens_by * smoothstep(0.0, 1.0, _how_far)


func usable(_who: Player) -> bool:
	return not open and words != ""


func prompt(_who: Player) -> String:
	return "Shut until dark" if kind == &"hold" else "Harbour office. By invitation only"


func use(who: Player) -> void:
	who.say(words, 4.0)
	WorldSounds.play_at(&"cant", global_position, -12.0)
