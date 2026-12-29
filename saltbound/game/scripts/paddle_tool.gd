class_name PaddleTool
extends HandTool
## A long paddle. Hold the button and it finds the nearest water in front of you or beside you, goes in, and pulls the raft
## the way you look. The raft is pushed where the blade is, so where you stand decides how it turns. The other button
## paddles backwards. Look at sand or a rock within reach and it shoves you off instead. Two people in time go faster.

const STROKE := 1.25 ## seconds from one dip to the next
const DIPS := 0.24 ## the parts of a stroke: from here the blade is in the water
const LIFTS := 0.68 ## and here it comes out
const PUSH := 655.0 ## newtons, on average while the blade is in the water
const SHOVE := 1150.0 ## the same against something solid
const TOGETHER := 0.22 ## seconds. Two dips closer than this help each other
const FARTHEST := 1.25 ## how far in front of you the blade can go in
const LONG := 2.235 ## from the upper hand to the end of the blade
const APART := 0.86 ## from one hand to the other

var side := 1.0 ## 1 while you paddle on your right, -1 on your left
var pulling := false
var began := -99.0 ## when the blade last went in

var _clock := -1.0 # where you are in a stroke, or below 0 between strokes
var _in := Vector2.ZERO # where the blade goes in and comes out, in metres to the right of you and ahead of you
var _out := Vector2.ZERO
var _way := 1.0 # 1 pulls the raft ahead, -1 pushes it back
var _solid := false # there is ground or rock to push against
var _target := Vector3.ZERO # which spot that is
var _help := 1.0
var _busy := 0.0 # 0 is just holding it, 1 is paddling
var _slid := 0.0 # how far the right hand has moved up the shaft, for paddling on the left
var _until_word := 0.0
var _wet := false
var _swirl := 0
var _ages: Array[float] = [9.0, 9.0, 9.0, 9.0]

@onready var _model: Node3D = $"../Right/PaddleInHand"
@onready var _idle: Node3D = _model.get_node("Idle")
@onready var _real: Node3D = _model.get_node("Real")


func _ready() -> void:
	add_to_group(&"paddles")
	process_priority = 11
	for i in 4:
		var s := get_node("Swirl%d" % (i + 1)) as MeshInstance3D
		s.top_level = true
		s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		s.material_override = s.material_override.duplicate()
		s.layers = 1 # everyone sees what the paddle does to the water


func work(delta: float) -> void:
	var c := player.controls
	_until_word -= delta
	var ahead := c.held(&"use_tool")
	var back := c.held(&"aim")
	if _clock < 0.0:
		if (ahead or back) and player.hands.ready_to_use():
			_begin(-1.0 if back and not ahead else 1.0)
		return
	if player.ship == null:
		put_away()
		return
	var before := _clock
	_clock += delta / STROKE
	player.ship.steered()
	if before < DIPS and _clock >= DIPS:
		_dip()
	pulling = _clock >= DIPS and _clock < LIFTS
	if pulling:
		var k := (_clock - DIPS) / (LIFTS - DIPS)
		var force := (SHOVE if _solid else PUSH) * _help * sin(k * PI) * 1.5708 * player.needs.pace()
		var at := _blade(_clock)
		player.ship.push(Vector3(at.x, player.ship.global_position.y - 0.42, at.z), _ahead() * force * _way)
	elif before < LIFTS and _clock >= LIFTS:
		var at := _blade(_clock)
		if not _solid:
			Bits.splash(self, Vector3(at.x, Sea.height_at(at.x, at.z), at.z), 0.12)
	if _clock >= 1.0:
		if ahead or back:
			_begin(-1.0 if back and not ahead else 1.0)
		else:
			_clock = -1.0


func put_away() -> void:
	_clock = -1.0
	pulling = false


func _begin(way: float) -> void:
	_clock = -1.0
	pulling = false
	if player.ship == null:
		_tell("The paddle is for the raft. Climb aboard")
		return
	_way = way
	_solid = false
	if not _find_ground() and not _find_water():
		_tell("Go to the edge, where the paddle can reach the water")
		return
	_clock = 0.0


func _tell(words: String) -> void:
	if _until_word <= 0.0:
		_until_word = 4.0
		player.say(words, 3.0)


## The way you look, level, in the world.
func _ahead() -> Vector3:
	return player.camera.global_basis.x.cross(Vector3.UP).normalized() * -1.0


## Is there sand or rock where you look, close enough to push against?
func _find_ground() -> bool:
	var eyes := player.camera.global_position
	var to := eyes - player.camera.global_basis.z * 2.9
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, to, 1 | 2 | Player.GROUND, [player.get_rid()]))
	if hit.is_empty() or hit.collider is Ship:
		return false
	_target = hit.position
	_solid = true
	_way = -1.0 # it pushes you away from there
	var flat := _target - player.global_position
	var a := _ahead()
	_in = Vector2(flat.dot(a.cross(Vector3.UP)), clampf(flat.dot(a), 0.4, 1.9))
	_out = _in
	side = 1.0 if _in.x >= -0.1 else -1.0
	return true


## Looks for the longest pull through open water, in front of you first and then to your sides.
func _find_water() -> bool:
	var ship := player.ship
	var a := _ahead()
	var right := a.cross(Vector3.UP)
	var best := 0.12
	for aside: float in [0.28, 0.55, 0.80, 1.0]:
		for s: float in [side, -side]:
			var first := -1.0
			var last := -1.0
			var f := FARTHEST
			while f > -0.35:
				var p := ship.to_local(player.global_position + a * f + right * aside * s)
				if ship.deck.covers(p, 0.09):
					if first > -1.0:
						break
				elif first < 0.0 and f < 0.3:
					break
				else:
					if first < 0.0:
						first = f
					last = f
					if first - last >= 0.95:
						break
				f -= 0.1
			var good := first - last - aside * 0.45 - (0.08 if s != side else 0.0)
			if first > 0.0 and first - last > 0.25 and good > best:
				best = good
				_in = Vector2(aside * s, first)
				_out = Vector2(aside * s, last)
	if best <= 0.12:
		return false
	side = signf(_in.x)
	if _way < 0.0: # backwards: in behind and pushed ahead
		var swap := _in
		_in = _out
		_out = swap
	return true


## The blade goes in. If a friend dips at the same time you both pull better.
func _dip() -> void:
	began = Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	_help = 1.0
	for other: PaddleTool in get_tree().get_nodes_in_group(&"paddles"):
		if other != self and other._clock >= 0.0 and other.player.ship == player.ship and began - other.began < TOGETHER:
			_help = 1.18
			other._help = 1.18
	var at := _blade(_clock)
	var top := Vector3(at.x, Sea.height_at(at.x, at.z), at.z)
	if _solid:
		WorldSounds.play_at(&"scrape", _target, -17.0, 1.2)
		player.controls.rumble(0.35, 0.35, 0.15)
		return
	WorldSounds.play_at(&"paddle", top, -10.0 if _help == 1.0 else -8.0)
	Bits.splash(self, top, 0.3)
	player.controls.rumble(0.2, 0.05, 0.12)
	var s := get_node("Swirl%d" % (_swirl + 1)) as MeshInstance3D
	_ages[_swirl] = 0.0
	s.global_transform = Transform3D(Basis(Vector3.UP, atan2(-_ahead().x, -_ahead().z)), top)
	_swirl = (_swirl + 1) % 4


# ---------------------------------------------------------------- where the paddle is

## The end of the blade at some moment of the stroke, in the world.
func _blade(t: float) -> Vector3:
	var a := _ahead()
	var right := a.cross(Vector3.UP)
	var from := player.global_position
	var up := 0.30
	var spot := _in
	if t < DIPS:
		spot = _in
		up = lerpf(0.30, -0.34, smoothstep(DIPS - 0.12, DIPS + 0.02, t))
		if _clock >= 0.0 and t < DIPS - 0.10:
			spot = _out.lerp(_in, smoothstep(0.0, DIPS - 0.10, t) * 0.4 + 0.6)
	elif t < LIFTS:
		var k := (t - DIPS) / (LIFTS - DIPS)
		spot = _in.lerp(_out, smoothstep(-0.1, 1.1, k))
		up = -0.34
	else:
		var k := (t - LIFTS) / (1.0 - LIFTS)
		spot = _out.lerp(_in, 0.6 * smoothstep(0.35, 1.0, k))
		up = lerpf(-0.34, 0.30, smoothstep(0.0, 0.45, k))
	var p := from + right * spot.x + a * spot.y
	if _solid:
		var hold := _target + Vector3.UP * 0.02
		return hold.lerp(hold - a * 0.5 + Vector3.UP * 0.4, 1.0 - smoothstep(0.0, DIPS, t) if t < DIPS else smoothstep(LIFTS, 1.0, t))
	p.y = Sea.height_at(p.x, p.z) + up
	return p


## The whole paddle in the world: its lower hand is at the middle, the blade along +z and its flat side towards you.
func _held_at(t: float) -> Transform3D:
	var a := _ahead()
	var right := a.cross(Vector3.UP)
	var k := clampf((t - DIPS) / (LIFTS - DIPS), 0.0, 1.0)
	var push := smoothstep(0.0, 1.0, k) * (1.0 - smoothstep(LIFTS, 1.0, t)) * _way
	var top := player.camera.global_position + right * (0.06 * side) + a * (0.36 + 0.16 * push) + Vector3.DOWN * (0.20 + 0.06 * push)
	var along := (_blade(t) - top).normalized()
	var flat := (a - along * a.dot(along)).normalized()
	return Transform3D(Basis(flat.cross(along), flat, along), top + along * APART)


func pose() -> Array[Transform3D]:
	var low := Transform3D(Basis.IDENTITY, Vector3(0.25, -0.30, -0.36))
	low.basis = Basis.looking_at(Vector3(-0.16, 0.42, 0.88), Vector3(0.3, 1.0, 0.2)) # just holding it, with the blade low in front of you
	var held := low
	if _busy > 0.001 and player.ship:
		var eyes := player.camera.global_transform
		held = low.interpolate_with((eyes.affine_inverse() * _held_at(maxf(_clock, 0.0))).orthonormalized(), smoothstep(0.0, 1.0, _busy))
	_model.position.z = _slid
	var gap := lerpf(0.42, APART, _busy)
	return [held * Transform3D(Basis.IDENTITY, Vector3(0, 0, -_slid)), held * Transform3D(Basis.IDENTITY, Vector3(0, 0, _slid - gap))]


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


func _process(delta: float) -> void:
	var on := _clock >= 0.0 and player.hands.shows(&"paddle")
	_busy = move_toward(_busy, 1.0 if on else 0.0, delta * 5.0)
	_slid = move_toward(_slid, APART if side < 0.0 and _busy > 0.0 else 0.0, delta * 4.5)
	_real.visible = _busy > 0.35 # so that the sea can cover the blade
	_idle.visible = not _real.visible
	for i in 4:
		var s := get_node("Swirl%d" % (i + 1)) as MeshInstance3D
		_ages[i] += delta / 2.6
		s.visible = _ages[i] < 1.0
		if s.visible:
			(s.material_override as ShaderMaterial).set_shader_parameter(&"age", _ages[i])
