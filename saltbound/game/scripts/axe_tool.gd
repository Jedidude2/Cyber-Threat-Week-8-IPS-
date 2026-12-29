class_name AxeTool
extends HandTool
## The axe. Click to swing, or hold the button and it finds its own rhythm. The blade goes in where you look, sticks there for
## a moment, and has to be worked free. Miss, and it carries on past.
##
## Whatever can be chopped is in the group "choppable" and has two functions:
##   axe_finds(from, look, reach, spare) -> {} or {"far", "at", "out", ...}   where a look meets it
##   chop(who, that, hard) -> {"before", "through"}                           one blow. How deep the cut was, how far through it is now

enum Phase { READY, WIND, SWING, STUCK, FREE, MISS, BACK }

const LASTS: Array[float] = [0.0, 0.26, 0.125, 0.06, 0.23, 0.30, 0.26] ## seconds of each
const REACH := 2.1 ## metres from your eyes
const EDGE := Vector3(0.0, -0.1505, -0.607) ## the middle of the cutting edge, measured from where the left hand holds
const NEAREST := 0.86
const FURTHEST := 1.22

var phase := Phase.READY
var blows := 0 ## for telling one kind of blow from the other, and for the test

@onready var in_hand: Node3D = $"../Right/AxeInHand"
@onready var mark: MeshInstance3D = $Mark

var _t := 0.0
var _target := {}
var _steep := true
var _from := Transform3D.IDENTITY
var _from_slide := 0.3
var _at := Transform3D.IDENTITY # the axe now, measured from the eyes. Its middle is where the left hand holds
var _shown_at := Transform3D.IDENTITY # the same, without the way your hands sway
var _slide := 0.30 # how far up the handle the right hand is
var _stuck := Transform3D.IDENTITY # the axe in the wood, in the world
var _wood := Vector4(0, 0, 1, 1000) # everything past this is inside the wood
var _wood_point := Vector3.ZERO
var _wood_way := Vector3.ZERO
var _in_wood := false
var _paints: Array[ShaderMaterial] = []
var _told_fall := false
var _told_marks := false


func _ready() -> void:
	process_priority = 9 # after the camera, and before the hands
	mark.top_level = true
	mark.hide()
	for m: MeshInstance3D in in_hand.find_children("*", "MeshInstance3D", true, false): # each person has an axe of their own
		m.material_override = m.material_override.duplicate()
		_paints.append(m.material_override as ShaderMaterial)
	_at = _rest()
	_shown_at = _at


func grips() -> Array[StringName]:
	return [&"fist", &"hold"] # you see into the upper hand, so it has to be closed tight


func pose() -> Array[Transform3D]:
	return [_shown_at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -_slide)), _shown_at]


func put_away() -> void:
	_go(Phase.BACK if phase != Phase.READY else Phase.READY)
	_in_wood = false
	mark.hide()


# ---------------------------------------------------------------- where the axe is, measured from the eyes

## at: the left hand. handle: the way from there to the head. edge: the way the blade looks.
static func axe(at: Vector3, handle: Vector3, edge: Vector3) -> Transform3D:
	var z := -handle.normalized()
	var y := -(edge - z * edge.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)


func _rest() -> Transform3D:
	return axe(Vector3(0.02, -0.335, -0.40), Vector3(0.40, 0.36, -0.84), Vector3(-0.45, -0.80, -0.35))


func _raised() -> Transform3D:
	return axe(Vector3(0.13, -0.10, -0.40), Vector3(0.42, 0.66, 0.40), Vector3(-0.40, 0.20, -0.85))


## With the edge in the middle of the picture, this far away.
func _landed(far: float) -> Transform3D:
	var a := axe(Vector3.ZERO, Vector3(0.10, 0.60, -0.80), Vector3(-0.62, -0.58, -0.50)) if _steep else axe(Vector3.ZERO, Vector3(0.26, 0.74, -0.62), Vector3(-0.72, -0.10, -0.68))
	a.origin = Vector3(0, 0, -clampf(far, NEAREST, FURTHEST)) - a.basis * EDGE
	return a


func _past() -> Transform3D:
	return axe(Vector3(-0.20, -0.38, -0.44), Vector3(-0.42, -0.34, -0.84), Vector3(-0.55, -0.60, 0.50))


# ---------------------------------------------------------------- working

func work(delta: float) -> void:
	var c := player.controls
	_t += delta
	if phase in [Phase.READY, Phase.BACK]:
		_target = _find()
		_show_mark()
		if (phase == Phase.READY or _t > 0.10) and player.hands.ready_to_use() and (c.take(&"use_tool", 0.25) or c.held(&"use_tool")):
			_wind_up()
			return
	if phase == Phase.READY or _t < LASTS[phase]:
		return
	match phase:
		Phase.WIND:
			_go(Phase.SWING)
			player.sounds.play("axe_swing", -13.0, 0.06)
			_target = _find()
		Phase.SWING:
			_strike()
		Phase.STUCK:
			_go(Phase.FREE)
		Phase.FREE, Phase.MISS:
			_in_wood = false
			if c.take(&"use_tool", 0.35) or c.held(&"use_tool"):
				_wind_up()
			else:
				_go(Phase.BACK)
		Phase.BACK:
			_go(Phase.READY)


func _go(to: Phase) -> void:
	phase = to
	_t = 0.0
	_from = _at
	_from_slide = _slide


func _wind_up() -> void:
	_go(Phase.WIND)
	_steep = blows % 2 == 0
	mark.hide()
	if Flinch.of(player): # you draw back a little first
		Flinch.of(player).kick(Vector3(0.22, -0.20, -0.16), -0.10)


## The nearest thing in front of you that an axe can cut.
func _find() -> Dictionary:
	var from := player.camera.global_position
	var look := -player.camera.global_basis.z
	var best := {}
	for spare: float in [0.0, 0.11]: # a near miss still counts, if nothing better is there
		for n in get_tree().get_nodes_in_group(&"choppable"):
			var hit: Dictionary = n.call(&"axe_finds", from, look, REACH, spare)
			if not hit.is_empty() and (best.is_empty() or hit.far < best.far):
				best = hit
				best["what"] = n
		if not best.is_empty():
			break
	if not best.is_empty():
		var wall := _wall(maxf(best.far - 0.2, 0.05))
		if not wall.is_empty() and wall.collider != best.what:
			return {}
	return best


func _wall(reach: float) -> Dictionary:
	var from := player.camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * reach, 1 | 2, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _show_mark() -> void:
	mark.visible = _target.has("mark") and phase == Phase.READY
	if mark.visible:
		var at: Transform3D = _target.mark
		var wide: float = _target.wide
		mark.global_transform = Transform3D(at.basis.scaled_local(Vector3(wide * 1.04, wide * 1.04, wide * 1.04)), at.origin)
		if not _told_marks:
			_told_marks = true
			player.say("Chop it through at the marks to make logs", 5.0)


func _strike() -> void:
	blows += 1
	var from := player.camera.global_position
	var look := -player.camera.global_basis.z
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if n.call(&"touched_by", from, from + look * REACH, 0.28):
			n.call(&"hurt", player)
			Feel.play(player, &"chop", 0.9)
			player.shake(0.3)
			_go(Phase.MISS)
			return
	var found := _find()
	if not found.is_empty():
		_target = found
	elif not (_target.has("what") and is_instance_valid(_target.what)):
		_target = {}
	if _target.is_empty():
		_hit_nothing()
		return
	var done: Dictionary = _target.what.call(&"chop", player, _target, player.hands.edge(&"axe"))
	var through: float = done.through
	var at: Vector3 = done.get("at", _target.at)
	if done.has("clean"): # a bush: it goes right through
		_go(Phase.MISS)
		Feel.play(player, &"tap", 0.8)
		return
	_go(Phase.STUCK)
	if done.has("soft"):
		WorldSounds.play_at(&"chop", at, -13.0, 0.85)
	else:
		WorldSounds.play_at(&"chop", at, lerpf(-4.0, -9.0, through), lerpf(1.06, 0.92, through))
		if through > 0.25:
			WorldSounds.play_at(&"chop_deep", at, lerpf(-15.0, -3.5, clampf(through * 1.3, 0.0, 1.0)), lerpf(1.04, 0.90, through))
	# sharp at first, and deeper as the cut gets deeper
	Feel.play(player, &"chop", lerpf(0.55, 1.0, through))
	if through > 0.45:
		Feel.play(player, &"thud", through * 0.55)
	player.shake(0.10 + 0.22 * through)
	if Flinch.of(player):
		Flinch.of(player).kick(Vector3(-1.15, 0.62, 0.34) * lerpf(0.85, 1.25, through), 0.62)
	# the edge is as deep in the wood as this blow went. What is past the bottom of the old cut can't be seen
	var into: Vector3 = -(_target.out as Vector3)
	var bite := 0.030
	var cam := player.camera.global_transform
	var sunk := minf(float(done.before) + bite, 0.24)
	_stuck = cam * _landed(from.distance_to(at) + sunk)
	_wood_way = into
	_wood_point = _stuck * EDGE - into * bite
	_in_wood = true
	if not _told_fall and _target.what is Palm:
		_told_fall = true
		player.say("It falls away from the side you cut. Mind who is standing there", 5.0)


## Nothing to cut there. A rock or a deck stops it dead, sand and water don't.
func _hit_nothing() -> void:
	var from := player.camera.global_position
	var look := -player.camera.global_basis.z
	var wall := _wall(REACH - 0.25)
	_go(Phase.MISS)
	if not wall.is_empty():
		var body := wall.collider as CollisionObject3D
		var soft := body != null and body.collision_layer & Player.GROUND != 0
		if soft:
			WorldSounds.play_at(&"dig", wall.position, -20.0, 1.1)
			if Trees.of(self):
				Trees.of(self).litter.sand(wall.position, 6, 0.55)
		else:
			WorldSounds.play_at(&"knock", wall.position, -10.0, 0.72)
			if Flinch.of(player):
				Flinch.of(player).kick(Vector3(0.7, -0.3, 0.0), -0.3)
		Feel.play(player, &"dig" if soft else &"clunk", 0.8)
		return
	var to := from + look * REACH
	if from.y > Sea.height_at(from.x, from.z) and to.y < Sea.height_at(to.x, to.z):
		WorldSounds.play_at(&"splash_small", to, -18.0, 1.1)
		Bits.splash(self, Vector3(to.x, Sea.height_at(to.x, to.z), to.z), 0.4)


# ---------------------------------------------------------------- how it looks

func _process(_delta: float) -> void:
	if not player.hands.shows(&"axe"):
		mark.hide()
		return
	var step := 1.0 / Engine.physics_ticks_per_second
	var t := maxf(_t + (Engine.get_physics_interpolation_fraction() - 1.0) * step, 0.0)
	var u := clampf(t / maxf(LASTS[phase], 0.001), 0.0, 1.0)
	var eyes := player.camera.global_transform.affine_inverse()
	match phase:
		Phase.READY:
			_at = _rest()
			_slide = 0.30
		Phase.WIND:
			var k := smoothstep(0.0, 1.0, u)
			_at = _from.interpolate_with(_raised(), k)
			_slide = lerpf(_from_slide, 0.43, k)
		Phase.SWING:
			var k := pow(u, 1.9) # faster and faster until it hits
			var far: float = _target.far if _target.has("far") else 1.1
			_at = _from.interpolate_with(_landed(far + 0.02), k)
			_slide = lerpf(_from_slide, 0.14, smoothstep(0.0, 1.0, u))
		Phase.STUCK:
			_at = eyes * _stuck
			_slide = 0.13
		Phase.FREE:
			# Rock it, and it comes out.
			var rock := sin(u * TAU * 1.5) * 0.085 * (1.0 - smoothstep(0.30, 0.62, u))
			var pull := smoothstep(0.42, 1.0, u)
			var tip := _stuck * EDGE
			var turned := Transform3D(Basis(_stuck.basis.x, rock), Vector3.ZERO)
			var a := Transform3D(Basis.IDENTITY, tip) * turned * Transform3D(Basis.IDENTITY, -tip) * _stuck
			a.origin += (a.basis.y * 0.20 - a.basis.z * -0.03) * pull
			_at = eyes * a
			_slide = lerpf(0.13, 0.27, pull)
		Phase.MISS:
			var k := 1.0 - pow(1.0 - u, 2.4)
			_at = _from.interpolate_with(_past(), k)
			_slide = lerpf(_from_slide, 0.12, k)
		Phase.BACK:
			var k := smoothstep(0.0, 1.0, u)
			_at = _from.interpolate_with(_rest(), k)
			_slide = lerpf(_from_slide, 0.30, k)
	_at = _at.orthonormalized()
	_shown_at = player.hands.transform.affine_inverse() * _at if phase in [Phase.STUCK, Phase.FREE] else _at # the wood doesn't sway with you
	var hold := pose()
	player.hands.right.transform = hold[0] # hands.gd follows its poses softly, which is too soft for an axe
	player.hands.left.transform = hold[1]
	in_hand.position = Vector3(0, 0, _slide)
	if _in_wood:
		var way := (eyes.basis * _wood_way).normalized()
		_wood = Vector4(way.x, way.y, way.z, way.dot(eyes * _wood_point))
	else:
		_wood = Vector4(0, 0, 1, 1000)
	for p in _paints:
		p.set_shader_parameter(&"wood_at", _wood)
