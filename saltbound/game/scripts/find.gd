class_name Find
extends Carried
## Something worth finding: a treasure, or the chest it came in. It lies dead still where it was hidden until somebody takes
## it up, and again once it has come to rest on land or on the bottom, so that nothing small can slip through a floor or roll away.

const QUIET := 0.8 ## seconds it has to lie still before it rests

var resting := false

var _quiet := 0.0
var _until_look := 0.0


func _init() -> void:
	super()
	precious = true


## Puts it down here for good, without letting it fall.
func lie_here(at: Transform3D) -> void:
	state = State.LOOSE
	global_transform = at
	resting = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func taken(who: Player) -> void:
	resting = false
	super(who)


## One that was resting when it was saved goes back to resting. One that somebody lets go of falls.
func let_go(at: Transform3D, speed: Vector3) -> void:
	var stay := resting and holder == null
	super(at, speed)
	resting = false
	_quiet = 0.0
	if stay:
		lie_here(at)


func _physics_process(delta: float) -> void:
	if resting:
		_until_look -= delta
		if _until_look <= 0.0:
			_until_look = randf_range(1.5, 2.5)
			if not _held_up():
				let_go_from_rest()
		return
	super(delta)
	if state != State.LOOSE or not is_inside_tree():
		return
	var still := linear_velocity.length() < 0.10 and angular_velocity.length() < 0.5
	_quiet = _quiet + delta if still and get_colliding_bodies().any(func(b: Node) -> bool: return b is StaticBody3D and not b is Ship) else 0.0
	if _quiet > QUIET:
		lie_here(global_transform)


## What it lay on has gone.
func let_go_from_rest() -> void:
	resting = false
	let_go(global_transform, Vector3.ZERO)


## Is there still something under it? One that was hidden by hand may sit a little above the floor, or half in it.
func _held_up() -> bool:
	if not is_inside_tree():
		return true
	var reach := maxf(size.x, maxf(size.y, size.z)) * 0.5 + 0.45
	var from := global_position + Vector3.UP * 0.15
	var ask := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (reach + 0.15), 1 | 2 | 32, [get_rid()])
	ask.hit_from_inside = true
	return not get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


func pack() -> Dictionary:
	return {"rests": resting}


func unpack(d: Dictionary) -> void:
	resting = Saves.yes(d, "rests")
