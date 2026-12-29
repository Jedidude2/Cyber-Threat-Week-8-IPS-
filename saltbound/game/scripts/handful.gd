class_name Handful
extends Carried
## Something from a tree that lies where it fell and goes in your pockets: a coconut, a palm leaf, half a split log.
## Bend down for it with the same button as everything else. It falls, floats and is saved like the big things.

const ROTS := 48.0 ## hours before the leaves nobody wanted are gone

@export var goods := &"timber" ## what it counts as in your pockets
@export var many := 1
@export var pop := &"stow" ## the sound of picking it up
@export var rots := false

var hours := 0.0

var _gone := false


func pack() -> Dictionary:
	return {"hours": snappedf(hours, 0.1)} if rots else {}


func unpack(d: Dictionary) -> void:
	hours = Saves.number(d, "hours", 0.0, 0.0, ROTS)
	var picture := get_node_or_null(^"Picture") as Node3D
	if picture and kind == &"split":
		picture.scale = Vector3(Saves.number(d, "thick", 1.0, 0.6, 1.8), Saves.number(d, "thick", 1.0, 0.6, 1.8), Saves.number(d, "long", 1.0, 0.6, 1.3))


func usable(_who: Player) -> bool:
	return not _gone and state in [State.LOOSE, State.ABOARD]


func prompt(_who: Player) -> String:
	return "Pick up the " + title


func use(who: Player) -> void:
	if int(who.pockets.room().get(goods, 0)) < 1:
		who.pockets.no_room.emit(goods)
		return
	_gone = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	state = State.HELD # so nothing else moves it
	remove_from_group(&"loose") # nor saves it
	fetch(who, self, goods, many, pop, queue_free)


## Someone bends down for something small and puts it away: the look of it flies to their hand, then it is in their pockets.
static func fetch(who: Player, look: Node3D, what: StringName, amount: int, sound: StringName, after: Callable, bend := true) -> void:
	var from := look.global_position
	if bend and Flinch.of(who):
		Flinch.of(who).bend(from)
	if who.hands.has_method(&"reach"):
		who.hands.call(&"reach", from)
	look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var t := look.create_tween()
	t.tween_interval(0.17)
	t.tween_callback(func() -> void:
		who.sounds.play(String(sound), -14.0)
		who.controls.rumble(0.12, 0.0, 0.05))
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(who):
			look.global_position = from.lerp(who.camera.global_transform * Vector3(-0.12, -0.42, -0.42), k * k)
			look.scale = Vector3.ONE * lerpf(1.0, 0.35, k * k), 0.0, 1.0, 0.24)
	t.tween_callback(func() -> void:
		who.pockets.add_or_drop({what: amount})
		after.call())


## Hours go by. What rots is gone in the end, when nobody is near enough to see it go.
func age(by: float) -> void:
	hours += by
	if rots and hours > ROTS and not Loose.of(self)._in_sight(global_position):
		queue_free()
