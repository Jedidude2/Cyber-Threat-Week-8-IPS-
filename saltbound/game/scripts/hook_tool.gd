class_name HookTool
extends HandTool
## A grapple on a rope. Hold to wind up, let go to throw, then hold again to pull it in with whatever it caught.

enum State { IN_HAND, WINDING, FLYING, OUT, BACK }

const LONGEST := 27.0 ## metres of rope
const WIND_UP := 0.85 ## seconds until a throw is at its strongest
const SLOWEST := 7.0 ## metres a second, for a flick
const FASTEST := 25.0 ## and at full strength. Look straight at something 20 metres off and this just gets there
const GRAVITY := 11.0
const PULL := 5.8 ## metres a second when you haul it in
const CATCH := 1.15 ## how close something has to be to get caught

var state := State.IN_HAND
var power := 0.0
var pulling := false
var caught: Array[Flotsam] = []
var load_on: Carried = null ## something too heavy to pull out of the water, such as a log. It is towed instead

@onready var head: Node3D = $Head
@onready var line: RopeLine = $Line
@onready var slack: RopeLine = $Slack ## between your hands
@onready var tail: RopeLine = $Tail ## and on down from the last one
@onready var in_hand: Node3D = $"../Right/HookInHand"

var _speed := Vector3.ZERO
var _aboard: Ship = null
var _back := 0.0
var _from := Vector3.ZERO
var _until_tug := 0.0
var _pulls := 0.0 # hand over hand
var _stuck_for := 0.0 # seconds that a log has not come any nearer


func _ready() -> void:
	process_priority = 11 # after the hands have moved
	head.top_level = true
	line.top_level = true
	slack.top_level = true
	tail.top_level = true
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	(player.get_node("Controls") as PlayerInput).interrupted.connect(func() -> void: # opening a menu is not a throw
		if state == State.WINDING:
			put_away())
	_stow()


## Called every physics step while this is what you are holding.
func work(delta: float) -> void:
	var c := player.controls
	if player.mode != Player.Mode.WALK:
		return
	match state:
		State.IN_HAND:
			if player.hands.ready_to_use() and c.take(&"use_tool", 0.2):
				state = State.WINDING
				power = 0.0
		State.WINDING:
			power = minf(power + delta / WIND_UP, 1.0)
			if c.take(&"aim"):
				state = State.IN_HAND
				power = 0.0
			elif not c.held(&"use_tool"):
				_throw()
		State.OUT:
			pulling = c.held(&"use_tool")
			if c.take(&"aim"):
				put_away()


func _physics_process(delta: float) -> void:
	match state:
		State.FLYING: _fly(delta)
		State.OUT: _lie(delta)
		State.BACK:
			_back = minf(_back + delta / 0.28, 1.0)
			head.global_position = _from.lerp(_hand(), _back)
			if _back >= 1.0:
				_stow()


func _throw() -> void:
	state = State.FLYING
	var look := -player.camera.global_basis.z
	var up := deg_to_rad(11.0) * (1.0 - clampf(look.y, 0.0, 1.0)) # a little lift, so aiming at something reaches it
	look = look.rotated(player.camera.global_basis.x, up)
	_speed = look * lerpf(SLOWEST, FASTEST, power)
	if player.ship:
		_speed += player.ship.velocity_at(player.global_position) * Vector3(1.0, 0.5, 1.0) # it leaves your hand with the speed of the deck
	head.global_position = player.camera.global_position + player.camera.global_basis * Vector3(0.16, 0.05, -0.35)
	head.show()
	head.reset_physics_interpolation()
	line.show()
	in_hand.hide()
	power = 0.0
	player.sounds.play("throw", -14.0)
	player.controls.rumble(0.25, 0.1, 0.08)


func _fly(delta: float) -> void:
	var from := head.global_position
	_speed.y -= GRAVITY * delta
	var to := from + _speed * delta
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if n.call(&"touched_by", from, to, 0.45):
			n.call(&"startle")
			_speed *= Vector3(-0.15, 0.2, -0.15)
			to = from
			WorldSounds.play_at(&"knock", from, -12.0, 0.8)
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
	var hit := head.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		to = hit.position + (hit.normal as Vector3) * 0.07
		_aboard = hit.collider as Ship
		_land()
		WorldSounds.play_at(&"knock", to, -14.0, 1.15)
	elif to.y < Sea.height_at(to.x, to.z):
		_land()
		WorldSounds.play_at(&"splash_small", to, -13.0, 1.1)
		Bits.splash(self, to, 0.5)
	elif to.distance_to(_hand()) > LONGEST:
		_speed = Vector3(_speed.x * 0.1, _speed.y, _speed.z * 0.1)
	_turn_head(_speed)
	head.global_position = to
	_catch_near(to, 0.8)


func _land() -> void:
	state = State.OUT
	_speed = Vector3.ZERO
	pulling = false


func _lie(delta: float) -> void:
	if load_on:
		_tow_it(delta)
		return
	var at := head.global_position
	if _aboard:
		at = _aboard.carry(at)
	var hand := _hand()
	var way := Vector3(hand.x - at.x, 0.0, hand.z - at.z)
	if pulling:
		if way.length() < 1.25:
			_arrive()
			return
		var heavy := maxf(1.0 - 0.06 * caught.size(), 0.62)
		at += way.normalized() * PULL * heavy * player.needs.pace() * delta
		if _aboard == null:
			at += _towed() * delta # the rope is tight, so it comes along with the ship you stand on
		_pulls += delta / 0.92 * heavy
		_turn_head(-way)
		_until_tug -= delta
		if _until_tug <= 0.0:
			_until_tug = 0.46
			player.sounds.play("tug", -23.0, 0.08)
	elif not _aboard:
		var drift := Drift.of(self)
		if drift:
			at += Vector3(drift.flow.x, 0.0, drift.flow.y) * 0.4 * delta
		if way.length() > LONGEST and _towed() != Vector3.ZERO: # the ship sails off with the end of the rope in your hands
			at += way.normalized() * (way.length() - LONGEST)
			way = way.limit_length(LONGEST)
	if way.length() > LONGEST + 2.0:
		put_away()
		return
	# Over the deck it slides along the boards. Everywhere else it floats, or lies on the bottom where that is higher.
	var want := Sea.height_at(at.x, at.z) - 0.03
	_aboard = null
	var ship := player.ship
	if ship:
		var p := ship.to_local(at)
		if ship.deck.covers(p, 0.12):
			want = ship.to_global(Vector3(p.x, 0.10, p.z)).y
			_aboard = ship
	if _aboard == null:
		var down := PhysicsRayQueryParameters3D.create(Vector3(at.x, maxf(at.y, want) + 1.0, at.z), Vector3(at.x, want - 0.1, at.z), Player.GROUND)
		var ground := head.get_world_3d().direct_space_state.intersect_ray(down)
		if not ground.is_empty():
			want = ground.position.y + 0.06
	at.y = lerpf(at.y, want, 1.0 - exp(-15.0 * delta))
	head.global_position = at
	_catch_near(at, CATCH)
	for i in caught.size():
		var f := caught[i]
		if is_instance_valid(f):
			var a := i * 2.4
			var beside := Vector3(cos(a), 0.0, sin(a)) * (0.0 if i == 0 else 0.28 + 0.035 * i)
			f.tow(f.global_position.lerp(at + beside + Vector3.UP * (f.sits_at + 0.04 * i), 1.0 - exp(-13.0 * delta)))


## Hauls a log along on the end of the rope. It is let go beside you, ready to be picked up.
func _tow_it(delta: float) -> void:
	if not is_instance_valid(load_on) or load_on.state != Carried.State.TOWED:
		load_on = null
		_pull_back()
		return
	var hand := _hand()
	var way := Vector3(hand.x - load_on.global_position.x, 0.0, hand.z - load_on.global_position.z)
	if pulling:
		load_on.tow(hand, PULL * 0.5 * player.needs.pace())
		_until_tug -= delta
		if _until_tug <= 0.0:
			_until_tug = 0.62
			player.sounds.play("tug", -20.0, 0.08, 0.8)
			player.controls.rumble(0.0, 0.35, 0.12)
	# up against the side of the raft is as near as it gets
	_stuck_for = _stuck_for + delta if pulling and way.length() < 4.5 and load_on.linear_velocity.length() < 0.3 else 0.0
	if way.length() > LONGEST + 3.0:
		put_away()
	elif pulling and (way.length() < load_on.size.z * 0.5 + 0.75 or _stuck_for > 0.8):
		put_away()
	else: # the prongs hold on to the near end
		var along := load_on.global_basis.z * (1.0 if load_on.global_basis.z.dot(way) >= 0.0 else -1.0)
		head.global_position = load_on.global_position + along * load_on.size.z * 0.42 + Vector3.UP * load_on.size.y * 0.5
		_turn_head(-way)


func _catch_big(at: Vector3, radius: float) -> void:
	if load_on or not caught.is_empty() or Loose.of(self) == null:
		return
	for thing in Loose.of(self).all():
		if thing.hookable and thing.state == Carried.State.LOOSE:
			var p := thing.global_transform.affine_inverse() * at
			p.z -= clampf(p.z, -thing.size.z * 0.5, thing.size.z * 0.5)
			if p.length() < radius:
				load_on = thing
				_stuck_for = 0.0
				thing.state = Carried.State.TOWED
				_land()
				WorldSounds.play_at(&"stab_hit", at, -13.0, 0.8)
				Bits.splash(self, at, 0.4)
				player.controls.rumble(0.6, 0.6, 0.16)
				return


func _catch_near(at: Vector3, radius: float) -> void:
	_catch_big(at, radius)
	var drift := Drift.of(self)
	if drift == null:
		return
	for f in drift.near(at, radius):
		if absf(f.global_position.y - at.y) < 1.1:
			f.state = Flotsam.State.HOOKED
			caught.append(f)
			WorldSounds.play_at(&"catch", at, -14.0, minf(0.95 + caught.size() * 0.07, 1.5))
			Bits.splash(self, at, 0.45)
			player.controls.rumble(0.5, 0.2, 0.12)
			player.hooked.emit(f)


func _arrive() -> void:
	var room := player.pockets.spare()
	var order := 0
	for f in caught:
		if not is_instance_valid(f):
			continue
		if f.fits(room):
			f.give_to(player, order)
			order += 1
		else:
			f.refuse(player)
			f.let_go()
	caught.clear()
	_pull_back()


## How fast the ship you stand on is taking your end of the rope along.
func _towed() -> Vector3:
	return player.ship.travel_at(player.global_position) if player.ship and player.ship.speed() > 0.3 else Vector3.ZERO


## Drops whatever it had and comes straight back.
func put_away() -> void:
	power = 0.0
	if state == State.IN_HAND or state == State.BACK:
		return
	if state == State.WINDING:
		state = State.IN_HAND
		return
	for f in caught:
		if is_instance_valid(f):
			f.let_go()
	caught.clear()
	if is_instance_valid(load_on) and load_on.state == Carried.State.TOWED:
		load_on.state = Carried.State.LOOSE
	load_on = null
	_pull_back()


func _pull_back() -> void:
	state = State.BACK
	pulling = false
	_back = 0.0
	_from = head.global_position


func _stow() -> void:
	state = State.IN_HAND
	_aboard = null
	head.hide()
	line.hide()
	in_hand.visible = (get_parent() as Hands).shows(&"hook") # you may have swapped to something else while it was out


func _turn_head(way: Vector3) -> void:
	if way.length() > 0.1 and absf(way.normalized().y) < 0.98:
		head.global_basis = head.global_basis.slerp(Basis.looking_at(way), 0.25).orthonormalized()


## Where the rope leaves your hands.
func _hand() -> Vector3:
	return player.camera.global_transform * Vector3(0.10, -0.26, -0.48)


func _process(_delta: float) -> void:
	if line.visible:
		var hands := player.hands
		var from := hands.right.global_position
		if state == State.FLYING: # it runs out of the coil
			from = hands.left.global_transform * Vector3(0.0, 0.02, -0.04)
		elif hands.left.global_position.distance_squared_to(head.global_position) < from.distance_squared_to(head.global_position):
			from = hands.left.global_position # out of whichever hand is further along it
		var there := head.get_global_transform_interpolated() * Vector3(0, 0, 0.25)
		var long := from.distance_to(there)
		line.draw(from, there, long * (0.012 if pulling else (0.05 if state == State.OUT else 0.02)))
		slack.visible = state == State.OUT
		if slack.visible: # from hand to hand, and down past your feet
			var first := hands.right.global_position if from != hands.right.global_position else hands.left.global_position
			var down := player.camera.global_transform * Vector3(0.02, -0.75, -0.34)
			slack.draw(from, first, 0.02)
			tail.draw(first, down, 0.03)
		tail.visible = slack.visible
	else:
		slack.hide()
		tail.hide()


## Hand over hand along the rope. "t" counts pulls. Each hand hauls for a bit more than half of the time, then lets go and reaches out.
func _haul(t: float) -> Array:
	var p := fposmod(t, 1.0)
	if p < 0.58:
		return [lerpf(0.17, -0.10, smoothstep(0.0, 1.0, p / 0.58)), 0.0]
	var q := (p - 0.58) / 0.42
	return [lerpf(-0.10, 0.17, smoothstep(0.0, 1.0, q)), sin(q * PI)]


func pose() -> Array[Transform3D]:
	var t := Time.get_ticks_msec() / 1000.0
	match state:
		State.WINDING:
			var shiver := sin(t * 40.0) * 0.0025 * float(power >= 1.0)
			var k := smoothstep(0.0, 1.0, power)
			return [Hands.at(Vector3(0.25 + 0.09 * k + shiver, -0.205 + 0.155 * k, -0.42 + 0.06 * k), Vector3(50 + 62 * k, 14 - 8 * k, -6 - 12 * k)),
				Hands.at(Vector3(-0.21, -0.185 + 0.02 * k, -0.45 - 0.06 * k), Vector3(6 + 6 * k, -66, 0))]
		State.FLYING, State.BACK:
			return [Hands.at(Vector3(0.15, -0.13, -0.60), Vector3(-8, 6, -60)), Hands.at(Vector3(-0.19, -0.165, -0.50), Vector3(10, -60, 0))]
		State.OUT:
			# both fists lie along the rope, wherever it goes, as far as arms can
			var eyes := player.camera.global_transform.affine_inverse()
			var there := eyes * head.global_position
			var middle := Vector3(0.05, -0.235, -0.43)
			var way := (there - middle).normalized()
			var off := way.angle_to(Vector3.FORWARD)
			if off > 0.6:
				way = Vector3.FORWARD.slerp(way, 0.6 / off) if off < 3.0 else Vector3.FORWARD
			var along := Basis.looking_at(way)
			var a := _haul(_pulls)
			var b := _haul(_pulls + 0.5)
			return [Transform3D(along, middle + way * a[0] + Vector3(0.035, 0.035, 0.0) * a[1]), Transform3D(along, middle + way * b[0] + Vector3(-0.045, 0.030, 0.0) * b[1])]
	return [Hands.at(Vector3(0.25, -0.205, -0.42), Vector3(50, 14, -6)), Hands.at(Vector3(-0.215, -0.190, -0.44), Vector3(6, -66, 0))]


func grips() -> Array[StringName]:
	match state:
		State.FLYING, State.BACK:
			return [&"rest", &"thick"]
		State.OUT: # a hand that reaches out has let go
			return [&"rest" if _haul(_pulls)[1] > 0.25 else &"fist", &"rest" if _haul(_pulls + 0.5)[1] > 0.25 else &"fist"]
	return [&"hold", &"thick"]
