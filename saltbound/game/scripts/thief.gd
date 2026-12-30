class_name Thief
extends DockWalker
## Somebody who comes for what is in a locker at night, with a lamp under their coat. They look about, listen, try a locker or two
## and leave with what they find. Whoever moves, stands in the open or runs is noticed, and then they are off. Press the button on
## them, or get in their way, and you have them.
##
## job_stakeout.gd and night_thieves.gd tell them what to do, one step after another, with then().

signal at_it ## a hand is in the locker
signal has_it ## and now they have what they came for
signal bolted(by: Player) ## they have noticed somebody
signal caught(by: Player)
signal handed_over(by: Player) ## the button once more, when they have been caught
signal away ## out of sight for good

const SEES := 15.0 ## metres
const RUNS := 4.5 ## metres a second
const RUNS_LOADED := 3.9 ## with a sack over the shoulder
const GRABS := 0.95 ## metres: run into somebody and that is that
const WARY := 0.45 ## from here they stop and look, and at 1 they run

@export var lamp_out := false

var steps: Array[Dictionary] = []
var doing := &"wait" ## or walk, look, try, take, run, caught and gone
var left := 0.0
var alarm := 0.0 ## 0 to 1, how sure they are that somebody is there
var loaded := false ## they have it
var touched := false ## they have had a hand in the locker, so there is something to catch them for
var out_by: Callable ## gives an Array[Vector3] to run away along
var hides: Array[Vector3] = [] ## spots where somebody who crouches can't be seen
var people: Array[Player] = []

var _by: Player = null
var _calm := 0.0
var _until_look := 0.0
var _seen_at := Vector3.INF
var _clear_line: Dictionary[Player, bool] = {}
var _until_ray := 0.0

@onready var use_spot := get_node_or_null(^"Use") as Area3D


func _enter_tree() -> void:
	add_to_group(&"thieves")


## Something to do after all the rest: &"walk" along points, &"look" about, &"try" a locker, &"take" what is in it, step
## &"aboard" the raft or &"ashore" again, and &"off".
func then(what: StringName, seconds := 0.0, points: Array[Vector3] = [], at := Vector3.INF, speed := 0.0) -> void:
	steps.append({"do": what, "for": seconds, "way": points, "at": at, "speed": speed})


func _next_step() -> void:
	if steps.is_empty():
		doing = &"wait"
		return
	var s: Dictionary = steps.pop_front()
	doing = s.do
	left = s["for"]
	act = &"stand"
	match doing:
		&"walk":
			walk(s.way, s.speed)
		&"look":
			_until_look = 0.0
		&"try":
			touched = true
			act = &"lean"
			turn_to(s.at)
			WorldSounds.play_at(&"locker_rattle", global_position + Vector3.UP * 0.7, -7.0)
			WorldSounds.play_at(&"knock", global_position + Vector3.UP * 0.7, -15.0, 1.3)
			at_it.emit()
		&"take":
			touched = true
			act = &"lean"
			turn_to(s.at)
			WorldSounds.play_at(&"chest", global_position + Vector3.UP * 0.6, -9.0)
			at_it.emit()
		&"aboard", &"ashore":
			set_on((get_tree().current_scene as World).ship if doing == &"aboard" else null)
		&"off":
			doing = &"gone"
			hide()
			away.emit()


## Whatever they were about to do, they leave now, on foot.
func send_off(to: Vector3, speed: float) -> void:
	steps.clear()
	set_on(null)
	doing = &"wait"
	then(&"walk", 0.0, way_in_town(self, global_position, to), Vector3.INF, speed)
	then(&"off")


func is_about() -> bool:
	return doing not in [&"wait", &"gone"]


func is_busy() -> bool:
	return doing in [&"try", &"take"]


func _process(delta: float) -> void:
	super(delta)
	match doing:
		&"wait":
			if not steps.is_empty():
				_next_step()
		&"walk":
			if not is_walking():
				_next_step()
		&"aboard", &"ashore":
			_next_step()
		&"look":
			left -= delta
			_until_look -= delta
			if _until_look <= 0.0: # over one shoulder and then the other
				_until_look = randf_range(0.8, 1.5)
				var a := _yaw + randf_range(-1.5, 1.5)
				turn_to((_seen_at if _seen_at.is_finite() else _at + Vector3(-sin(a), 0.0, -cos(a)) * 3.0))
			if left <= 0.0:
				_seen_at = Vector3.INF
				_next_step()
		&"try", &"take":
			left -= delta
			if left <= 0.0:
				if doing == &"take":
					loaded = true
					goes = &"carry"
					has_it.emit()
				_next_step()
		&"run":
			if not is_walking():
				doing = &"gone"
				_vanish()
				return
	if doing in [&"caught", &"gone", &"wait"]:
		return
	_mind_people(delta)


## Out of here: over the edge with a splash, or round the corner.
func _vanish() -> void:
	if global_position.y < 1.6 and Sea.height_at(global_position.x, global_position.z) > global_position.y - 1.6 and _over_water():
		Bits.splash(self, Vector3(global_position.x, Sea.height_at(global_position.x, global_position.z), global_position.z), 1.6)
		WorldSounds.play_at(&"splash_big", global_position, -6.0)
	hide()
	away.emit()


func _over_water() -> bool:
	var ask := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.7, 1 | 2 | 16)
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


# ---------------------------------------------------------------- who is that?

func _mind_people(delta: float) -> void:
	_until_ray -= delta
	var most := 0.0
	var who_most: Player = null
	for who in people:
		if not is_instance_valid(who) or who.needs.health <= 0.0:
			continue
		if doing == &"run" and Vector2(who.global_position.x - global_position.x, who.global_position.z - global_position.z).length() < GRABS and absf(who.global_position.y - global_position.y) < 1.5:
			catch(who)
			return
		var much := notices(who)
		if much > most:
			most = much
			who_most = who
	if _until_ray <= 0.0:
		_until_ray = 0.2
	if doing == &"run":
		return
	if most > 0.0:
		_calm = 0.0
		var before := alarm
		alarm = minf(alarm + most * delta, 1.0)
		if alarm >= WARY and before < WARY and not is_busy():
			_seen_at = _in_my_frame(who_most.global_position)
			steps.push_front({"do": &"walk", "for": 0.0, "way": way.slice(_next), "at": Vector3.INF, "speed": fast})
			way.clear()
			_next = 0
			doing = &"look"
			left = 2.2
			_until_look = 0.0
			WorldSounds.play_at(&"gasp", global_position + Vector3.UP * 1.5, -20.0, 1.1)
		if alarm >= 1.0:
			bolt(who_most)
	else:
		_calm += delta
		if _calm > 0.6:
			alarm = maxf(alarm - 0.22 * delta, 0.0)


func _in_my_frame(at: Vector3) -> Vector3:
	return on.to_local(at) if is_instance_valid(on) else at


## Is somebody down behind something, and still?
func is_hidden(who: Player) -> bool:
	if not who.crouching:
		return false
	for h in hides:
		if Vector2(h.x - who.global_position.x, h.z - who.global_position.z).length() < 1.3 and absf(h.y - who.global_position.y) < 1.5:
			return true
	return false


static func has_light(who: Player) -> bool:
	for n in who.find_children("*", "HeadTorch", true, false):
		return bool(n.get(&"lit"))
	return false


## How much of somebody they notice in a second.
func notices(who: Player) -> float:
	var eye := global_position + Vector3.UP * 1.6
	var to := who.camera.global_position - eye
	var far := to.length()
	if far > SEES * 1.5:
		return 0.0
	var quick := Vector2(who.velocity.x, who.velocity.z).length()
	if who.ship and who.mode == Player.Mode.WALK:
		quick = maxf(quick - Vector2(who.ship.velocity.x, who.ship.velocity.y).length(), 0.0)
	var much := 0.0
	var ahead := -global_basis.z.dot(to / maxf(far, 0.01))
	var lit := has_light(who)
	if ahead > 0.3 and (lit or not is_hidden(who) or quick > 0.9) and _can_see(who, eye):
		var glow := 1.0 if lit else 0.0
		much += (1.0 - smoothstep(2.0, SEES * (1.0 + 0.5 * glow), far)) * smoothstep(0.3, 0.75, ahead) * (0.35 if who.crouching else 1.0) * (0.45 if quick < 0.4 else 1.0) * (2.0 + 2.5 * glow)
	if quick > 3.0 and not who.crouching:
		much += (1.0 - smoothstep(3.0, 10.0, far)) * 1.5
	elif quick > 1.0 and not who.crouching:
		much += (1.0 - smoothstep(1.6, 5.0, far)) * 0.9
	elif quick > 0.5:
		much += (1.0 - smoothstep(0.7, 1.8, far)) * 0.6
	return much * (0.42 if is_busy() else 1.0) # with their head in a locker


func _can_see(who: Player, eye: Vector3) -> bool:
	if _until_ray <= 0.0 or not _clear_line.has(who):
		var ask := PhysicsRayQueryParameters3D.create(eye, who.camera.global_position, 1 | 2 | 16)
		_clear_line[who] = get_world_3d().direct_space_state.intersect_ray(ask).is_empty()
	return _clear_line[who]


## Off, along whatever way is free.
func bolt(by: Player) -> void:
	if doing in [&"run", &"caught", &"gone"]:
		return
	_by = by
	alarm = 1.0
	doing = &"run"
	steps.clear()
	act = &"stand"
	var points: Array[Vector3] = []
	if out_by.is_valid():
		points.assign(out_by.call())
	walk(points, RUNS_LOADED if loaded else RUNS)
	goes = &"carry" if loaded else &"walk"
	if lamp:
		lamp.hide()
	WorldSounds.play_at(&"lantern_off", global_position + Vector3.UP, -10.0)
	WorldSounds.play_at(&"footsteps_run", global_position, -8.0)
	bolted.emit(by)


## Somebody has them by the collar.
func catch(who: Player) -> void:
	if doing in [&"caught", &"gone"]:
		return
	_by = who
	doing = &"caught"
	steps.clear()
	way.clear()
	_next = 0
	act = &"stand"
	turn_to(_in_my_frame(who.global_position))
	who.shake(0.3)
	Feel.play(who, &"bump", 0.8)
	WorldSounds.play_at(&"gasp", global_position + Vector3.UP * 1.5, -8.0, 1.1)
	caught.emit(who)


func prompt(_who: Player) -> String:
	return "Hand them over to the watch" if doing == &"caught" else "Grab them"


func usable(_who: Player) -> bool:
	return is_about() and visible and not (doing == &"caught" and handed_over.get_connections().is_empty())


func use(who: Player) -> void:
	if doing == &"caught":
		handed_over.emit(who)
	else:
		catch(who)
