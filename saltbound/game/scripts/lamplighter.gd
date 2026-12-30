class_name Lamplighter
extends NamedBeast
## The Lamplighter: a great barracuda as long as a man, that lives in the shade of the drowned light and goes for whatever shines.
## An old spoon hangs from his jaw on a rusty hook, and it flashes each time he turns.
##
## He hangs dead still, turns his nose at you, and comes like an arrow, in a straight line that he can't change. Step aside and he
## is slow for a moment. Somebody on the raft he jumps for, right over the deck, so crouch, or meet him in the air with a spear.
## Later he comes from below and starts without going. He is a fish, and this ends the way it does with fish.

const HANGS := Vector2(3.2, 5.0) ## seconds that he hangs there
const AIMS := [1.05, 0.95, 0.85] ## and that his nose is on you before he comes. Shorter as he learns
const DART := 13.0 ## metres a second
const DART_FOR := 15.0 ## metres
const LEAP_FROM := 6.5 ## metres out from the raft
const LEAP_UP := 0.50 ## radians
const LIES := 3.4 ## seconds he lies on the deck when he doesn't make it across

var fish: LiveFish = null
var flash := 0.0 ## the spoon

var _straight := Vector3.FORWARD
var _gone := 0.0
var _feints := 0
var _got := false
var _then := Transform3D.IDENTITY
var _flop := 0.0

@onready var _spoon := $Spoon as Node3D
@onready var _glint := $Spoon/Glint as Node3D


func own_numbers() -> Dictionary:
	return {"harm": 20.0, "cruise": 3.0, "fast": 9.0, "rest": Vector2(7.0, 9.0), "stays": 999.0}


func _ready() -> void:
	super()
	fish = LiveFish.make(&"barracuda", 46.0)
	fish.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fish.name = "Fish"
	add_child(fish)
	fish.remove_from_group(&"live_fish")


func ring() -> float:
	return 6.5


func _top() -> float:
	return Sea.height_at(_at.x, _at.z) - 0.75


func next_move() -> void:
	if act == 0 and _before != &"take" and randf() < 0.5 and take():
		return
	begin(&"round", randf_range(HANGS.x, HANGS.y))


## He hangs in the water, side on, and lets the spoon turn.
func go_about(delta: float) -> void:
	var who := target
	if who == null:
		super(delta)
		return
	var dry := who.mode != Player.Mode.SWIM
	var c := who.global_position if not dry else _beside_the_raft(who) if is_aboard(who) else centre()
	var off := _at - c
	off.y = 0.0
	if off.length() < 0.5:
		off = Vector3.RIGHT
	var wide := LEAP_FROM if dry else ring()
	if dry and is_aboard(who): # straight out from the side they stand at
		var out := c - world.ship.global_position
		out.y = 0.0
		off = out
	var spot := c + off.normalized() * wide
	spot.y = -1.1 if dry else clampf(who.camera.global_position.y - (0.2 if act == 0 else 2.6), maxf(_ground_at(spot) + 0.8, -10.0), -0.9)
	var far := _at.distance_to(spot)
	if far > 1.4:
		_swim(spot, clampf(far * 1.3, 0.8, 5.5), delta, 2.6)
	else:
		_speed = move_toward(_speed, 0.0, 4.0 * delta)
		_turn_to((c - _at).cross(Vector3.UP) * _way, 1.6, delta)
		_at.y = lerpf(_at.y, spot.y, 1.0 - exp(-1.5 * delta))
		_place()
	flash = maxf(flash, 0.5 + 0.5 * sin(_here * 3.1))
	_want_gape = 0.25 + 0.12 * sin(_here * 1.4)
	if left > 0.0 or far > 3.0:
		if left < -8.0:
			break_off(c, 3.0)
		return
	var all := Dangers.of(self)
	if dry and not is_aboard(who):
		if not take():
			begin(&"round", 3.0)
	elif not dry and all and not all.claim(self, who, 6.0):
		begin(&"round", 2.0)
	else:
		_feints = 1 if act == 2 and randf() < 0.6 else 0
		begin(&"aim", AIMS[act])
		warned.emit(who)
		WorldSounds.play_at(&"growl_low", _at, 1.0, 1.7)


func act_out(delta: float) -> void:
	match doing:
		&"aim": _take_aim(delta)
		&"dart": _dart(delta)
		&"leap": _leap(delta)
		&"flop": _lie_on_the_deck(delta)
		_: super(delta)


## Nose at you, spoon flashing. That is the sign, and the line he will come along.
func _take_aim(delta: float) -> void:
	if target == null:
		break_off(centre(), 4.0)
		return
	var dry := target.mode != Player.Mode.SWIM
	var goal := target.global_position + Vector3.UP * 1.25 if dry else _chest(target)
	var to := goal - _at
	_speed = move_toward(_speed, 0.0, 8.0 * delta)
	_for_raft = false
	if left > 0.22: # after that he can't change his mind
		_turn_to(to, 6.0, delta)
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 1.0 - exp(-7.0 * delta))
		_pitch = lerpf(_pitch, LEAP_UP if dry else clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.2), 1.0 - exp(-8.0 * delta))
		_straight = to.normalized()
	flash = 1.0
	_want_gape = 0.6
	_place()
	Feel.hold(target, &"creak", 0.35)
	if left > 0.0:
		return
	if _feints > 0:
		_feints -= 1
		_at += _straight * 0.4
		begin(&"aim", 0.75)
		_shake = 1.0
		return
	_gone = 0.0
	_got = false
	if dry:
		_jump(to)
	else:
		begin(&"dart", 2.0)
		WorldSounds.play_at(&"throw", _at, -4.0, 0.7)


func _dart(delta: float) -> void:
	_speed = move_toward(_speed, DART, 60.0 * delta)
	var step := _straight * _speed * delta
	_yaw = atan2(-_straight.x, -_straight.z)
	_pitch = asin(clampf(_straight.y, -1.0, 1.0))
	_want_gape = 1.0
	if not _clear(_at, _at + step + _straight * 0.9) or _at.y + step.y > Sea.height_at(_at.x, _at.z) - 0.2:
		step = Vector3.ZERO
		_gone = DART_FOR
	_at += step
	_gone += step.length()
	_place()
	if prey and not _got:
		var close := Geometry3D.get_closest_point_to_segment(_chest(prey), _at, _at + _straight * absf(nose_at))
		if close.distance_to(_chest(prey)) < 0.62:
			_got = true
			_let_go()
			if not Dangers.takes_a_fish(prey, close):
				var wits := Wits.of(prey)
				if wits:
					wits.bitten(self, numbers.harm, _straight, close, 0.7)
				else:
					prey.needs.harm(numbers.harm, &"bite")
			bit.emit(prey)
	if _gone >= DART_FOR or left <= 0.0:
		_let_go()
		if _got:
			break_off(_at - _straight, randf_range(numbers.rest.x, numbers.rest.y))
		else:
			begin(&"dazed", DAZED + 0.2)


## Over the deck, at the height of the chest of somebody who stands.
func _jump(to: Vector3) -> void:
	var flat := Vector3(to.x, 0.0, to.z)
	var far := maxf(flat.length(), 2.0)
	var high := maxf(to.y, 0.4)
	var a := clampf(LEAP_UP, atan2(high, far) + 0.12, 1.1)
	var quick := sqrt(9.8 * far * far / (2.0 * cos(a) * cos(a) * maxf(far * tan(a) - high, 0.3)))
	_fly = flat.normalized() * quick * cos(a) + Vector3.UP * quick * sin(a)
	begin(&"leap", 5.0)
	Bits.splash(self, _surface(_at), 1.8)
	WorldSounds.play_at(&"splash_big", _at, -3.0, 1.3)


func _leap(delta: float) -> void:
	_fly.y -= 9.8 * delta
	_at += _fly * delta
	_straight = _fly.normalized()
	_yaw = atan2(-_fly.x, -_fly.z)
	_pitch = asin(clampf(_straight.y, -1.0, 1.0))
	_speed = 6.0
	_want_gape = 1.0
	flash = 1.0
	_place()
	if not _got:
		for who in world.players:
			if who.mode != Player.Mode.WALK or who.needs.health <= 0.0:
				continue
			var tall := 0.95 if who.crouching else 1.65
			var near := Geometry3D.get_closest_points_between_segments(_at - _straight * 0.7, _at + _straight * 0.9, who.global_position + Vector3.UP * 0.3, who.global_position + Vector3.UP * tall)
			if near[0].distance_to(near[1]) < 0.42:
				_got = true
				var wits := Wits.of(who)
				if wits:
					wits.bitten(self, float(numbers.harm) * 0.8, _straight, near[0], 0.8)
				who.velocity += Vector3(_straight.x, 0.0, _straight.z) * 3.5 + Vector3.UP * 1.5
				bit.emit(who)
	var ship := world.ship
	var on_ship := ship.to_local(_at)
	if _fly.y < 0.0 and on_ship.y < 0.35 and ship.deck.covers(on_ship, 0.1):
		_at = ship.to_global(Vector3(on_ship.x, 0.22, on_ship.z))
		_land_on_deck()
	elif _fly.y < 0.0 and _at.y < Sea.height_at(_at.x, _at.z) - 0.4:
		Bits.splash(self, _surface(_at), 1.6)
		WorldSounds.play_at(&"splash_big", _at, -5.0, 1.2)
		_let_go()
		_pitch = -0.2
		_speed = 2.0
		begin(&"dazed", DAZED + 0.4)


func _land_on_deck() -> void:
	begin(&"flop", LIES)
	WorldSounds.play_at(&"fish_flop", _at, 0.0, 0.7)
	world.ship.thump(_at, 6.0)
	_fear = world.ship.to_local(_at) # where he lies on the raft


## He throws himself about on the boards until he finds the edge.
func _lie_on_the_deck(delta: float) -> void:
	var ship := world.ship
	_flop -= delta
	if _flop <= 0.0:
		_flop = randf_range(0.28, 0.5)
		_yaw += randf_range(-0.9, 0.9)
		var out := Vector3(signf(_fear.x), 0.0, 0.0) if absf(_fear.x) > absf(_fear.z) else Vector3(0.0, 0.0, signf(_fear.z))
		_fear += out * randf_range(0.10, 0.30)
		WorldSounds.play_at(&"fish_flop", _at, -4.0, 0.7)
		_shake = 1.0
	_speed = 4.0
	_pitch = 0.25 * absf(sin(since * 11.0))
	_want_roll = 1.3
	_want_gape = 0.5 + 0.5 * sin(since * 9.0)
	_at = ship.to_global(Vector3(_fear.x, 0.20 + 0.16 * absf(sin(since * 11.0)), _fear.z))
	_place()
	if left <= 0.0 or not ship.deck.covers(_fear, 0.2):
		var edge := _fear
		var best := 1e6
		for cell in ship.deck.floors:
			for side in ship.deck.open_sides(cell):
				var p := Deck.centre_of(cell) + Vector3(side.x, 0, side.y) * (Deck.CELL * 0.5 + 0.9)
				if p.distance_to(_fear) < best:
					best = p.distance_to(_fear)
					edge = p
		_at = ship.to_global(edge)
		_at.y = Sea.height_at(_at.x, _at.z) - 0.9
		Bits.splash(self, _surface(_at), 1.4)
		WorldSounds.play_at(&"splash_big", _at, -6.0, 1.3)
		roll = 0.0
		break_off(world.ship.global_position, 6.0)


## In the air or on the boards a hit counts twice.
func hurt(who: Player) -> void:
	var twice := doing in [&"leap", &"flop"] and wounds < grit - 1
	if twice and (_since_hit >= 0.5 or _since_hit <= 0.04):
		wounds += 1
	var lay := doing == &"flop"
	var flew := doing == &"leap"
	super(who)
	if fish:
		fish.hit_by(global_position, who.camera.global_position)
	if doing != &"worn" and (lay or flew):
		if flew: # knocked out of the air
			_fly = Vector3(_fly.x * 0.2, 1.0, _fly.z * 0.2)
			begin(&"leap", 3.0)
			_got = true
		else:
			begin(&"flop", 1.0)


func is_open() -> bool:
	return super() or doing == &"flop"


## Dead, belly up. He floats to whoever is there.
func _lie_there(delta: float) -> void:
	if fish and not fish.is_dead():
		fish.die()
	super(delta)
	_want_roll = PI * 0.92
	left = maxf(left, 5.0) # he won't get better
	_at.y = lerpf(_at.y, Sea.height_at(_at.x, _at.z) - 0.12, 1.0 - exp(-1.6 * delta))
	_place()


func jabbed(_who: Player) -> void:
	pass


func finish(who: Player) -> void:
	held_on = 0.0
	doing = &"done"
	ended.emit(who)
	leave(0.0)
	queue_free()


func words(who: Player) -> String:
	var wet := who.mode == Player.Mode.SWIM
	match doing:
		&"come", &"off": return "Something flashes in the dark. It will be back"
		&"round": return "He hangs there and grins. When his nose turns to you, he comes"
		&"take": return "He has the plate in his teeth. Now!" if phase == 1 else "He wants the plate. Get close to it"
		&"aim": return "His nose is on you. Dodge sideways when he goes" if wet else "He is going to jump. Crouch, or meet him with the spear"
		&"dart": return "Aside!"
		&"leap": return "Down!"
		&"flop": return "He is on the deck. Hit him!"
		&"dazed": return "He missed. He is slow now. Hit him!"
		&"worn": return "He is done. Haul him in"
	return ""


func last_words() -> String:
	return "haul him in"


# ---------------------------------------------------------------- how it looks

func _physics_process(delta: float) -> void:
	_then = global_transform
	flash = maxf(flash - delta * 1.8, 0.0)
	super(delta)


func _process(delta: float) -> void:
	if not visible or fish == null:
		return
	var at := _then.interpolate_with(global_transform, Engine.get_physics_interpolation_fraction())
	fish.global_transform = at
	fish.gape = lerpf(fish.gape, _want_gape, 1.0 - exp(-14.0 * delta))
	if not fish.is_dead():
		fish.driven(_speed, _turn, clampf(_shake, 0.0, 1.0) if doing not in [&"dart", &"leap", &"flop"] else 1.0)
	_spoon.global_transform = at * Transform3D(Basis(Vector3.RIGHT, 0.5 * sin(_here * 5.0)) * Basis(Vector3.UP, _here * 2.2), Vector3(0.05, -0.05, nose_at + 0.22))
	_glint.scale = Vector3.ONE * (0.6 + 2.4 * flash) # you always see a bit of it. That is how you know him in the dark
