class_name FallenTrunk
extends RigidBody3D
## The part of a palm above the cut, on its way down and then on the ground. It goes over like a real pole, about the last
## of the wood, faster and faster. When it lands it is let go to settle by itself, and then it lies still until it is cut up.
## The axe finds the places between one log and the next. What is cut off at both ends turns into a log you can carry.

enum State { BREATH, TIPPING, SETTLING, LYING }

const BREATH := 0.34 ## seconds of nothing between the crack and the fall
const LANDS_AFTER := 2.05 ## seconds. The sound of the fall is loudest just before that
const LOG := 1.45 ## metres, about
const EACH_BLOW := 0.36 ## how far through a lying trunk one blow goes
const CROWN_BLOWS := 2
const FRONDS := 6 ## palm leaves in one crown
const HARM := 45.0

var state := State.BREATH
var line: TrunkLine ## in its own space, in metres
var low := 0.0 ## this piece runs from here along the trunk
var high := 0.0 ## to here
var places := PackedFloat32Array() ## where it can still be cut through
var crowned := true
var nuts := 0
var size := 1.0

var trunk: MeshInstance3D
var leaves: MeshInstance3D
var torn: MeshInstance3D

var _bare: TrunkLine # the same line in the space of the mesh
var _wood: CutWood
var _paint: ShaderMaterial
var _leaf_paint: ShaderMaterial
var _look: Node3D
var _deep := {} # place: how far through it is
var _crown_blows := 0
var _who: Player = null
var _palm: Palm = null
var _hinge := Vector3.ZERO
var _way := Vector3.FORWARD
var _axis := Vector3.RIGHT
var _from := Transform3D.IDENTITY
var _angle := 0.0
var _speed := 0.0
var _pace := 1.0
var _natural := 0.0 # how far it leaned that way from the start
var _lands_at := PI / 2
var _clock := 0.0
var _still := 0.0
var _hit := {}
var _blown := Vector3.ZERO
var _tear := 0
var _sounded := false
var _heights := PackedFloat32Array()
var _tick := 0
var _before := Vector3.ZERO
var _since_thump := 0.0


func _init() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6
	angular_damp = 1.6
	linear_damp = 0.15


func _enter_tree() -> void:
	add_to_group(&"choppable")
	add_to_group(&"trunks")


## Takes over the top of a palm that has just let go.
func start(palm: Palm, who: Player) -> void:
	_palm = palm
	_who = who
	size = palm.size()
	nuts = palm.nuts
	_bare = palm.line
	var points := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in _bare.points.size():
		points.append(_bare.points[i] * size)
		thick.append(_bare.radii[i] * size)
	line = TrunkLine.new(points, thick)
	low = palm.broke_at * size
	high = line.length
	var many := clampi(floori((high - low - 0.1) / 1.2), 1, palm.logs)
	var each := minf((high - low - 0.12) / many, LOG * 1.12)
	for i in many:
		places.append(low + each * (i + 1))
	_from = palm.global_transform.orthonormalized()
	_build(palm.trunk, palm.leaves, palm.torn, palm._wood())
	palm._end(_wood, palm.broke_at, false)
	Palm._place_torn(torn, _bare, palm.broke_at, palm.fell, -1.0)
	_way = palm.global_basis * palm.fell
	_way.y = 0.0
	_way = _way.normalized()
	_axis = Vector3.UP.cross(_way).normalized()
	_hinge = palm.global_transform * (_bare.at(palm.broke_at) + palm.fell * _bare.thick(palm.broke_at) * 0.82)
	_angle = deg_to_rad(maxf(palm._lean, 2.0))
	var out := palm.global_transform * _bare.at(_bare.length) - _hinge
	_natural = atan2(out.dot(_way), out.y)
	_lands_at = _find_landing()
	var natural := _time_to_land(1.0)
	_pace = clampf(pow(natural / LANDS_AFTER, 2.0), 0.7, 1.7)
	global_transform = _tipped(_angle)
	reset_physics_interpolation()
	var ray := PhysicsRayQueryParameters3D.create(_hinge + _way * (high - low) + Vector3.UP * 9.0, _hinge + _way * (high - low) + Vector3.DOWN * 20.0, Player.GROUND | 2)
	var under := get_world_3d().direct_space_state.intersect_ray(ray)
	if not under.is_empty():
		_lay_leaves_on(under.position, under.normal)


func _build(a: MeshInstance3D, b: MeshInstance3D, c: MeshInstance3D, wood: CutWood) -> void:
	_look = Node3D.new()
	_look.name = "Look"
	_look.scale = Vector3.ONE * size
	add_child(_look)
	trunk = a.duplicate(0)
	leaves = b.duplicate(0)
	torn = c.duplicate(0)
	for m in [trunk, leaves, torn]:
		_look.add_child(m)
		m.show()
	_wood = wood
	trunk.material_override = _palm._plain if _palm else a.material_override
	_paint = _wood.paint_for(trunk)
	_leaf_paint = (b.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	leaves.material_override = _leaf_paint
	_lids()


## Tells the paint how much of the mesh to bother with.
func _lids() -> void:
	var a := _bare.at(low / size - 0.24)
	var b := _bare.at(high / size + 0.24)
	_paint.set_shader_parameter(&"base", Vector4(a.x, a.y, a.z, 0.0))
	if high < line.length - 0.01:
		_paint.set_shader_parameter(&"lid", Vector4(b.x, b.y, b.z, 0.0))


func tip() -> Vector3:
	return global_transform * line.at(line.length)


func _tipped(angle: float) -> Transform3D:
	var turn := Basis(_axis, angle)
	return Transform3D(turn, _hinge - turn * _hinge) * _from


# ---------------------------------------------------------------- where and when it will land

## The angle at which some part of it meets the ground, a rock, a raft or the sea.
func _find_landing() -> float:
	var skip: Array[RID] = []
	for p in get_tree().get_nodes_in_group(&"palms"):
		skip.append((p as Palm).get_rid())
	var space := get_world_3d().direct_space_state
	var ground := PackedFloat32Array()
	const STEP := 0.35
	for i in 28:
		var at := _hinge + _way * STEP * i
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 9.0, at + Vector3.DOWN * 14.0, 1 | 2, skip)
		var hit := space.intersect_ray(ray)
		var h: float = hit.position.y if not hit.is_empty() else -12.0
		ground.append(maxf(h, Sea.height_at(at.x, at.z) - 0.16))
	var spots: Array[Vector3] = [] # places along it, from the hinge, and how thick it is there
	var thick: Array[float] = []
	var along := low + 0.6
	while along <= high:
		spots.append(_from * line.at(along) - _hinge)
		thick.append(line.thick(along))
		along += 0.45
	var touches := func(degrees: float) -> bool:
		var turn := Basis(_axis, deg_to_rad(degrees))
		for k in spots.size():
			var p := turn * spots[k]
			var out := p.dot(_way)
			if out > 0.35:
				var i := mini(int(out / STEP), 26)
				if _hinge.y + p.y - thick[k] <= lerpf(ground[i], ground[i + 1], minf(out / STEP - i, 1.0)):
					return true
		return false
	var rough := 24.0
	while rough < 150.0 and not touches.call(rough):
		rough += 6.0
	for back in 6:
		if not touches.call(rough - 1.0):
			break
		rough -= 1.0
	return deg_to_rad(rough)


func _pull(angle: float, pace: float) -> float:
	var over := maxf(angle + _natural * 0.6, angle * 0.75 + 0.02) # one that leaned that way already goes sooner
	return pace * 1.5 * 9.8 * sin(minf(over, PI * 0.6)) / (high - low)


func _time_to_land(pace: float) -> float:
	var a := _angle
	var v := 0.0
	var t := 0.0
	while a < _lands_at and t < 8.0:
		v += _pull(a, pace) / 60.0
		a += v / 60.0
		t += 1.0 / 60.0
	return t


# ---------------------------------------------------------------- moving

func _physics_process(delta: float) -> void:
	_clock += delta
	match state:
		State.BREATH:
			if _clock >= BREATH:
				state = State.TIPPING
				_clock = 0.0
				if _palm:
					Trees.of(self).start_of_fall(self)
		State.TIPPING:
			_tip_over(delta)
		State.SETTLING:
			_settle(delta)


func _tip_over(delta: float) -> void:
	_speed += _pull(_angle, _pace) * delta
	_angle += _speed * delta
	global_transform = _tipped(_angle)
	var litter := Trees.of(self).litter
	if _tear < 3 and _angle > [0.16, 0.42, 0.80][_tear]: # the last fibres tear
		_tear += 1
		WorldSounds.play_at(&"tree_crack", _hinge, -15.0 + _tear, 1.25 + 0.15 * _tear)
		litter.chips(_hinge, -_way, 5, 0.9)
	var out := tip()
	var fast := _axis.cross(out - _hinge) * _speed
	_blown = (-fast * 0.17).limit_length(1.35)
	if randf() < clampf(_speed * 0.75, 0.0, 1.0):
		litter.leaves(out - _way * 0.4, 1 + int(_speed * 1.5), 1.1, fast * 0.35)
	Trees.of(self).everyone_near(_hinge, 16.0, func(p: Player, close: float) -> void: Feel.hold(p, &"creak", clampf(0.15 + _speed * 0.45, 0.0, 0.9) * close))
	_strike_down()
	if _angle >= _lands_at:
		_land(fast)


## Anyone under it is knocked flat. So is anything else that lives.
func _strike_down() -> void:
	if _speed < 0.5:
		return
	var back := global_transform.affine_inverse()
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if _hit.has(who) or who.needs.health <= 0.0:
			continue
		for up: float in [0.35, 0.9, 1.45]:
			var p := back * (who.global_position + Vector3.UP * up)
			var along := line.nearest(p, low + 0.5, high)
			if p.distance_to(line.at(along)) < line.thick(along) + 0.36:
				_hit[who] = true
				var aside := _axis * (1.0 if (who.global_position - _hinge).dot(_axis) >= 0.0 else -1.0)
				if Flinch.of(who):
					Flinch.of(who).knock(aside * 3.4)
				WorldSounds.play_at(&"hurt", who.global_position, -8.0)
				who.needs.harm(HARM, &"knock", &"head")
				break
	var a := global_transform * line.at(low + 0.6)
	var b := tip()
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if not _hit.has(n) and n.call(&"touched_by", a, b, 0.32):
			_hit[n] = true
			n.call(&"hurt", _who)


func _land(fast: Vector3) -> void:
	state = State.SETTLING
	_clock = 0.0
	_angle = _lands_at - deg_to_rad(1.0) # never further than the ground, which is a thin sheet that a fast trunk goes through
	global_transform = _tipped(_angle)
	_shapes()
	Trees.of(self).landed(self, fast)
	collision_layer = 32
	collision_mask = 1 | 2 | 32
	freeze = false
	mass = maxf((high - low) * 48.0, 30.0)
	# it bounces once, and jumps forward off the stump
	angular_velocity = -_axis * minf(_speed * 0.16, 0.45)
	linear_velocity = _way * 1.15 + Vector3.UP * 0.75


func _settle(delta: float) -> void:
	_blown = _blown.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	_float()
	if _tick % 5 == 0:
		_stay_on_top()
	_since_thump += delta
	var jolt := (linear_velocity - _before).length()
	_before = linear_velocity
	if jolt > 0.8 and _since_thump > 0.28 and _clock > 0.12 and get_contact_count() > 0: # it comes down again after the bounce
		_since_thump = 0.0
		var at := to_global(line.at(lerpf(low, high, 0.7)))
		WorldSounds.play_at(&"log_drop", at, clampf(-17.0 + jolt * 5.0, -15.0, -4.0), 0.72)
		if at.y > Sea.height_at(at.x, at.z):
			Trees.of(self).litter.sand(at + Vector3.DOWN * 0.1, 4, clampf(jolt * 0.35, 0.3, 0.8))
		Trees.of(self).everyone_near(at, 12.0, func(p: Player, close: float) -> void:
			p.shake(0.3 * close)
			Feel.play(p, &"tap", close))
	if _clock > 0.4:
		_still = _still + delta if linear_velocity.length() < 0.16 and angular_velocity.length() < 0.2 else 0.0
		if _still > 0.3 or _clock > 7.0:
			_lie()


## The ground is a sheet with nothing under it. If any of the trunk has got through, this puts it back on top.
func _stay_on_top() -> void:
	var space := get_world_3d().direct_space_state
	var lift := 0.0
	for i in 4:
		var along := lerpf(low, high, i / 3.0)
		var at := to_global(line.at(along))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at, Player.GROUND))
		if not hit.is_empty():
			lift = maxf(lift, (hit.position as Vector3).y + line.thick(along) - at.y)
	if lift > 0.0:
		global_position += Vector3.UP * (lift + 0.02)
		linear_velocity = Vector3.ZERO
		angular_velocity *= 0.3


## Water holds up whatever is in it.
func _float() -> void:
	_tick += 1
	if _heights.is_empty():
		_heights.resize(4)
	for i in 4:
		var along := lerpf(low, high, (i + 0.5) / 4.0)
		var at := global_basis * line.at(along)
		var p := global_position + at
		if p.y > 1.2:
			continue
		if (_tick + i) % 3 == 0 or _tick < 4:
			_heights[i] = Sea.height_at(p.x, p.z)
		var under := clampf((_heights[i] - p.y) / 0.26 + 0.5, 0.0, 1.0)
		if under > 0.0:
			apply_force(Vector3.UP * mass / 0.62 * 9.8 * under / 4.0, at)
			apply_force(-linear_velocity * mass * under * 0.7, at)
			apply_torque(-angular_velocity * mass * under * 0.8)


func _lie() -> void:
	state = State.LYING
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for b in get_colliding_bodies():
		if b is Ship and not b is Plot: # it goes along with a raft, a house stays where it is
			reparent(b)
			break
	collision_layer = 1
	_blown = Vector3.ZERO
	_lay_leaves_here()
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		make_room(who)


## Nobody is ever left inside or under a trunk. They end up beside it, or on it if there is no room there.
func make_room(who: Player) -> void:
	if not is_visible_in_tree():
		return
	var p := to_local(who.global_position + Vector3.UP * 0.5)
	var along := line.nearest(p, low, high)
	var spot := line.at(along)
	var off := p - spot
	if off.length() > line.thick(along) + 0.75:
		return
	var way := (global_basis * line.way(along)).normalized()
	var side := way.cross(Vector3.UP)
	if side.length() < 0.2:
		return
	side = side.normalized()
	var centre := to_global(spot)
	var first := 1.0 if (who.global_position - centre).dot(side) >= 0.0 else -1.0
	var space := get_world_3d().direct_space_state
	for s: float in [first, -first]:
		for out: float in [0.36, 0.7]:
			var at := centre + side * s * (line.thick(along) + out)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.DOWN * 2.5, 1 | 2, [who.get_rid(), get_rid()]))
			if not down.is_empty() and who._has_room(down.position + Vector3.UP * 0.04, Player.STAND_HEIGHT):
				who.global_position = down.position + Vector3.UP * 0.05
				who.reset_physics_interpolation()
				return
	who.global_position = centre + Vector3.UP * (line.thick(along) + 0.06)
	who.reset_physics_interpolation()


func _process(_delta: float) -> void:
	if _leaf_paint:
		_leaf_paint.set_shader_parameter(&"blown", _blown)


func _lay_leaves_here() -> void:
	if not crowned:
		return
	var from := tip()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.0, from + Vector3.DOWN * 6.0, Player.GROUND | 2))
	if not hit.is_empty():
		_lay_leaves_on(hit.position, hit.normal)


func _lay_leaves_on(at: Vector3, up: Vector3) -> void:
	_leaf_paint.set_shader_parameter(&"floor_at", Vector4(up.x, up.y, up.z, at.dot(up)))


func lose_a_nut() -> void:
	nuts = maxi(nuts - 1, 0)
	_leaf_paint.set_shader_parameter(&"nuts", float(nuts))


## Solid shapes along the trunk, as thick as it is.
func _shapes() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			c.free()
	var many := maxi(ceili((high - low) / 1.1), 1)
	for i in many:
		var a := line.at(lerpf(low, high, float(i) / many))
		var b := line.at(lerpf(low, high, float(i + 1) / many))
		var c := CollisionShape3D.new()
		var can := CapsuleShape3D.new()
		can.radius = line.thick(lerpf(low, high, (i + 0.5) / many))
		can.height = maxf(a.distance_to(b) + can.radius * 0.6, can.radius * 2.0)
		c.shape = can
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
		add_child(c)
	if crowned: # the stiff middle of the crown keeps the end off the ground, and stops it from rolling
		var c := CollisionShape3D.new()
		var ball := BoxShape3D.new()
		ball.size = Vector3(0.9, 0.42, 0.9) * size
		c.shape = ball
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, line.way(high))), line.at(high) + line.way(high) * 0.1)
		add_child(c)


# ---------------------------------------------------------------- cutting it up

func axe_finds(from: Vector3, look: Vector3, reach: float, spare := 0.0) -> Dictionary:
	if state != State.LYING and not (state == State.SETTLING and _clock > 0.6):
		return {}
	var back := global_transform.affine_inverse()
	var a := back * from
	var way := (back.basis * look).normalized()
	var hit := line.meet(a, way, reach, low, high, spare)
	if crowned: # the leaves count as well
		var to := line.at(high) + line.way(high) * 0.25 - a
		var far := to.dot(way)
		if far > 0.0 and far < reach + 0.5 and (to - way * far).length() < 0.42 and (hit.is_empty() or hit.along > (places[-1] if not places.is_empty() else low) + 0.12):
			hit = {"far": minf(far, reach), "at": a + way * minf(far, reach), "along": high, "out": -way, "crown": true}
	if hit.is_empty():
		return {}
	hit.at = global_transform * (hit.at as Vector3)
	hit["side"] = hit.out
	hit.out = (global_basis * (hit.out as Vector3)).normalized()
	if not hit.has("crown") and not places.is_empty():
		var near := _nearest_place(hit.along)
		hit["mark"] = global_transform * Transform3D(Basis(Quaternion(Vector3.UP, line.way(near))), line.at(near))
		hit["wide"] = line.thick(near)
	return hit


func _nearest_place(along: float) -> float:
	var best := places[0]
	for p in places:
		if absf(p - along) < absf(best - along):
			best = p
	return best


func chop(_by: Player, hit: Dictionary, hard := 1.0) -> Dictionary:
	var litter := Trees.of(self).litter
	if hit.has("crown") or places.is_empty():
		_chop_crown()
		return {"before": 0.0, "through": 0.35, "soft": true}
	var place := _nearest_place(hit.along)
	var before: float = _deep.get(place, 0.0)
	var deep := before + EACH_BLOW * hard * randf_range(0.95, 1.08)
	_deep[place] = deep
	var along := place / size
	var way := _bare.way(along)
	var up := global_basis.inverse() * Vector3.UP
	up = (up - way * up.dot(way))
	up = (up.normalized() * 1.0 + (hit.side as Vector3) * 0.35).normalized() if up.length() > 0.1 else hit.side as Vector3
	var r := _bare.thick(along)
	var turn := int(before / EACH_BLOW) % 2 == 0
	_wood.wedge(_bare.at(along), way, up, r, minf(deep, 1.05) * 2.0 * r, 1.5 if turn else 2.1, 2.1 if turn else 1.5)
	var at := global_transform * line.at(place) + (global_basis * up).normalized() * line.thick(place)
	litter.chips(at, (global_basis * up).normalized() * 0.7 + (hit.out as Vector3) * 0.5, 9, 1.0)
	if deep >= 0.98:
		_part_at(place)
	return {"before": before * 2.0 * line.thick(place), "through": minf(deep, 1.0), "at": at}


## It comes apart here, and both ends drop.
func _part_at(place: float) -> void:
	WorldSounds.play_at(&"tree_crack", to_global(line.at(place)), -14.0, 1.35)
	WorldSounds.play_at(&"log_drop", to_global(line.at(place)), -9.0, 0.95)
	var other := FallenTrunk.new()
	other.size = size
	other.line = line
	other._bare = _bare
	other.nuts = nuts
	other.low = place
	other.high = high
	other.crowned = crowned
	get_parent().add_child(other)
	other.global_transform = global_transform
	other._build(trunk, leaves, torn, _wood.copy())
	other.torn.hide()
	other.leaves.visible = crowned
	other._leaf_paint.set_shader_parameter(&"nuts", float(nuts))
	var way := _bare.way(place / size)
	var thick := _bare.thick(place / size)
	other._wood.end(_bare.at(place / size), -way, way, thick)
	_wood.end(_bare.at(place / size), way, way, thick)
	for p in places:
		if p > place + 0.01:
			other.places.append(p)
			if _deep.has(p):
				other._deep[p] = _deep[p]
	places = PackedFloat32Array(Array(places).filter(func(p: float) -> bool: return p < place - 0.01))
	high = place
	crowned = false
	leaves.hide()
	for piece: FallenTrunk in [self, other]:
		piece._after_a_cut()


func _after_a_cut() -> void:
	if places.is_empty() and not crowned:
		_become_a_log()
		return
	_lids()
	_shapes()
	state = State.SETTLING
	_clock = 0.0
	_still = 0.0
	collision_layer = 32
	collision_mask = 1 | 2 | 32
	freeze = false
	mass = maxf((high - low) * 48.0, 12.0)
	reset_physics_interpolation()


## How the log between two places lies now: where, and how long and thick it is.
func log_between(from: float, to: float) -> Dictionary:
	var mid := (from + to) * 0.5
	var z := global_basis * (line.at(to) - line.at(from)).normalized()
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.05 else (global_basis.x - z * global_basis.x.dot(z)).normalized() # it stands on its end
	return {"at": Transform3D(Basis(x, z.cross(x), z), to_global(line.at(mid))), "thick": line.thick(mid) / FelledLog.THICK, "long": (to - from) / FelledLog.LONG}


func _become_a_log() -> void:
	var l := log_between(low, high)
	var one := Loose.of(self).drop(&"log", l.at, linear_velocity + Vector3.UP * 0.45, {"thick": l.thick, "long": l.long})
	one.angular_velocity = Vector3(randf_range(-0.3, 0.3), randf_range(-0.25, 0.25), randf_range(-0.3, 0.3))
	queue_free()
	hide()
	collision_layer = 0


func _chop_crown() -> void:
	_crown_blows += 1
	var litter := Trees.of(self).litter
	var at := tip()
	litter.leaves(at + Vector3.UP * 0.5, 12, 1.0, Vector3.UP * 1.6)
	WorldSounds.play_at(&"leaves", at, -11.0)
	if _crown_blows < CROWN_BLOWS:
		return
	shed_crown()
	if places.is_empty():
		litter.chips(at, Vector3.UP, 12, 0.9)
		queue_free()
		hide()
		collision_layer = 0
	else: # the thin end is no good for anything
		high = places[-1]
		places.remove_at(places.size() - 1)
		_wood.end(_bare.at(high / size), _bare.way(high / size), _bare.way(high / size), _bare.thick(high / size))
		_after_a_cut()


## The leaves come away one by one, and the last of the coconuts with them.
func shed_crown() -> void:
	crowned = false
	leaves.hide()
	var at := tip()
	for i in FRONDS:
		var a := TAU * i / FRONDS + randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0.0, sin(a))
		var lie := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, randf_range(-0.25, 0.25)), at + out * randf_range(0.5, 1.1) + Vector3.UP * (0.25 + 0.09 * i))
		Loose.of(self).drop(&"palm_leaf", lie, out * randf_range(0.4, 1.2) + Vector3.UP * 0.8)
	for i in mini(nuts, 2):
		Loose.of(self).drop(&"coconut", Transform3D(Basis.IDENTITY, at + Vector3(randf_range(-0.3, 0.3), 0.4, randf_range(-0.3, 0.3))), Vector3(randf_range(-0.8, 0.8), 1.2, randf_range(-0.8, 0.8)))
	nuts = 0


# ---------------------------------------------------------------- saving

## It is saved as the logs it is good for, and its leaves.
func pack() -> Dictionary:
	var out := []
	var from := low
	for p in places:
		var l := log_between(from, p)
		out.append({"at": Loose._numbers(l.at), "thick": snappedf(l.thick, 0.01), "long": snappedf(l.long, 0.01)})
		from = p
	return {"logs": out, "leaves": Loose._numbers(Transform3D(Basis.IDENTITY, tip())) if crowned else []}
