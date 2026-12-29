class_name Bench
extends Thing
## Something you work at with your hands: a grill, a rack, a furnace, a workbench, a loom or a grindstone. It can have several
## places to look at, each a BenchSpot with a name, and two people can be busy at the same one or at different ones.

const NEAR := 3.0 ## how close you have to stand to make something at a bench

var _looks: Dictionary[int, Dictionary] = {} # person -> {"part", "when"}, what they are looking at
var _busy: Dictionary[int, float] = {} # person -> seconds until their hands let go
var _choices: Dictionary[String, StringName] = {} # "person part" -> what they put in there


func _init() -> void:
	super()
	process_physics_priority = 2 # after the player has pressed something and before their hands see it


# ---------------------------------------------------------------- for each bench to fill in

func prompt_at(_part: StringName, _who: Player) -> String:
	return ""


func use_at(_part: StringName, _who: Player) -> void:
	pass


## Somebody at work here struck, cut or pushed with their tool button.
func strike(_who: Player) -> void:
	pass


## Where their hands are while they work here, measured from their eyes. See reach_to().
func hands_at(_who: Player) -> Array[Transform3D]:
	return [Hands.AWAY, Hands.AWAY]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"none"]


## They have gone: walked off, opened a menu, fallen in.
func left_by(_who: Player) -> void:
	pass


# ---------------------------------------------------------------- choosing with the aim button

func looked_at(part: StringName, who: Player) -> void:
	_looks[who.number] = {"part": part, "when": Engine.get_process_frames()}


## Which place on this bench a person is looking at just now, or nothing.
func looks_at(who: Player) -> StringName:
	var last: Dictionary = _looks.get(who.number, {})
	return last.part if not last.is_empty() and Engine.get_process_frames() - int(last.when) < 12 else &""


## What this person puts in here, if there is more than one thing they could. The aim button goes on to the next.
func choice(part: StringName, who: Player, options: Array[StringName]) -> StringName:
	if options.is_empty():
		return &""
	var key := "%d %s" % [who.number, part]
	var now: StringName = _choices.get(key, options[0])
	if now not in options:
		now = options[0]
	if options.size() > 1 and looks_at(who) == part and who.controls.take(&"aim", 0.15):
		now = options[(options.find(now) + 1) % options.size()]
		_choices[key] = now
		who.sounds.play("swap", -24.0, 0.05, 1.2)
	return now


## The end of the hint, when there is something else to put in.
func or_else(now: StringName, who: Player, options: Array[StringName]) -> String:
	if options.size() < 2:
		return ""
	var next: StringName = options[(options.find(now) + 1) % options.size()]
	return "      %s for %s" % [who.controls.button_name(&"aim"), Catalogue.GOODS.get(next, String(next)).to_lower()]


## The ones of these that this person has, enough of each for one go.
func at_hand(who: Player, wanted: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind: StringName in wanted:
		if who.pockets.have(kind) >= int(wanted[kind]):
			out.append(kind)
	return out


# ---------------------------------------------------------------- the people here

func people() -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(global_position) < NEAR:
			out.append(p)
	return out


## Is this person holding the button on this part?
func held_on(part: StringName, who: Player) -> bool:
	return looks_at(who) == part and who.controls.held(&"interact") and who.mode == Player.Mode.WALK


## Gives somebody something they made here. What they have no room for stays with whoever asked, as the number left over.
func hand_over(who: Player, kind: StringName, amount: int) -> int:
	return who.pockets.add(kind, amount)


# ---------------------------------------------------------------- hands

## Their hands stay at this bench for so many seconds more. Say it again every time they do something here.
func keep_hands(who: Player, seconds: float) -> void:
	_busy[who.number] = seconds


## Call this every physics step from a bench that uses keep_hands().
func let_go(delta: float) -> void:
	for who in people():
		if not _busy.has(who.number):
			continue
		_busy[who.number] -= delta
		if _busy[who.number] <= 0.0:
			_busy.erase(who.number)
			var work := BenchWork.of(who)
			if work and work.bench == self and not work.has_bar():
				work.finish()


## A place in the world as this person's hands see it, for hands_at(). The handle they hold points along "ahead".
static func reach_to(who: Player, where: Vector3, ahead: Vector3, up := Vector3.UP) -> Transform3D:
	var eyes := who.camera.global_transform.affine_inverse()
	var at := (eyes * where).limit_length(0.95)
	var way := eyes.basis * ahead
	var over := eyes.basis * up
	if absf(way.normalized().dot(over.normalized())) > 0.98:
		over = eyes.basis * Vector3.FORWARD
	return Transform3D(Basis.looking_at(way, over), at)


func place_of(part_name: NodePath) -> Vector3:
	return (get_node(part_name) as Node3D).global_position


# ---------------------------------------------------------------- the weather

## Is there a roof or something else overhead? Asking takes a moment, so don't ask every frame.
func is_sheltered() -> bool:
	var from := global_position + Vector3.UP * 1.7
	var ask := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 8.0, 1 | 2)
	return not get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


## "1:20", or "35 seconds".
static func long(seconds: float) -> String:
	var s := maxi(ceili(seconds), 1)
	if s >= 60:
		return "%d:%02d" % [s / 60, s % 60]
	return "%d second%s" % [s, "" if s == 1 else "s"]
