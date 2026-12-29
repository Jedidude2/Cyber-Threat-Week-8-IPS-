class_name Palm
extends StaticBody3D
## A palm you can fell with an axe. The blade goes in where you look. Every blow there opens the same cut further, a blow
## somewhere else starts another one, and when too little wood is left it goes over, away from where it was cut.
## Its trunk is painted by shaders/trunk.gdshader, which draws any cut in a plain trunk. trees.gd looks after all of them.

enum State { STANDING, GOING, STUMP }

const BITE := 0.093 ## how much of the trunk's width one good blow goes through
const GIVES := 0.775 ## how much of the wood has to be gone before the rest lets go
const CREAKS := 0.60 ## and from when on it creaks and leans
const MOST_LEAN := 3.6 ## degrees, just before the last blow
const LOWEST := 0.30 ## metres up the trunk. Nobody can swing an axe lower
const HIGHEST := 2.1
const SAME_HEIGHT := 0.19 ## a blow this close to a cut goes into it
const SAME_SIDE := 62.0 ## degrees
const NUTS := 5
const SHOOT_AT := 20.0 ## hours after it was felled
const YOUNG_AT := 44.0
const PALM_AT := 68.0
const GROWN_AT := 96.0


class Cut:
	var along := 0.0 ## metres up the trunk
	var out := Vector3.BACK ## the side it was cut from
	var deep := 0.0 ## 0 to 1, how far through the trunk
	var blows := 0
	var last := 0 ## which blow on this tree was the last one here


@export var middle: PackedVector3Array ## the middle of the trunk, from the ground up
@export var radii: PackedFloat32Array
@export var logs := 3 ## how many logs it is good for

var state := State.STANDING
var cuts: Array[Cut] = []
var blows := 0
var through := 0.0 ## 0 to 1, how much of the wood is gone at its weakest place
var line: TrunkLine
var hours := 0.0 ## since it was felled
var broke_at := 0.0 ## how far up the trunk the stump ends
var fell := Vector3.FORWARD ## which way it went, in its own space
var nuts := NUTS
var buried := false ## there is a floor over the stump
var home := Transform3D.IDENTITY ## where the first palm stood. The next one grows a step away from the stump

@onready var top: Node3D = $Top
@onready var trunk: MeshInstance3D = $Top/Trunk
@onready var leaves: MeshInstance3D = $Top/Leaves
@onready var stump: MeshInstance3D = $Stump
@onready var torn: MeshInstance3D = $Torn
@onready var shoot: MeshInstance3D = $Shoot

var _wedges: Array[Array] = []
var _plain: Material # the paint they all share while nobody has touched them
var _plain_leaves: Material
var _leaf_paint: ShaderMaterial = null
var _split := false # drawn as two pieces, so that the top one can lean
var _lean := 0.0
var _lean_to := 0.0
var _lean_speed := 0.0
var _groan := 0.0
var _shiver := 0.0
var _shiver_way := Vector3.RIGHT
var _clock := 0.0
var _until_creak := 0.0
var _leaf_shiver := 0.0


func _ready() -> void:
	line = TrunkLine.new(middle, radii)
	add_to_group(&"choppable")
	add_to_group(&"palms")
	home = global_transform
	_plain = trunk.material_override
	_plain_leaves = leaves.material_override
	top.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func size() -> float:
	return global_basis.x.length()


# ---------------------------------------------------------------- what the axe finds

## Where a look meets this tree, in the world: {"far", "at", "out", "along"}, or nothing.
func axe_finds(from: Vector3, look: Vector3, reach: float, spare := 0.0) -> Dictionary:
	if state == State.GOING or global_position.distance_squared_to(from) > 36.0:
		return {}
	var s := size()
	var back := global_transform.affine_inverse()
	var hit := line.meet(back * from, (back.basis * look).normalized(), reach / s, 0.0, broke_at if state == State.STUMP else line.length, spare / s)
	if hit.is_empty():
		return {}
	hit.far *= s
	hit.at = global_transform * (hit.at as Vector3)
	hit["side"] = hit.out # as the trunk sees it
	hit.out = (global_basis * (hit.out as Vector3)).normalized()
	return hit


## One blow. Gives back how deep the cut was before it, in metres, and how far through the tree is now, 0 to 1.
func chop(who: Player, hit: Dictionary, hard := 1.0) -> Dictionary:
	var trees := Trees.of(self)
	if state == State.STUMP:
		trees.litter.chips(hit.at, hit.out, 5, 0.8)
		return {"before": 0.0, "through": 0.2}
	blows += 1
	var along := clampf(hit.along, LOWEST, HIGHEST)
	var cut := _cut_near(along, hit.side)
	if cut == null:
		cut = Cut.new()
		cut.along = along
		cut.out = hit.side
		cuts.append(cut)
	var thick := line.thick(cut.along)
	var before := cut.deep * 2.0 * thick * size()
	cut.blows += 1
	cut.last = blows
	cut.deep = minf(cut.deep + BITE * hard * randf_range(0.93, 1.07) * (1.2 if cut.blows == 1 else 1.0), 0.95)
	cut.out = cut.out.slerp(hit.side, 0.22).normalized() if cut.out.dot(hit.side) > -0.9 else cut.out
	# An axe goes in from above, then from below, and the chip between the two flies out.
	var from_above := cut.blows % 2 == 1
	var here := cut.along + clampf(along - cut.along, -0.05, 0.05) * 0.4 + randf_range(-0.008, 0.008)
	_wedges.append([here, cut.out.rotated(line.way(here), randf_range(-0.09, 0.09)), cut.deep * 2.0,
		randf_range(1.05, 1.35) if from_above else randf_range(2.6, 3.6), randf_range(2.8, 4.0) if from_above else randf_range(1.15, 1.5)])
	if _wedges.size() > CutWood.MOST - 1:
		_wedges.pop_front()
	through = _how_far_through()
	_lean_to = smoothstep(CREAKS - 0.04, GIVES, through) * MOST_LEAN
	_draw_cuts()
	# it shivers all the way up
	_shiver = minf(_shiver + 0.0065 * hard, 0.014)
	_shiver_way = line.way(0.5).cross(hit.side as Vector3).normalized()
	_leaf_shiver = minf(_leaf_shiver + 0.045 * hard, 0.09)
	set_process(true)
	trees.litter.chips(hit.at, hit.out, roundi(lerpf(7, 13, through) * hard), 0.9 + 0.25 * through)
	var crown := top.global_transform * leaves.position
	trees.litter.leaves(crown + Vector3.DOWN * 0.5, randi_range(2, 5), 1.3)
	if randf() < 0.55 or through > 0.5:
		WorldSounds.play_at(&"leaves", crown, -21.0 + 5.0 * through)
	if nuts > 0 and blows > 1 and randf() < 0.13:
		drop_nut()
	if through >= GIVES:
		_let_go(who)
	elif through >= CREAKS:
		_until_creak = minf(_until_creak, randf_range(0.25, 0.7))
	return {"before": before, "through": through}


func _cut_near(along: float, side: Vector3) -> Cut:
	var best: Cut = null
	var least := 1.0
	for c in cuts:
		var off := absf(c.along - along) / SAME_HEIGHT
		var turned := rad_to_deg(c.out.angle_to(side)) / SAME_SIDE
		if maxf(off, turned) < least:
			least = maxf(off, turned)
			best = c
	return best


## How much of the wood is gone at the weakest height, 0 to 1. Counted over points spread evenly across the trunk.
func _how_far_through() -> float:
	var worst := 0.0
	for level in cuts:
		var gone := 0
		var all := 0
		var up := line.way(level.along)
		var side := up.cross(Vector3.RIGHT).normalized()
		var other := side.cross(up)
		for x in range(-5, 6):
			for y in range(-5, 6):
				var at := Vector2(x, y) / 5.4
				if at.length() > 1.0:
					continue
				all += 1
				var p := side * at.x + other * at.y
				for c in cuts:
					if p.dot(c.out) > 1.0 - c.deep * 2.0 + absf(level.along - c.along) / line.thick(c.along) * 1.2:
						gone += 1
						break
		worst = maxf(worst, float(gone) / all)
	return worst


## The way it will fall, in its own space: away from the cuts, the last and deepest ones most, and a little the way it has always leaned.
func way_down() -> Vector3:
	var sum := Vector3.ZERO
	var most := 0
	for c in cuts:
		most = maxi(most, c.last)
	for c in cuts:
		sum -= c.out * pow(c.deep, 1.5) * (1.0 if most - c.last < 2 else 0.6)
	var lean := line.at(line.length) - line.at(0.0)
	lean.y = 0.0
	sum.y = 0.0
	return (sum.normalized() + lean.limit_length(1.6) * 0.16).normalized() if sum.length() > 0.01 else lean.normalized()


func _deepest() -> Cut:
	var best := cuts[0]
	for c in cuts:
		if c.deep > best.deep:
			best = c
	return best


# ---------------------------------------------------------------- drawing it

func _draw_cuts() -> void:
	if _leaf_paint == null:
		_leaf_paint = (_plain_leaves as ShaderMaterial).duplicate() as ShaderMaterial
		leaves.material_override = _leaf_paint
		_leaf_paint.set_shader_parameter(&"nuts", float(nuts))
	_split = _split or _lean_to > 0.0
	trunk.material_override = _plain
	var wood := _wood()
	if _split:
		broke_at = _deepest().along
		_show_stump()
		_end(wood, broke_at, false)
	var paint := wood.paint_for(trunk)
	if _split:
		var low := line.at(broke_at - 0.24)
		paint.set_shader_parameter(&"base", Vector4(low.x, low.y, low.z, 0.0))


func _wood() -> CutWood:
	var wood := CutWood.new()
	for w in _wedges:
		var r := line.thick(w[0])
		wood.wedge(line.at(w[0]), line.way(w[0]), w[1], r, float(w[2]) * r, w[3], w[4])
	return wood


## Ends a piece of the trunk here. "above": what is above this is gone, or else what is below it.
func _end(wood: CutWood, along: float, above: bool) -> void:
	var way := line.way(along)
	wood.end(line.at(along), way if above else -way, way, line.thick(along))


func _show_stump() -> void:
	stump.show()
	stump.material_override = _plain
	var wood := _wood()
	_end(wood, broke_at, true)
	var paint := wood.paint_for(stump)
	var up := line.at(broke_at + 0.24)
	paint.set_shader_parameter(&"lid", Vector4(up.x, up.y, up.z, 0.0))


## Leans the top about the last of the wood, on the far side of the cut. In its own space.
func tipped(angle: float) -> Transform3D:
	var way := way_down()
	var hinge := line.at(broke_at) + way * line.thick(broke_at) * 0.82
	var turn := Basis(Vector3.UP.cross(way).normalized(), angle)
	return Transform3D(turn, hinge - turn * hinge)


func _process(delta: float) -> void:
	_clock += delta
	_shiver = _shiver * exp(-4.2 * delta)
	_leaf_shiver = _leaf_shiver * exp(-2.8 * delta)
	if through >= CREAKS and state == State.STANDING:
		_until_creak -= delta
		if _until_creak <= 0.0:
			_creak()
	if _groan > 0.0: # you feel it in the handle and through your feet
		_groan -= delta
		var hard := 0.35 + 0.65 * clampf(inverse_lerp(CREAKS, GIVES, through), 0.0, 1.0)
		Trees.of(self).everyone_near(global_position, 9.0, func(p: Player, close: float) -> void: Feel.hold(p, &"creak", hard * close))
	var left := minf(delta, 0.25)
	while left > 0.0: # it gives, swings a little too far, and hangs there. A spring worked out in big steps flies apart
		var d := minf(left, 1.0 / 60.0)
		_lean_speed += ((_lean_to - _lean) * 34.0 - _lean_speed * 4.2) * d
		_lean += _lean_speed * d
		left -= d
	var shake := Basis(_shiver_way, sin(_clock * 47.0) * _shiver)
	top.transform = (tipped(deg_to_rad(_lean)) if _split else Transform3D.IDENTITY) * Transform3D(shake, Vector3.ZERO)
	if _leaf_paint:
		_leaf_paint.set_shader_parameter(&"shiver", _leaf_shiver)
	if _shiver < 0.0002 and _leaf_shiver < 0.002 and through < CREAKS:
		top.transform = Transform3D.IDENTITY
		set_process(false)


## It groans, gives a little more, and lets go of a leaf or two. The nearer it is to going, the worse it sounds.
func _creak() -> void:
	var near := clampf(inverse_lerp(CREAKS, GIVES, through), 0.0, 1.0)
	_until_creak = randf_range(1.5, 2.8) - 0.9 * near
	var at := to_global(line.at(broke_at))
	var trees := Trees.of(self)
	WorldSounds.play_at(&"tree_creak", at, -10.0 + 8.0 * near, randf_range(0.94, 1.05) - 0.12 * near)
	_lean_to = minf(_lean_to + 0.12 + 0.25 * near, MOST_LEAN + 0.8)
	_shiver = maxf(_shiver, 0.0022 + 0.002 * near)
	_leaf_shiver = maxf(_leaf_shiver, 0.03 + 0.03 * near)
	trees.litter.leaves(top.global_transform * leaves.position + Vector3.DOWN * 0.4, randi_range(1, 2 + roundi(2.0 * near)), 1.3)
	trees.litter.chips(at, (global_basis * _deepest().out).normalized() * 0.4, 1 + roundi(2.0 * near), 0.5) # a bit of wood drops out of the cut
	_groan = 0.45 + 0.35 * near
	if near > 0.35 and nuts > 0 and randf() < 0.12:
		drop_nut()


func drop_nut() -> void:
	nuts -= 1
	if _leaf_paint:
		_leaf_paint.set_shader_parameter(&"nuts", float(nuts))
	var a := deg_to_rad(nuts * 72.0 + 20.0)
	var at := leaves.transform * Vector3(0.17 * cos(a), -0.2, 0.17 * sin(a))
	Loose.of(self).drop(&"coconut", Transform3D(Basis.IDENTITY, top.global_transform * at), Vector3(cos(a), 0.2, sin(a)) * 0.5)


# ---------------------------------------------------------------- going over

func _let_go(who: Player) -> void:
	state = State.GOING
	fell = way_down()
	broke_at = _deepest().along
	_split = true
	_draw_cuts()
	_until_creak = 99.0
	Trees.of(self).fell_one(self, who)


## The top has gone. What is left is a stump.
func become_stump() -> void:
	state = State.STUMP
	hours = 0.0
	top.hide()
	set_process(false)
	_show_stump()
	_place_torn(torn, line, broke_at, fell, 1.0)
	torn.show()
	_solid()


## Puts the torn fibres on the last of the wood. up: 1 on the stump, -1 under the trunk.
static func _place_torn(m: MeshInstance3D, on: TrunkLine, along: float, way: Vector3, up: float) -> void:
	var y := on.way(along)
	var z := (-way - y * (-way).dot(y)).normalized()
	var r := on.thick(along) * 0.97
	var x := y.cross(z)
	m.transform = Transform3D(Basis(x * r * up, y * r * up * 1.1, z * r), on.at(along))


## Its solid shapes: the whole trunk, or only the stump.
func _solid() -> void:
	var short := $Short as CollisionShape3D
	for c in get_children():
		if c is CollisionShape3D and c != short:
			c.set_deferred(&"disabled", state != State.STANDING)
	short.set_deferred(&"disabled", state != State.STUMP or buried)
	if state == State.STUMP:
		var can := CylinderShape3D.new()
		can.radius = line.thick(broke_at * 0.5)
		can.height = line.at(broke_at).y + 0.3
		short.shape = can
		short.position = Vector3(line.at(broke_at * 0.5).x, can.height * 0.5 - 0.3, line.at(broke_at * 0.5).z)
		if line.way(0.5).y < 0.8: # one that leans a lot
			can.height = broke_at + 0.3
			short.transform = Transform3D(Basis(Quaternion(Vector3.UP, line.way(broke_at * 0.5))), line.at(broke_at * 0.5 - 0.15))


## Somebody built a floor over the stump, or took it away again.
func bury(yes: bool) -> void:
	if buried != yes:
		buried = yes
		visible = not yes
		_solid()


# ---------------------------------------------------------------- growing back

## Time goes by. A shoot comes up beside the stump, then a young palm, and in the end a full one where the stump has rotted away.
func grow(by: float) -> void:
	if state == State.STANDING:
		if nuts < NUTS and cuts.is_empty():
			hours += by
			if hours > 24.0:
				hours = 0.0
				nuts += 1
		return
	if state != State.STUMP or buried or (Land.of(self) and Land.of(self).near(global_position, 1.8)): # not through a house
		return
	hours += by
	_show_growth()


func _show_growth() -> void:
	shoot.visible = hours > SHOOT_AT and hours < PALM_AT
	if shoot.visible:
		var k := inverse_lerp(SHOOT_AT, PALM_AT, hours)
		shoot.position = _next_spot()
		shoot.scale = Vector3.ONE * lerpf(0.16, 1.15, k)
	if hours >= PALM_AT and hours < GROWN_AT:
		var k := inverse_lerp(PALM_AT, GROWN_AT, hours)
		if not top.visible: # a whole palm again, small at first
			_plain_again()
			top.show()
		top.transform = Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.42, 1.0, k)), _next_spot())
		var rot := smoothstep(0.55, 1.0, k) # and the stump goes back into the ground
		stump.position.y = -rot * (broke_at + 0.4)
		torn.position.y = line.at(broke_at).y - rot * (broke_at + 0.4)
	if hours >= GROWN_AT:
		var next := global_transform * _next_spot()
		renew()
		global_position = next


## Where the next palm comes up: half a step from the stump, back towards where the first one stood.
func _next_spot() -> Vector3:
	var off := to_local(home.origin)
	off.y = 0.0
	return off if off.length() > 0.3 else Vector3(-fell.x, 0.0, -fell.z).normalized() * 0.5


func _plain_again() -> void:
	trunk.material_override = _plain
	leaves.material_override = _plain_leaves
	_leaf_paint = null
	_wedges.clear()
	cuts.clear()
	_split = false
	_lean = 0.0
	_lean_to = 0.0
	_lean_speed = 0.0


## A full palm, as if nobody had ever touched it.
func renew() -> void:
	_plain_again()
	state = State.STANDING
	blows = 0
	through = 0.0
	hours = 0.0
	nuts = NUTS
	broke_at = 0.0
	top.transform = Transform3D.IDENTITY
	top.show()
	stump.hide()
	stump.position = Vector3.ZERO
	torn.hide()
	shoot.hide()
	_solid()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var d := {}
	if state != State.STANDING:
		d = {"stump": snappedf(broke_at, 0.01), "hours": snappedf(hours, 0.01), "way": snappedf(atan2(fell.x, fell.z), 0.01)}
	if state != State.STUMP and not cuts.is_empty():
		d["cuts"] = cuts.map(func(c: Cut) -> Array: return [snappedf(c.along, 0.01), snappedf(atan2(c.out.x, c.out.z), 0.01), snappedf(c.deep, 0.001), c.blows])
	if state == State.GOING: # it comes back as a stump, and its logs are saved with the trunk
		d.erase("cuts")
	if state == State.STUMP and not _wedges.is_empty():
		d["cuts"] = cuts.map(func(c: Cut) -> Array: return [snappedf(c.along, 0.01), snappedf(atan2(c.out.x, c.out.z), 0.01), snappedf(c.deep, 0.001), c.blows])
	if nuts != NUTS:
		d["nuts"] = nuts
	var off := global_position - home.origin
	if off.length() > 0.02:
		d["off"] = [snappedf(off.x, 0.01), snappedf(off.z, 0.01)]
	return d


func unpack(d: Dictionary) -> void:
	renew()
	nuts = int(Saves.number(d, "nuts", NUTS, 0, NUTS))
	var off := Saves.list(d, "off")
	global_position = home.origin
	if off.size() == 2 and off.all(func(v: Variant) -> bool: return v is float or v is int):
		global_position += Vector3(clampf(float(off[0]), -0.8, 0.8), 0.0, clampf(float(off[1]), -0.8, 0.8))
	for one: Variant in Saves.list(d, "cuts").slice(0, 8):
		if not one is Array or (one as Array).size() < 4 or not (one as Array).all(func(v: Variant) -> bool: return (v is float or v is int) and is_finite(v)):
			continue
		var c := Cut.new()
		c.along = clampf(float(one[0]), LOWEST, HIGHEST)
		c.out = Vector3(sin(float(one[1])), 0.0, cos(float(one[1])))
		c.deep = clampf(float(one[2]), 0.0, 0.95)
		c.blows = clampi(int(one[3]), 1, 40)
		cuts.append(c)
		for i in mini(c.blows, 3): # near enough to how it looked
			_wedges.append([c.along + 0.012 * (i - 1), c.out.rotated(Vector3.UP, 0.06 * (i - 1)), c.deep * 2.0 * [1.0, 0.94, 0.8][i], [1.2, 3.0, 1.3][i], [3.4, 1.3, 3.0][i]])
	if d.has("stump"):
		broke_at = Saves.number(d, "stump", 0.8, LOWEST, HIGHEST)
		var a := Saves.number(d, "way", 0.0, -TAU, TAU)
		fell = Vector3(sin(a), 0.0, cos(a))
		if cuts.is_empty():
			_wedges.append([broke_at, -fell, 1.45, 1.2, 3.0])
			_wedges.append([broke_at, -fell, 1.4, 3.0, 1.3])
		var age := Saves.number(d, "hours", 0.0, 0.0, GROWN_AT)
		_split = true
		become_stump()
		hours = age
		_show_growth()
	elif not cuts.is_empty():
		through = minf(_how_far_through(), GIVES - 0.01)
		_lean_to = smoothstep(CREAKS - 0.04, GIVES, through) * MOST_LEAN
		_draw_cuts()
		set_process(true)
