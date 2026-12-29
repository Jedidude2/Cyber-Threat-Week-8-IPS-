class_name Heavy
extends Find
## Something heavy with goods in it: a crate out of a hold, an engine, a strongbox, an anchor. It lies on the bottom until it
## is raised with a lift bag, see lift.gd. On deck, or on a beach, you hold the button to get at what is in it.

const OPENS := 1.5 ## seconds
const ON_DECK := 130.0 ## kilos a raft feels of it. All of it would tip a small one over
const SHALLOW := -1.4 ## lying above this it can be opened where it is

@export var holds: Dictionary[StringName, int] = {} ## what you get out of it
@export var opening := "open the crate"

var _busy: Player = null
var _how_far := 0.0

@onready var lift: Lift = $Lift


func can_open() -> bool:
	return state == State.ABOARD or (state == State.LOOSE and global_position.y > SHALLOW and not lift.afloat() and resting)


func usable(who: Player) -> bool:
	return state != State.HELD and who.carrying == null and prompt(who) != ""


func prompt(who: Player) -> String:
	return "Hold to " + opening if can_open() else lift.prompt(who)


func use(who: Player) -> void:
	if can_open():
		_busy = who
	else:
		lift.use(who)


func hook_gap(at: Vector3) -> float:
	return lift.hook_gap(at)


func hook_place(_way: Vector3) -> Vector3:
	return lift.hook_place()


func _physics_process(delta: float) -> void:
	if state == State.ABOARD:
		aboard.add_weight(global_position, minf(mass, ON_DECK))
	else:
		super(delta)
	if _busy:
		_open(delta)


func _open(delta: float) -> void:
	if not is_instance_valid(_busy) or not can_open() or not _busy.controls.held(&"interact") or _busy.head.global_position.distance_to(global_position) > Lift.TOO_FAR:
		_busy = null
		_how_far = 0.0
		return
	var was := _how_far
	_how_far += delta / OPENS
	if was == 0.0 or int(was * 4.0) != int(_how_far * 4.0):
		WorldSounds.play_at(&"knock" if _how_far < 0.7 else &"creak", global_position, -9.0, randf_range(0.8, 1.0))
		Feel.play(_busy, &"clunk", 0.4)
	if _how_far < 1.0:
		return
	var who := _busy
	_busy = null
	_how_far = 0.0
	if not lift.bags.is_empty():
		lift.untie(who)
	WorldSounds.play_at(&"chest", global_position, -7.0)
	holds.assign(who.pockets.add_all(holds))
	if not holds.is_empty():
		who.say("Your bag is full. The rest is still in there", 3.5)
		return
	who.sounds.play("done", -14.0)
	Bits.splinters(self, global_position, 1.6)
	Bits.dust(self, global_position, 1.2)
	queue_free()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var goods := {}
	for what in holds:
		goods[String(what)] = holds[what]
	return super().merged({"holds": goods, "bags": lift.pack()})


func unpack(d: Dictionary) -> void:
	super(d)
	if d.has("holds"):
		holds.clear()
		for what: String in Saves.part(d, "holds"):
			if Catalogue.GOODS.has(StringName(what)):
				holds[StringName(what)] = int(Saves.number(Saves.part(d, "holds"), what, 1, 1, 99))
	lift.unpack(Saves.part(d, "bags"))
