class_name Birds
extends Node3D
## Gulls, terns and small waders. They fly, glide, circle, land, walk, look about, and take off when something scares them.
##
## Birds.of(node).circle_over(point, 40.0)   a few come and circle there, and the terns dive. It shows where the fish are
## Birds.of(node).startle(point, 60.0)       something loud happened there, like a tree coming down
## Birds.of(node).mob(who, 14.0)             the gulls about here go for somebody. Nests do this, see gull_nest.gd
##
## Everything is drawn in a few goes, and the wings move in shaders/bird.gdshader. The shapes come from tools/make_birds.py.

enum Doing { FLY, HOVER, DIVE, LAND, STAND, WALK, MOB }

const GULL := 0
const TERN := 1
const WADER := 2
const AWAKE := 270.0 ## metres. Further than this from everyone they are not drawn and do nothing
const NEAR := 45.0 ## metres. Closer than this they have shadows
const PECK := 1.5 ## health lost when a gull gets you
const EACH := 8 ## how many turns it takes to let every bird think once

## speed: metres a second. flaps: beats a second. turn: radians a second. nerve: how close you can come before it leaves, in metres.
## lift: how high the middle of its body is above its feet. glide: seconds between bursts of flapping. stroll: metres a second on foot.
const KINDS: Array[Dictionary] = [
	{"speed": 8.2, "flaps": 2.6, "turn": 0.85, "nerve": 7.0, "lift": 0.200, "flap": Vector2(1.2, 2.8), "glide": Vector2(1.8, 5.5), "stroll": 0.42},
	{"speed": 7.6, "flaps": 3.4, "turn": 1.35, "nerve": 9.0, "lift": 0.132, "flap": Vector2(2.5, 6.0), "glide": Vector2(0.5, 1.6), "stroll": 0.22},
	{"speed": 9.5, "flaps": 7.0, "turn": 1.60, "nerve": 6.0, "lift": 0.1375, "flap": Vector2(1.5, 4.0), "glide": Vector2(0.3, 0.9), "stroll": 1.15},
]

## Where they live. birds: how many gulls, terns and waders. wide and high: the smallest and the biggest circle they fly, in metres.
const FLOCKS: Array[Dictionary] = [
	{"place": &"rocks", "birds": [15, 4, 0], "wide": Vector2(30, 46), "high": Vector2(8, 25)},
	{"place": &"sandbar", "birds": [3, 6, 5], "wide": Vector2(14, 34), "high": Vector2(5, 14)},
	{"place": &"home", "birds": [4, 2, 5], "wide": Vector2(26, 44), "high": Vector2(9, 20)},
	{"place": &"wreck", "birds": [4, 0, 0], "wide": Vector2(24, 44), "high": Vector2(12, 24)},
	{"place": &"arch", "birds": [8, 3, 0], "wide": Vector2(24, 40), "high": Vector2(14, 28)},
	{"place": &"", "birds": [3, 2, 0], "wide": Vector2(9, 16), "high": Vector2(6, 12)}, # these go where they are called, and drop in on the raft
]

@export var gull: Mesh
@export var tern: Mesh
@export var wader: Mesh
@export var rock_perches := PackedVector3Array() ## good places to stand on Gull rocks, in the world
@export var bar_perches := PackedVector3Array() ## and on the sandbar
@export var arch_perches := PackedVector3Array() ## and on the arch


class Flock:
	var place := &""
	var middle := Vector3.ZERO
	var wide := Vector2.ZERO
	var high := Vector2.ZERO
	var birds: Array[Bird] = []
	var perches := PackedVector3Array()
	var awake := false
	var until_call := 3.0
	var until_hunt := 20.0


class Bird:
	var kind := 0
	var flock: Flock
	var out := true # false when it is somewhere nobody can see
	var doing := Doing.FLY
	var at := Vector3.ZERO # the middle of its body when it flies, and its feet when it stands
	var yaw := 0.0
	var pitch := 0.0
	var bank := 0.0
	var turning := 0.0
	var pace := 0.0
	var rise := 0.0
	var size := 1.0
	var nerve := 7.0
	# what the shader wants to know
	var beat := 0.0
	var hard := 0.0
	var fold := 0.0
	var look := 0.0
	# its own circle
	var middle := Vector3.ZERO
	var wide := 14.0
	var height := 10.0
	var way := 1.0
	# clocks, in seconds
	var clock := 0.0 # until it wants something else
	var flaps := 0.0 # until it goes from flapping to gliding, or back
	var hurry := 0.0 # left of a take-off
	var fright := -1.0 # until it takes off in fright. Less than 0 is not frightened
	var glance := 0.0 # until it looks somewhere else
	var calling := 0.0
	var peck := 0.0
	var busy := 0.0 # left of the time it circles over something
	var angry := 0.0 # left of the time it goes for somebody
	var victim: Player = null
	var owed := 0.0 # time it has not moved yet
	# and the rest
	var flapping := true
	var look_to := 0.0
	var head_for := 0.0 # which way it wants to face
	var scare := Vector3.ZERO
	var spot := Vector3.ZERO # where it stands, or wants to. Measured from "on" if there is one
	var on: Node3D = null # something under it that moves
	var ground := 0.0


class Person:
	var at := Vector3.ZERO
	var nerve := 1.0 # how frightening they are


var _flocks: Array[Flock] = []
var _all: Array[Bird] = []
var _people: Array[Person] = []
var _drawn: Array[MultiMesh] = [] # three close up, then three far off
var _clock := 0.0
var _fled := false # from a storm
var _frame := 0
var _turn := 0
var _until_visit := 35.0


static func of(node: Node) -> Birds:
	return node.get_tree().get_first_node_in_group(&"birds") as Birds


func _enter_tree() -> void:
	add_to_group(&"birds")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var many := [0, 0, 0]
	for plan in FLOCKS:
		var f := Flock.new()
		f.place = plan.place
		if f.place != &"":
			var at: Vector2 = Places.ALL[f.place].at
			f.middle = Vector3(at.x, 0.0, at.y)
		f.wide = plan.wide
		f.high = plan.high
		f.until_call = randf_range(2.0, 8.0)
		f.perches = {&"rocks": rock_perches, &"sandbar": bar_perches, &"arch": arch_perches}.get(f.place, PackedVector3Array())
		_flocks.append(f)
		for kind in 3:
			for i: int in plan.birds[kind]:
				var b := Bird.new()
				b.kind = kind
				b.flock = f
				b.out = f.place != &""
				b.size = randf_range(0.92, 1.08)
				b.nerve = KINDS[kind].nerve * randf_range(0.75, 1.3)
				f.birds.append(b)
				_all.append(b)
				many[kind] += 1
	for far in 2:
		for kind in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true # without colours of its own, the browser version would paint each bird with the numbers for its wings
			mm.use_custom_data = true
			mm.mesh = [gull, tern, wader][kind]
			mm.instance_count = many[kind]
			for i: int in many[kind]:
				mm.set_instance_color(i, Color.WHITE)
			mm.visible_instance_count = 0
			_drawn.append(mm)
			var m := MultiMeshInstance3D.new()
			m.name = "%s%s" % [["Gulls", "Terns", "Waders"][kind], "Far" if far else "Near"]
			m.multimesh = mm
			m.material_override = mm.mesh.surface_get_material(0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			m.custom_aabb = AABB(Vector3(-600, -10, -600), Vector3(1200, 120, 1200))
			add_child(m)
	_see_people()


# ---------------------------------------------------------------- for everyone else

## Brings a few birds to circle over a spot for a while. The terns among them dive there.
func circle_over(point: Vector3, seconds := 40.0) -> void:
	var near: Array[Bird] = []
	for b in _all:
		if b.out and b.flock.awake and b.doing == Doing.FLY and b.busy <= 0.0 and b.kind != WADER and b.at.distance_to(point) < 140.0:
			near.append(b)
	near.sort_custom(func(a: Bird, c: Bird) -> bool: return a.at.distance_squared_to(point) < c.at.distance_squared_to(point))
	near = near.slice(0, 5)
	if near.size() < 4:
		for b in _flocks[-1].birds:
			if not b.out and near.size() < 5:
				_bring(b, point)
				near.append(b)
	for b in near:
		b.busy = seconds + randf_range(0.0, 6.0)
		b.middle = Vector3(point.x, 0.0, point.z)
		b.wide = randf_range(4.0, 10.0)
		b.height = maxf(point.y, 0.0) + (randf_range(4.5, 7.0) if b.kind == TERN else randf_range(6.0, 10.0))
		b.clock = randf_range(2.0, 6.0)


## Something loud. Everything within reach of it takes off, the nearest ones first.
func startle(point: Vector3, reach := 40.0) -> void:
	var heard := false
	for b in _all:
		if not b.out or not b.flock.awake:
			continue
		var far := b.at.distance_to(point)
		if far > reach:
			continue
		heard = true
		if b.doing in [Doing.STAND, Doing.WALK]:
			_frighten(b, point, far / 90.0 + randf_range(0.0, 0.45))
		elif b.doing != Doing.DIVE:
			b.doing = Doing.FLY
			b.height = maxf(b.height, b.at.y + randf_range(3.0, 7.0))
			b.hurry = randf_range(0.5, 1.0)
			b.head_for = _away(point, b.at) + randf_range(-0.6, 0.6)
			b.clock = randf_range(15.0, 35.0)
	if heard:
		for f in _flocks:
			f.until_call = minf(f.until_call, randf_range(0.1, 0.5))


## Sends up to four gulls that are near somebody down at their head, again and again, until they have gone or it is over.
func mob(who: Player, seconds := 14.0) -> void:
	var near: Array[Bird] = _all.filter(func(b: Bird) -> bool: return b.kind == GULL and b.out and b.flock.awake and b.doing not in [Doing.DIVE, Doing.HOVER] and b.at.distance_to(who.global_position) < 60.0)
	near.sort_custom(func(a: Bird, c: Bird) -> bool: return a.at.distance_squared_to(who.global_position) < c.at.distance_squared_to(who.global_position))
	for b: Bird in near.slice(0, 4):
		if b.doing != Doing.MOB:
			if b.doing in [Doing.STAND, Doing.WALK]:
				_take_off(b, who.global_position)
			b.on = null
			b.doing = Doing.MOB
			b.clock = randf_range(0.8, 3.0)
		b.victim = who
		b.angry = maxf(b.angry, seconds + randf_range(0.0, 3.0))
	for f in _flocks:
		f.until_call = minf(f.until_call, 0.2)


## Every bird, for checks.
func all() -> Array[Bird]:
	return _all


## How many are standing about here. For checks.
func standing_near(point: Vector3, reach: float) -> int:
	return _all.filter(func(b: Bird) -> bool: return b.out and b.flock.awake and b.doing in [Doing.STAND, Doing.WALK] and b.at.distance_to(point) < reach).size()


func flying_near(point: Vector3, reach: float) -> int:
	return _all.filter(func(b: Bird) -> bool: return b.out and b.flock.awake and b.doing not in [Doing.STAND, Doing.WALK] and b.at.distance_to(point) < reach).size()


# ---------------------------------------------------------------- every frame: moving and drawing

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_clock += delta
	_frame += 1
	_see_people()
	_flee_the_storm()
	for f in _flocks:
		_wake(f)
	var many := [0, 0, 0, 0, 0, 0]
	for i in _all.size():
		var b := _all[i]
		if not b.out or not b.flock.awake:
			continue
		var far := _distance(b.at)
		b.owed += delta
		if far < 110.0 or (_frame + i) % 2 == 0:
			_move(b, b.owed)
			b.owed = 0.0
		var k := b.kind if far < NEAR else b.kind + 3
		var n: int = many[k]
		many[k] = n + 1
		_drawn[k].set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(b.pitch, b.yaw, b.bank)).scaled(Vector3.ONE * b.size), b.at))
		_drawn[k].set_instance_custom_data(n, Color(b.beat, b.hard, b.fold, b.look))
	for k in 6:
		_drawn[k].visible_instance_count = many[k]


func _move(b: Bird, delta: float) -> void:
	match b.doing:
		Doing.FLY:
			_fly(b, delta)
		Doing.HOVER:
			_hover(b, delta)
		Doing.DIVE:
			_dive(b, delta)
		Doing.LAND:
			_come_in(b, delta)
		Doing.MOB:
			_go_for(b, delta)
		_:
			_stand(b, delta)


func _forward(b: Bird) -> Vector3:
	return Vector3(-sin(b.yaw), 0.0, -cos(b.yaw))


## Round its own circle, up and down a little, in bursts of flapping with long glides between.
func _fly(b: Bird, delta: float) -> void:
	var k := KINDS[b.kind]
	var x := b.at.x - b.middle.x
	var z := b.at.z - b.middle.z
	var far := maxf(sqrt(x * x + z * z), 0.1)
	var inward := clampf((far - b.wide) / 7.0, -1.2, 2.5)
	var want := atan2(z / far * b.way + x / far * inward, -x / far * b.way + z / far * inward)
	var hurry := b.hurry > 0.0
	b.hurry -= delta
	if hurry: # straight up and away
		b.yaw = rotate_toward(b.yaw, b.head_for, delta * 6.5)
		b.turning = 0.0
	else:
		var most: float = k.turn * (1.0 + clampf(6.0 / b.wide - 0.4, 0.0, 0.8))
		b.turning = lerpf(b.turning, clampf(wrapf(want - b.yaw, -PI, PI) * 1.4, -most, most), 1.0 - exp(-2.6 * delta))
		b.yaw = wrapf(b.yaw + b.turning * delta, -PI, PI)
	var speed: float = k.speed * (1.35 if far > b.wide + 40.0 else (0.8 if b.wide < 9.0 else 1.0))
	b.pace = lerpf(b.pace, speed, 1.0 - exp(-(2.2 if hurry else 1.0) * delta))
	var climb := 2.7 if hurry else clampf((b.height + sin(_clock * 0.21 + b.nerve * 3.0) * minf(b.height * 0.12, 1.6) - b.at.y) * 0.45, -1.7, 1.3)
	b.rise = lerpf(b.rise, climb, 1.0 - exp(-(6.0 if hurry else 2.0) * delta))
	b.flaps -= delta
	if b.flaps <= 0.0:
		b.flapping = not b.flapping
		var long: Vector2 = k.flap if b.flapping else k.glide
		b.flaps = randf_range(long.x, long.y)
		if b.flapping and b.hard < 0.1:
			b.beat = 0.0
	b.hard = move_toward(b.hard, 1.15 if hurry else (0.85 if b.flapping or climb > 0.6 else 0.03), delta * (6.0 if hurry else 2.2))
	b.beat = fposmod(b.beat + delta * float(k.flaps) * (1.45 if hurry else 1.0), 1.0)
	b.fold = move_toward(b.fold, 0.0, delta * 2.6)
	b.pitch = lerpf(b.pitch, atan2(b.rise, maxf(b.pace, 2.5)) * 0.75 + (0.18 if hurry else 0.0), 1.0 - exp(-4.0 * delta))
	b.bank = lerpf(b.bank, clampf(atan(b.pace * b.turning / 9.8) * 1.15, -1.0, 1.0), 1.0 - exp(-4.0 * delta))
	b.look = lerpf(b.look, clampf(b.turning * 0.3, -0.35, 0.35), 1.0 - exp(-3.0 * delta))
	b.at += (_forward(b) * b.pace + Vector3.UP * b.rise) * delta
	b.busy -= delta


## Down at somebody's head with its wings up, a peck if it gets there, then up and round for another go.
func _go_for(b: Bird, delta: float) -> void:
	b.angry -= delta
	var gone := not is_instance_valid(b.victim) or b.victim.eyes_under or b.victim.global_position.distance_to(b.at) > 45.0
	if b.angry <= 0.0 or gone:
		b.doing = Doing.FLY
		b.victim = null
		b.hurry = 0.4
		b.head_for = b.yaw
		b.clock = randf_range(8.0, 25.0)
		if b.flock.place != &"":
			_own_circle(b)
		return
	var head := b.victim.camera.global_position + Vector3.UP * 0.12
	var again := b.clock > 0.0
	b.clock -= delta
	var goal := head
	if again:
		var a := _clock * 0.9 + b.nerve * 7.0
		goal += Vector3(cos(a) * 8.0, 4.2, sin(a) * 8.0)
	var gap := goal - b.at
	var level := Vector2(gap.x, gap.z).length()
	var most := 2.3 if again else 3.2
	b.turning = lerpf(b.turning, clampf(wrapf(atan2(-gap.x, -gap.z) - b.yaw, -PI, PI) * 3.0, -most, most), 1.0 - exp(-6.0 * delta))
	b.yaw = wrapf(b.yaw + b.turning * delta, -PI, PI)
	b.pace = lerpf(b.pace, 9.0 if again else 10.5, 1.0 - exp(-2.0 * delta))
	b.rise = lerpf(b.rise, clampf(gap.y / maxf(level, 1.0) * b.pace, -6.0, 3.6), 1.0 - exp(-5.0 * delta))
	b.at += (_forward(b) * b.pace + Vector3.UP * b.rise) * delta
	b.hard = move_toward(b.hard, 1.0 if again else 0.25, delta * 4.0)
	b.beat = fposmod(b.beat + delta * 3.6, 1.0)
	b.fold = move_toward(b.fold, 0.0 if again else 0.40, delta * 3.0) # feet first
	b.pitch = lerpf(b.pitch, atan2(b.rise, b.pace) * 0.8, 1.0 - exp(-5.0 * delta))
	b.bank = lerpf(b.bank, clampf(atan(b.pace * b.turning / 9.8), -1.1, 1.1), 1.0 - exp(-5.0 * delta))
	if again:
		return
	if gap.length() < 0.8:
		b.clock = randf_range(1.6, 3.2)
		b.victim.needs.harm(PECK, &"bite")
		b.victim.shake(0.22)
		b.victim.controls.rumble(0.5, 0.2, 0.10)
		WorldSounds.play_at(&"gull", b.at, -9.0, 1.12)
	elif level < 2.5 and gap.dot(_forward(b)) < 0.0: # it missed
		b.clock = randf_range(1.2, 2.4)
		if randf() < 0.4:
			WorldSounds.play_at(&"gull", b.at, -12.0, 1.08)


## Beating hard on one spot, looking down.
func _hover(b: Bird, delta: float) -> void:
	b.pace = lerpf(b.pace, 0.0, 1.0 - exp(-2.5 * delta))
	b.rise = lerpf(b.rise, sin(_clock * 5.0 + b.nerve) * 0.3, 1.0 - exp(-4.0 * delta))
	b.pitch = lerpf(b.pitch, 0.42, 1.0 - exp(-4.0 * delta))
	b.bank = lerpf(b.bank, 0.0, 1.0 - exp(-4.0 * delta))
	b.hard = move_toward(b.hard, 1.05, delta * 3.0)
	b.beat = fposmod(b.beat + delta * float(KINDS[b.kind].flaps) * 1.35, 1.0)
	b.at += (_forward(b) * b.pace + Vector3.UP * b.rise) * delta
	b.busy -= delta
	b.clock -= delta
	if b.clock <= 0.0:
		b.doing = Doing.DIVE
		b.rise = 0.0


## Nose first into the water, and straight out again.
func _dive(b: Bird, delta: float) -> void:
	b.pitch = lerpf(b.pitch, -1.25, 1.0 - exp(-7.0 * delta))
	b.fold = move_toward(b.fold, 0.66, delta * 3.0)
	b.hard = move_toward(b.hard, 0.0, delta * 5.0)
	b.rise -= 13.0 * delta
	b.at += (_forward(b) * 1.2 + Vector3.UP * b.rise) * delta
	b.busy -= delta
	if b.at.y > 0.6:
		return
	var sea := Sea.height_at(b.at.x, b.at.z)
	if b.at.y < sea:
		if _distance(b.at) < 60.0:
			WorldSounds.play_at(&"splash_small", b.at, -17.0, 1.25)
			Bits.splash(self, Vector3(b.at.x, sea, b.at.z), 0.55)
		b.at.y = sea
		b.doing = Doing.FLY
		b.rise = 2.0
		b.pace = 1.5
		b.hurry = 0.9
		b.head_for = b.yaw + randf_range(-0.8, 0.8)
		b.clock = randf_range(4.0, 9.0)


## Down to its perch: slower and slower, body up, legs down, beating backwards at the end.
func _come_in(b: Bird, delta: float) -> void:
	var k := KINDS[b.kind]
	if b.on and not is_instance_valid(b.on):
		_give_up(b)
		return
	var goal := _spot_now(b) + Vector3.UP * float(k.lift) * b.size
	var gap := goal - b.at
	var far := gap.length()
	if far < maxf(0.08, b.pace * delta * 1.1):
		b.doing = Doing.STAND
		b.clock = randf_range(18.0, 75.0)
		b.glance = 0.5
		b.pace = 0.0
		b.rise = 0.0
		b.ground = b.spot.y
		b.head_for = b.yaw
		return
	var level := Vector2(gap.x, gap.z).length()
	var line := gap + Vector3.UP * clampf((level - 2.0) * 0.16, 0.0, 3.0)
	if far > 0.8:
		var most := lerpf(4.5, float(k.turn) * 1.3, smoothstep(2.0, 12.0, far))
		b.turning = lerpf(b.turning, clampf(wrapf(atan2(-line.x, -line.z) - b.yaw, -PI, PI) * 3.0, -most, most), 1.0 - exp(-5.0 * delta))
		b.yaw = wrapf(b.yaw + b.turning * delta, -PI, PI)
	else:
		b.turning = 0.0
	b.pace = lerpf(b.pace, clampf(sqrt(far) * 2.1, 0.6, float(k.speed)), 1.0 - exp(-3.5 * delta))
	b.rise = lerpf(b.rise, clampf(line.y / maxf(level, 0.6) * b.pace, -3.0, 2.0), 1.0 - exp(-4.0 * delta))
	var flare := 1.0 - smoothstep(0.6, 5.5, far)
	var own := _forward(b) * b.pace + Vector3.UP * b.rise
	b.at += own.lerp(line.normalized() * b.pace, 1.0 - smoothstep(1.5, 9.0, far)) * delta
	b.pitch = lerpf(b.pitch, 0.62 * flare + atan2(b.rise, maxf(b.pace, 2.5)) * 0.6 * (1.0 - flare), 1.0 - exp(-5.0 * delta))
	b.bank = lerpf(b.bank, clampf(atan(b.pace * b.turning / 9.8), -0.9, 0.9) * (1.0 - flare), 1.0 - exp(-5.0 * delta))
	b.hard = move_toward(b.hard, maxf(0.95 * flare, 0.8 if b.rise > 0.5 else 0.04), delta * 3.0)
	b.beat = fposmod(b.beat + delta * float(k.flaps) * (1.0 + 0.5 * flare), 1.0)
	b.fold = move_toward(b.fold, 0.46 * (1.0 - smoothstep(1.2, 5.0, far)), delta * 1.3)
	b.look = lerpf(b.look, 0.0, 1.0 - exp(-4.0 * delta))
	b.clock -= delta
	if b.clock <= 0.0:
		_give_up(b)


func _stand(b: Bird, delta: float) -> void:
	var k := KINDS[b.kind]
	if b.on and not is_instance_valid(b.on):
		b.on = null
		b.spot = b.at
		_frighten(b, b.at + Vector3.DOWN, 0.0)
		return
	b.fold = move_toward(b.fold, 1.0, delta * 2.1)
	b.pitch = lerpf(b.pitch, 0.0, 1.0 - exp(-7.0 * delta))
	b.bank = lerpf(b.bank, 0.0, 1.0 - exp(-7.0 * delta))
	if b.doing == Doing.WALK:
		b.yaw = rotate_toward(b.yaw, b.head_for, delta * 4.0)
		b.spot += _forward(b) * float(k.stroll) * delta
		b.spot.y = move_toward(b.spot.y, b.ground, delta * 0.7)
		b.beat = fposmod(b.beat + delta * (4.6 if b.kind == WADER else 1.7), 1.0)
	elif b.fold >= 1.0:
		b.beat = 0.0
		if b.on == null:
			b.yaw = rotate_toward(b.yaw, b.head_for, delta * 1.5)
	else:
		b.beat = fposmod(b.beat + delta * float(k.flaps) * 1.3, 1.0)
	b.at = _spot_now(b) + Vector3.UP * float(k.lift) * b.size * (1.0 - smoothstep(0.42, 1.0, b.fold))
	b.glance -= delta
	if b.glance <= 0.0:
		b.glance = randf_range(0.5, 2.8)
		b.look_to = 0.0 if randf() < 0.35 else randf_range(-1.0, 1.0)
	b.look = move_toward(b.look, b.look_to, delta * 5.5)
	var bow := 0.0
	if b.calling > 0.0: # head down first, then thrown right back
		b.calling -= delta
		bow = 0.45 if b.calling > 1.15 else -0.26 + 0.07 * sin(b.calling * 32.0)
	elif b.peck > 0.0:
		b.peck -= delta
		bow = 0.95 * absf(sin(b.peck * (9.0 if b.kind == WADER else 4.0)))
	b.hard = move_toward(b.hard, bow, delta * (9.0 if b.fold >= 1.0 else 3.5))


func _spot_now(b: Bird) -> Vector3:
	return b.on.get_global_transform_interpolated() * b.spot if b.on else b.spot


# ---------------------------------------------------------------- now and then: thinking

func _physics_process(delta: float) -> void:
	_turn = (_turn + 1) % EACH
	for i in range(_turn, _all.size(), EACH):
		var b := _all[i]
		if b.out and b.flock.awake:
			_think(b, delta * EACH)
	if _turn == 0:
		for f in _flocks:
			if f.awake:
				_tend(f, delta * EACH)
		_until_visit -= delta * EACH
		if _until_visit <= 0.0:
			_until_visit = randf_range(70.0, 170.0)
			_visit()


func _think(b: Bird, delta: float) -> void:
	if b.doing == Doing.STAND or b.doing == Doing.WALK:
		if b.fright >= 0.0:
			b.fright -= delta
			if b.fright < 0.0:
				_take_off(b, b.scare)
			return
		var who := _closest(b.at)
		if who:
			var far := who.at.distance_to(b.at)
			if far < b.nerve * who.nerve:
				_frighten(b, who.at, randf_range(0.0, 0.2))
				return
			if far < b.nerve * who.nerve * 2.0: # it has seen you
				b.look_to = clampf(wrapf(_away(b.at, who.at) - b.yaw, -PI, PI) / 1.7, -1.0, 1.0)
				b.glance = 0.6
				b.clock = maxf(b.clock, 1.0)
				if b.doing == Doing.WALK and b.kind != WADER:
					b.doing = Doing.STAND
				if b.doing == Doing.STAND:
					return
		b.clock -= delta
		if b.doing == Doing.WALK:
			_mind_the_step(b)
		elif b.on == null and b.fold >= 1.0:
			_potter(b, delta)
		if b.clock <= 0.0:
			_take_off(b, b.at + Vector3(sin(b.yaw), 0.0, cos(b.yaw)))
		return
	if b.doing == Doing.LAND:
		var who := _closest(_spot_now(b))
		if who and who.at.distance_to(_spot_now(b)) < b.nerve * (0.5 if b.on else 0.8):
			_give_up(b)
	elif b.doing == Doing.FLY and b.hurry <= 0.0:
		b.clock -= delta
		if b.clock > 0.0:
			return
		if b.busy > 0.0:
			var out := Vector2(b.at.x - b.middle.x, b.at.z - b.middle.z).length()
			b.clock = randf_range(3.0, 8.0)
			if b.kind == TERN and out < b.wide + 5.0 and b.at.y > 3.0:
				b.doing = Doing.HOVER
				b.clock = randf_range(0.7, 2.0)
		elif b.flock.place == &"":
			_guest(b)
		else:
			_own_circle(b)
			_look_for_a_perch(b)


## Something to do while it stands: a few steps, or a peck at the sand.
func _potter(b: Bird, delta: float) -> void:
	if b.kind == WADER:
		if randf() < delta * 1.6:
			if randf() < 0.35:
				b.peck = randf_range(0.5, 1.6)
			else:
				_set_off(b)
	elif b.spot.y < 1.6 and randf() < delta * 0.13:
		if randf() < 0.4:
			b.peck = randf_range(0.6, 1.6)
		else:
			_set_off(b)
	elif randf() < delta * 0.05:
		b.head_for = b.yaw + randf_range(-1.6, 1.6)


func _set_off(b: Bird) -> void:
	b.doing = Doing.WALK
	b.head_for = b.yaw + randf_range(-1.2, 1.2)
	b.peck = 0.0
	b.busy = randf_range(0.8, 3.0) if b.kind == WADER else randf_range(1.0, 3.5) # how long it walks


## Keeps a walking bird on firm ground. A wader runs along the edge of the water.
func _mind_the_step(b: Bird) -> void:
	b.busy -= EACH / 60.0
	var ahead := b.spot + Vector3(-sin(b.head_for), 0.0, -cos(b.head_for)) * float(KINDS[b.kind].stroll) * 0.2
	var hit := _hit(ahead + Vector3.UP * 0.7, ahead + Vector3.DOWN * 0.5, 1)
	var good: bool = not hit.is_empty() and (hit.normal as Vector3).y > 0.86 and (hit.position as Vector3).y > (0.03 if b.kind == WADER else 0.22) and hit.collider is StaticBody3D
	if b.busy <= 0.0 or not good:
		b.doing = Doing.STAND
		b.busy = 0.0
		if not good:
			b.head_for = b.yaw + PI + randf_range(-0.7, 0.7)
		return
	b.ground = (hit.position as Vector3).y
	if b.kind == WADER:
		var n: Vector3 = hit.normal
		var down := Vector2(n.x, n.z)
		if down.length() > 0.02:
			var along := Vector2(-down.y, down.x).normalized() * b.way
			var way := along + down.normalized() * clampf((b.ground - 0.16) * 5.0, -1.2, 1.2)
			b.head_for = atan2(-way.x, -way.y)


## A frightened bird frightens the ones beside it.
func _frighten(b: Bird, from: Vector3, after: float) -> void:
	if b.fright >= 0.0:
		return
	b.fright = after
	b.scare = from
	b.look_to = clampf(wrapf(_away(b.at, from) - b.yaw, -PI, PI) / 1.7, -1.0, 1.0)
	b.glance = 1.0
	for other in b.flock.birds:
		if other != b and other.kind == b.kind and other.fright < 0.0 and other.doing in [Doing.STAND, Doing.WALK] and other.at.distance_to(b.at) < (14.0 if b.kind == WADER else 5.0):
			if b.kind == WADER or randf() < 0.75:
				other.fright = after + randf_range(0.1, 0.55)
				other.scare = from


## The way someone at "from" faces when they look at "to", as a yaw. Swap them round for the way away from it.
func _away(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _take_off(b: Bird, from: Vector3) -> void:
	var here := _spot_now(b)
	var way := _away(from, here)
	b.fright = -1.0
	b.head_for = way
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]: # not into a cliff
		var dir := Vector3(-sin(way + turn), 0.0, -cos(way + turn))
		if _hit(here + Vector3.UP * 0.45, here + dir * 7.0 + Vector3.UP * 3.0, 3).is_empty():
			b.head_for = way + turn
			break
	if _distance(here) < 14.0:
		WorldSounds.play_at(&"throw", here, -24.0, 1.7)
	b.doing = Doing.FLY
	b.on = null
	b.at = here + Vector3.UP * float(KINDS[b.kind].lift) * b.size * (1.0 - smoothstep(0.42, 1.0, b.fold))
	b.pace = 1.2
	b.rise = 2.4
	b.hurry = randf_range(1.0, 1.5)
	b.beat = 0.1
	b.busy = 0.0
	b.calling = 0.0
	b.peck = 0.0
	b.way = 1.0 if randf() < 0.5 else -1.0
	_own_circle(b)
	b.clock = randf_range(5.0, 10.0) if b.kind == WADER else randf_range(12.0, 45.0)


func _give_up(b: Bird) -> void:
	b.doing = Doing.FLY
	b.on = null
	b.hurry = 0.6
	b.head_for = b.yaw
	b.clock = randf_range(4.0, 12.0)
	if b.flock.place != &"":
		_own_circle(b)


func _own_circle(b: Bird) -> void:
	var f := b.flock
	b.wide = randf_range(f.wide.x, f.wide.y)
	b.height = randf_range(f.high.x, f.high.y)
	if f.place == &"":
		return
	b.middle = f.middle + Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0))
	if b.kind == WADER: # low and fast over the water, all in one bunch
		b.middle = f.middle
		b.wide = lerpf(f.wide.x, f.wide.y, 0.6) + randf_range(-1.0, 1.0)
		b.height = randf_range(1.6, 2.8)
		b.way = 1.0
	elif b.kind == TERN:
		b.height = lerpf(f.high.x, b.height, 0.5)


# ---------------------------------------------------------------- finding somewhere to stand

func _look_for_a_perch(b: Bird) -> void:
	var f := b.flock
	b.clock = randf_range(1.0, 3.0) # if there is nothing now it tries again soon
	for i in 3:
		var at := Vector3.INF
		if not f.perches.is_empty() and b.kind != WADER:
			at = f.perches[randi() % f.perches.size()]
		else:
			var out := (Vector2(1.0, 0.0) * randf_range(0.2, 1.0)).rotated(randf() * TAU) * float(Places.ALL[f.place].wide)
			var hit := _hit(Vector3(f.middle.x + out.x, 34.0, f.middle.z + out.y), Vector3(f.middle.x + out.x, 0.05, f.middle.z + out.y), 3)
			if not hit.is_empty() and (hit.normal as Vector3).y > (0.93 if b.kind == WADER else 0.72) and hit.collider is StaticBody3D:
				at = hit.position
				if b.kind == WADER and at.y > 0.5:
					at = Vector3.INF
		if at != Vector3.INF and _is_free(b, at) and _hit(b.at, at + Vector3.UP * 0.35, 3).is_empty():
			b.spot = at
			b.on = null
			b.doing = Doing.LAND
			b.clock = 4.0 + b.at.distance_to(at) / 3.0
			return


func _is_free(b: Bird, at: Vector3) -> bool:
	var who := _closest(at)
	if who and who.at.distance_to(at) < b.nerve * 1.5:
		return false
	for other in b.flock.birds:
		if other != b and other.doing in [Doing.LAND, Doing.STAND, Doing.WALK] and other.on == null and other.spot.distance_to(at) < 0.75:
			return false
	return true


func _hit(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


# ---------------------------------------------------------------- the ones that visit

func _ship() -> Ship:
	var d := Drift.of(self)
	return d.ship if d else null


## Puts one of the visitors in the sky some way off, on its way here.
func _bring(b: Bird, point: Vector3) -> void:
	var a := randf() * TAU
	b.out = true
	b.doing = Doing.FLY
	b.on = null
	b.at = point + Vector3(cos(a) * randf_range(85.0, 125.0), randf_range(14.0, 24.0), sin(a) * randf_range(85.0, 125.0))
	b.yaw = _away(b.at, point)
	b.pace = KINDS[b.kind].speed
	b.rise = 0.0
	b.fold = 0.0
	b.hurry = 0.0
	b.fright = -1.0
	b.owed = 0.0
	b.way = 1.0 if randf() < 0.5 else -1.0


## Now and then a gull or two come past the raft, and one may sit down on it.
func _visit() -> void:
	var ship := _ship()
	if ship == null or _distance(ship.global_position) > 60.0:
		return
	var left := 1 if randf() < 0.65 else 2
	for b in _flocks[-1].birds:
		if left > 0 and not b.out and b.kind == GULL:
			left -= 1
			_bring(b, ship.global_position)
			b.busy = 0.0
			b.middle = ship.global_position
			b.wide = randf_range(8.0, 14.0)
			b.height = randf_range(5.0, 9.0)
			b.clock = randf_range(14.0, 24.0)
			b.look_to = 1.0 # it still has to have its rest


## What a visitor does when its time is up: sit on the raft once, and then go.
func _guest(b: Bird) -> void:
	var ship := _ship()
	b.clock = 2.0
	if ship and b.look_to > 0.0 and b.at.distance_to(ship.global_position) < 40.0:
		b.look_to -= 0.12
		for i in 3:
			var on_deck := Vector3.ZERO if i == 0 and randf() < 0.7 else Vector3(ship.deck.middle.x + randf_range(-1.0, 1.0) * ship.deck.half.x, 0.0, ship.deck.middle.y + randf_range(-1.0, 1.0) * ship.deck.half.y)
			var hit := _hit(ship.to_global(on_deck + Vector3.UP * 7.0), ship.to_global(on_deck + Vector3.DOWN * 0.3), 2)
			if hit.is_empty() or hit.collider != ship or (hit.normal as Vector3).y < 0.8:
				continue
			var at: Vector3 = hit.position
			var who := _closest(at)
			if (who == null or who.at.distance_to(at) > b.nerve * 0.62) and _is_free_on(ship, ship.to_local(at)):
				b.on = ship
				b.spot = ship.to_local(at)
				b.doing = Doing.LAND
				b.look_to = 0.0
				b.clock = 9.0
				return
		return
	var away := _away(ship.global_position, b.at) if ship else b.yaw
	b.middle = b.at + Vector3(-sin(away), 0.0, -cos(away)) * 400.0
	b.wide = 20.0
	b.height = 26.0
	if _distance(b.at) > 190.0:
		b.out = false


func _is_free_on(ship: Ship, at: Vector3) -> bool:
	return _all.all(func(b: Bird) -> bool: return b.on != ship or b.spot.distance_to(at) > 0.8)


# ---------------------------------------------------------------- a whole flock

func _tend(f: Flock, delta: float) -> void:
	f.until_call -= delta
	if f.until_call <= 0.0:
		f.until_call = randf_range(3.5, 13.0) if f.place == &"rocks" else randf_range(9.0, 30.0)
		var near: Array[Bird] = f.birds.filter(func(b: Bird) -> bool: return b.out and _distance(b.at) < 65.0)
		if not near.is_empty():
			var b: Bird = near[randi() % near.size()]
			b.calling = 1.5
			b.peck = 0.0
			WorldSounds.play_at(&"gull" if b.kind == GULL else &"tern", b.at, [-11.0, -13.0, -20.0][b.kind], [1.0, 1.0, 1.7][b.kind])
	f.until_hunt -= delta
	if f.until_hunt <= 0.0 and f.place != &"":
		f.until_hunt = randf_range(35.0, 90.0)
		var a := randf() * TAU
		var out: float = Places.ALL[f.place].wide + randf_range(4.0, 14.0)
		for b in f.birds: # the terns go fishing together
			if b.kind == TERN and b.doing == Doing.FLY and b.busy <= 0.0:
				b.busy = randf_range(22.0, 38.0)
				b.middle = f.middle + Vector3(cos(a) * out, 0.0, sin(a) * out)
				b.wide = randf_range(3.5, 8.0)
				b.height = randf_range(4.5, 7.0)
				b.clock = randf_range(1.0, 6.0)


## Birds know. A minute and a half before a storm breaks they all go up and away with the wind, and nobody sees them until it is over.
func _flee_the_storm() -> void:
	var foul := Weather.storm > 0.0 or Weather.storm_in < 95.0
	if foul == _fled:
		return
	_fled = foul
	var way := Weather.storm_way()
	for b in _all:
		if not b.out or not b.flock.awake:
			continue
		if foul:
			if b.doing in [Doing.STAND, Doing.WALK]:
				_take_off(b, b.at - Vector3(way.x, 0.0, way.y) * 4.0)
			b.doing = Doing.FLY
			b.on = null
			b.head_for = atan2(-way.x, -way.y) + randf_range(-0.35, 0.35)
			b.hurry = randf_range(38.0, 48.0)
		else:
			b.hurry = 0.0


func _wake(f: Flock) -> void:
	if Weather.storm > 0.0 or Weather.storm_in < 48.0:
		f.awake = false
		return
	if f.place == &"":
		f.awake = true
		return
	var far := _distance(f.middle)
	if f.awake:
		f.awake = far < AWAKE + 15.0
		return
	if far > AWAKE:
		return
	f.awake = true
	var order: Array = range(f.perches.size())
	order.shuffle()
	for b in f.birds: # nobody saw them for a while, so they may be anywhere
		_own_circle(b)
		b.way = 1.0 if randf() < 0.5 or b.kind == WADER else -1.0
		b.fright = -1.0
		b.busy = 0.0
		b.on = null
		b.flapping = randf() < 0.5
		b.flaps = randf_range(0.3, 3.0)
		b.beat = randf()
		if b.kind != WADER and not order.is_empty() and randf() < 0.6:
			b.doing = Doing.STAND
			b.spot = f.perches[order.pop_back()]
			b.at = b.spot
			b.ground = b.spot.y
			b.fold = 1.0
			b.yaw = randf() * TAU
			b.head_for = b.yaw
			b.clock = randf_range(5.0, 70.0)
			b.pitch = 0.0
			b.bank = 0.0
			b.hard = 0.0
		else:
			var a := randf() * TAU
			b.doing = Doing.FLY
			b.fold = 0.0
			b.hurry = 0.0
			b.at = b.middle + Vector3(cos(a) * b.wide, b.height, sin(a) * b.wide)
			b.yaw = atan2(sin(a) * b.way, -cos(a) * b.way)
			b.pace = KINDS[b.kind].speed
			b.clock = randf_range(0.0, 4.0) if b.kind == WADER else randf_range(0.0, 25.0)


# ---------------------------------------------------------------- where people are

func _see_people() -> void:
	var here := get_tree().get_nodes_in_group(&"players")
	while _people.size() < here.size():
		_people.append(Person.new())
	_people.resize(here.size())
	for i in here.size():
		var p := here[i] as Player
		_people[i].at = p.global_position
		_people[i].nerve = 0.5 if p.crouching else (1.35 if p.velocity.length() > 4.4 else 1.0)


func _closest(to: Vector3) -> Person:
	var best: Person = null
	var least := INF
	for p in _people:
		var far := p.at.distance_squared_to(to)
		if far < least:
			least = far
			best = p
	return best


func _distance(from: Vector3) -> float:
	var who := _closest(from)
	return who.at.distance_to(from) if who else INF
