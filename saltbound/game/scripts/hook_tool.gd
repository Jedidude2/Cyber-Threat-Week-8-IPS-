class_name HookTool
extends Node3D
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

@onready var player: Player = owner
@onready var head: Node3D = $Head
@onready var line: RopeLine = $Line
@onready var in_hand: Node3D = $"../Right/HookInHand"

var _speed := Vector3.ZERO
var _aboard: Ship = null
var _back := 0.0
var _from := Vector3.ZERO
var _until_tug := 0.0


func _ready() -> void:
	process_priority = 11 # after the hands have moved
	head.top_level = true
	line.top_level = true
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
		_speed += player.ship.velocity_at(player.global_position) * 0.5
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
		_turn_head(-way)
		_until_tug -= delta
		if _until_tug <= 0.0:
			_until_tug = 0.46
			player.sounds.play("tug", -23.0, 0.08)
	elif not _aboard:
		var drift := Drift.of(self)
		if drift:
			at += Vector3(drift.flow.x, 0.0, drift.flow.y) * 0.4 * delta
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


func _catch_near(at: Vector3, radius: float) -> void:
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
	var room := player.pockets.room()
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
		var fist := player.hands.right.global_position
		var there := head.get_global_transform_interpolated() * Vector3(0, 0, 0.25)
		var long := fist.distance_to(there)
		line.draw(fist, there, long * (0.012 if pulling else (0.05 if state == State.OUT else 0.02)))


func pose() -> Array[Transform3D]:
	var t := Time.get_ticks_msec() / 1000.0
	match state:
		State.WINDING:
			var shiver := sin(t * 40.0) * 0.0025 * float(power >= 1.0)
			var k := smoothstep(0.0, 1.0, power)
			return [Hands.at(Vector3(0.25 + 0.08 * k + shiver, -0.215 + 0.115 * k, -0.46 + 0.04 * k), Vector3(40 + 58 * k, 12 - 4 * k, -6 - 10 * k)),
				Hands.at(Vector3(-0.235, -0.243 + 0.013 * k, -0.49 - 0.06 * k), Vector3(18 + 6 * k, -26, 8))]
		State.FLYING, State.BACK:
			return [Hands.at(Vector3(0.13, -0.17, -0.60), Vector3(-6, 16, 0)), Hands.at(Vector3(-0.17, -0.255, -0.50), Vector3(12, -26, 8))]
		State.OUT:
			var a := t * TAU / 0.92
			var go := 0.10 if pulling else 0.0
			return [Hands.at(Vector3(0.13, -0.225 + 0.02 * sin(a) * float(pulling), -0.50 + go * cos(a)), Vector3(4, 20, 0)),
				Hands.at(Vector3(-0.03, -0.265 - 0.02 * sin(a) * float(pulling), -0.54 - go * cos(a)), Vector3(4, -16, 0))]
	return [Hands.at(Vector3(0.25, -0.215, -0.46), Vector3(40, 12, -6)), Hands.at(Vector3(-0.25, -0.255, -0.48), Vector3(18, -26, 8))]
