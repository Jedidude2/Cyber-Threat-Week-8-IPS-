class_name NamedBeast
extends Predator
## One of the three animals that people in the harbour have a name for. It comes to a bait that has been put out for it (see
## beast_bait.gd), goes round, tries somebody, breaks off and comes back another way. Each time it has been hurt enough it learns
## something. What each one does by itself is in old_rags.gd, carpenter.gd and lamplighter.gd, and job_hunt.gd sends for them.
##
## It is always fair. Every attack has a sign first that you can see and feel, a way out of it, and afterwards the animal is slow
## and close for a moment. That moment is yours. It comes for people in the water and for people on the raft.

signal was_hit(who: Player, left: int) ## and how many more hits it can take
signal learned(act: int) ## it goes about it in a new way
signal worn_out ## it has no fight left. How it ends is up to the one who hunts it
signal ended(who: Player) ## and that is done

const COMES_FROM := 40.0 ## metres
const KEEPS_TO := 80.0 ## metres from the middle of its own ground
const NOTICES := 48.0 ## metres to somebody it takes an interest in
const RUN_UP := 19.0 ## metres of open water for a rush
const LOCKS := 7.0 ## metres before the end of a rush from where it can't turn any more
const BOILS := 2.3 ## seconds of bubbles before it comes up from below
const DAZED := 2.1 ## seconds after an attack that it is slow and close
const WORN := 18.0 ## seconds it lies there once it has no fight left
const REACH := 3.4 ## metres from your eyes to what you have to take hold of then
const HOLDS := 2.6 ## seconds you have to hold on
const SHAKES := 3.4 ## seconds it has the bait in its mouth and sees nothing else
const DRAGS := 1.1 ## metres a second that it pulls the bait along
const KNOCKS := 1.7 ## metres from the edge it hits: closer than that and on your feet, and you go over

@export var called := "" ## its name
@export var grit := 6 ## hits until it is worn out
@export var rides := 0.62 ## metres its middle is under the surface with its fin up
@export var fin_top := 0.94 ## and how far the tip of its fin is above its middle
@export var handle := Vector3.ZERO ## what you take hold of in the end, measured from its middle

var world: World
var ground := Vector3.ZERO ## the middle of where it lives
var bait: BeastBait = null
var target: Player = null ## who it has an eye on, in the water or on the raft
var wounds := 0
var act := 0 ## 0, 1 or 2. It is cleverer in each
var doing := &"away"
var phase := 0
var left := 0.0 ## seconds left of what it is doing
var since := 0.0 ## seconds it has been doing that
var held_on := 0.0 ## 0 to 1, how far somebody is with the last part
var roll := 0.0 ## how far it lies on its side

var _until_choose := 0.0
var _alone := 0.0 # seconds without anybody near
var _since_hit := 99.0
var _aim := Vector3.ZERO # where a rush or a rise goes, measured from the raft if it is for the raft
var _side_out := Vector3.ZERO # straight out from that side of the raft, measured the same way
var _for_raft := false
var _locked := false
var _fly := Vector3.ZERO # how it moves through the air
var _churn := 0.0
var _before := &"" # the move before this one, so that it doesn't do the same thing twice
var _want_roll := 0.0
var _until_fin := 0.0
var _boil: Boil = null

@onready var _wake := get_node_or_null(^"Wake") as MeshInstance3D
@onready var _foam: ShaderMaterial = (_wake.material_override as ShaderMaterial) if _wake else null
@onready var _worn: Array[Node] = find_children("Worn*", "MeshInstance3D", false, false) ## what is stuck in it, and has to bend with it


func _enter_tree() -> void: # not one of the hunters that dangers.gd sends by itself
	add_to_group(&"creatures")
	add_to_group(&"sharks")
	add_to_group(&"named_beasts")


func _ready() -> void:
	super()
	numbers = numbers.merged(own_numbers(), true)
	world = get_tree().current_scene as World
	if world == null and Jobs.of(self):
		world = Jobs.of(self).world


## What is different from the rest of its kind: harm, cruise, fast.
func own_numbers() -> Dictionary:
	return {}


# ---------------------------------------------------------------- what each of them does by itself

## Chooses the next thing to do, after it has gone round or broken off.
func next_move() -> void:
	begin(&"round", 10.0)


## Any move that is not one of the shared ones.
func act_out(_delta: float) -> void:
	begin(&"round", 6.0)


## One short line about what it is up to, for the top of the screen.
func words(_who: Player) -> String:
	return ""


## What the button does at the end.
func last_words() -> String:
	return "take hold"


# ---------------------------------------------------------------- what others do to it

func hurt(who: Player) -> void:
	if state == State.AWAY or doing in [&"leave", &"done"] or (_since_hit < 0.5 and _since_hit > 0.04): # one stab is one wound
		return
	if doing == &"worn":
		jabbed(who)
		return
	_since_hit = 0.0
	wounds += 1
	hits = wounds
	_sting = 1.0
	_shake = 1.0
	WorldSounds.play_at(&"stab_hit", global_position, -9.0)
	Wits.cloud(self, global_transform * Vector3(0, 0.1, -0.4), true, 0.7)
	if _at.y > _top() - 0.8:
		Bits.splash(self, _surface(_at), 1.3)
		WorldSounds.play_at(&"splash_big", _at, -9.0)
	who.struck.emit(self)
	_let_go()
	var before := act
	act = clampi(wounds * 3 / maxi(grit, 1), 0, 2)
	was_hit.emit(who, maxi(grit - wounds, 0))
	if wounds >= grit:
		state = State.CIRCLE
		begin(&"worn", WORN)
		worn_out.emit()
		return
	if act != before:
		learned.emit(act)
	stung(who)


## It has been hit and has more in it.
func stung(who: Player) -> void:
	break_off(who.global_position, randf_range(5.0, 7.5))


## Somebody stabs it when it has already given up.
func jabbed(who: Player) -> void:
	who.say("It has had enough. Leave the spear", 3.0)


## Bare hands on its nose turn it aside, and that is all.
func pushed(who: Player) -> void:
	if state == State.AWAY or doing in [&"worn", &"leave", &"off", &"done"]:
		return
	_sting = 0.2
	_shake = 0.6
	_let_go()
	break_off(who.global_position, randf_range(4.0, 6.0))


func startle() -> void:
	_shake = maxf(_shake, 0.3)


func driven_away(_by: Node3D) -> void:
	pass


func smell(_where: Vector3, _strength: float) -> void:
	pass


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	return doing != &"done" and super(from, to, radius)


## Sent off for a while, for example because somebody passed out. Its wounds are not forgotten.
func leave(_seconds: float) -> void:
	_let_go()
	state = State.AWAY
	doing = &"away"
	target = null
	prey = null
	_no_boil()
	hide()
	var all := Dangers.of(self)
	if all and all.kept_for == self:
		all.kept_for = null


# ---------------------------------------------------------------- coming

## Comes in from the deep to this bait. False if there is no way in.
func come_to(what: BeastBait, who: Player) -> bool:
	bait = what
	target = who
	var middle := centre()
	var best := -1e6
	var a := randf() * TAU
	for i in 18:
		var b := a + TAU * i / 18.0
		var p := middle + Vector3(cos(b), 0.0, sin(b)) * COMES_FROM
		var low := _ground_at(p)
		if low > -3.0:
			continue
		p.y = clampf(-5.0, low + 1.4, -1.8)
		if not _clear(p, p + Vector3.UP * 0.5):
			continue
		var score := minf(-low, 9.0) - i * 0.15 + (4.0 if _clear(p, Vector3(middle.x, -1.4, middle.z)) else 0.0) - (8.0 if Dangers.is_town_water(p) else 0.0)
		if score > best:
			best = score
			_at = p
	if best < -1e5:
		return false
	state = State.CIRCLE
	hits = wounds
	act = clampi(wounds * 3 / maxi(grit, 1), 0, 2)
	_here = 0.0
	_alone = 0.0
	_since_hit = 99.0
	_said_hello = false
	_way = [-1.0, 1.0].pick_random()
	_yaw = atan2(_at.x - middle.x, _at.z - middle.z)
	_pitch = 0.0
	roll = 0.0
	_speed = numbers.cruise
	_dodge = Vector3.ZERO
	begin(&"come", 25.0)
	_place()
	show()
	reset_physics_interpolation()
	var all := Dangers.of(self)
	if all:
		all.leave_it_to(self)
	arrived.emit(who)
	return true


func begin(what: StringName, seconds: float) -> void:
	if is_instance_valid(bait):
		bait.jaws = Vector3.INF
	if what != doing and doing not in [&"off", &"dazed", &"round"]:
		_before = doing
	doing = what
	left = seconds
	since = 0.0
	phase = 0
	_locked = false
	_want_roll = 0.0
	_no_boil()


## Away from here and down, out of sight, and back another way.
func break_off(from: Vector3, seconds: float) -> void:
	state = State.CIRCLE
	_fear = from
	_way = -_way if randf() < 0.4 else _way
	begin(&"off", seconds)


## Predator calls this when a bite is over, or when it has missed.
func _leave(from: Vector3, seconds: float, _for_good: bool) -> void:
	break_off(from, clampf(seconds, 4.0, 12.0))


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	if state == State.AWAY:
		return
	_here += delta
	since += delta
	left -= delta
	_until -= delta
	_since_hit += delta
	_until_fin -= delta
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_want_gape = 0.0
	_want_hunch = 0.0
	_want_sweep = 0.0
	_choose(delta)
	if state == State.AWAY: # nobody has been near for a long time, and it has just left
		return
	prey = target if target and target.mode == Player.Mode.SWIM else null
	if state == State.STRIKE:
		strike(delta)
	elif state == State.HOLD:
		_hold(delta)
	else:
		_mind(delta)
	roll = lerp_angle(roll, _want_roll, 1.0 - exp(-3.5 * delta))
	if not _said_hello and target and target.global_position.distance_to(_at) < 24.0:
		_said_hello = true
		WorldSounds.play_at(&"growl_low", _at, 2.0, 0.8)
		for who in world.players:
			Feel.play(who, &"growl", 0.9)


func _mind(delta: float) -> void:
	match doing:
		&"come": _come_in(delta)
		&"round": go_about(delta)
		&"off": _go_off(delta)
		&"rush": _rush(delta)
		&"rise": _rise(delta)
		&"take": _take(delta)
		&"dazed": _be_dazed(delta)
		&"worn": _lie_there(delta)
		&"leave": _go_for_good(delta)
		_: act_out(delta)


## Who is it after? Somebody in the water first, then somebody on the raft. It likes to stay with the same one.
func _choose(delta: float) -> void:
	_until_choose -= delta
	if is_instance_valid(target) and target.needs.health > 0.0 and (_until_choose > 0.0 or doing in [&"rush", &"rise"]):
		return
	_until_choose = 0.4
	var all := Dangers.of(self)
	var best: Player = null
	var least := NOTICES
	for who in world.players:
		if who.needs.health <= 0.0 or who.mode == Player.Mode.DOWN:
			continue
		var far := who.global_position.distance_to(_at) - (6.0 if who == target else 0.0)
		if who.mode == Player.Mode.SWIM:
			far -= 10.0
		elif not is_aboard(who):
			far += 14.0
		if all and not all.may_attack(self, who):
			far += 14.0
		if far < least:
			least = far
			best = who
	target = best
	_alone = 0.0 if best else _alone + 0.4
	if _alone > 30.0 and doing != &"leave":
		leave(0.0)


func is_aboard(who: Player) -> bool:
	return who.ship != null and who.ship == world.ship


## The middle of what it is interested in: the bait, or else whoever is there.
func centre() -> Vector3:
	if is_instance_valid(bait) and bait.is_out():
		return bait.place()
	return target.global_position if is_instance_valid(target) else ground


func _surface(at: Vector3) -> Vector3:
	return Vector3(at.x, Sea.height_at(at.x, at.z), at.z)


## With its fin out, whatever the waves do.
func _top() -> float:
	return Sea.height_at(_at.x, _at.z) - rides


func _fin_up(at: Vector3) -> Vector3:
	return Vector3(at.x, Sea.height_at(at.x, at.z) - rides, at.z)


func _come_in(delta: float) -> void:
	var goal := centre()
	_swim(Vector3(goal.x, -3.0, goal.z), float(numbers.cruise) * 1.7, delta, 1.4)
	if left <= 0.0 or Vector2(goal.x - _at.x, goal.z - _at.z).length() < ring() + 5.0:
		begin(&"round", 9.0)


## How wide it goes round.
func ring() -> float:
	return 11.0


## Round and round with its fin up while it makes up its mind.
func go_about(delta: float) -> void:
	var c := centre()
	if target:
		c = c.lerp(target.global_position, 0.4)
	go_round(_fin_up(c), ring(), float(numbers.cruise) * 1.25, delta)
	_fin_sound()
	if left <= 0.0:
		next_move()


func _fin_sound() -> void:
	if _until_fin <= 0.0 and _at.y > _top() - 0.3:
		_until_fin = randf_range(3.0, 5.0)
		WorldSounds.play_at(&"fin", _surface(_at), -11.0, 0.9)


func _go_off(delta: float) -> void:
	var out := _at - _fear
	out.y = 0.0
	var far := out.length()
	out = out.normalized() if far > 0.1 else _ahead()
	var home := Vector3(ground.x - _at.x, 0.0, ground.z - _at.z)
	var goal := _at + (out * (1.0 if far < 30.0 else -0.3) + out.cross(Vector3.UP) * _way * (0.4 if far < 20.0 else 1.4)).normalized() * 9.0
	if home.length() > KEEPS_TO:
		goal = _at + home.normalized() * 9.0
	goal.y = maxf(_seabed + 1.8, -8.5)
	_swim(goal, float(numbers.fast) * 0.72 if since < 2.2 else float(numbers.cruise) * 1.6, delta, 2.2)
	if left <= 0.0:
		next_move()


## Slow, and close enough to reach.
func _be_dazed(delta: float) -> void:
	_speed = move_toward(_speed, 0.5, 9.0 * delta)
	_swim(_fin_up(_at + _ahead() * 4.0), 0.6, delta, 0.5)
	if left <= 0.0:
		break_off(target.global_position if target else _at - _ahead(), randf_range(6.0, 9.0))


# ---------------------------------------------------------------- the bait

## Goes for the bait. False if there is none in the water.
func take() -> bool:
	if not is_instance_valid(bait) or not bait.is_out():
		return false
	begin(&"take", 16.0)
	return true


## It has it in its mouth and shakes it, and sees nothing else until it lets go. phase 1 is your moment.
func _take(delta: float) -> void:
	if not is_instance_valid(bait) or not bait.is_out() or (phase == 0 and left <= 0.0):
		break_off(_at - _ahead(), 4.0)
		return
	var at := bait.place() if phase == 0 else bait.hangs_at()
	var from := global_transform * mouth
	var gap := from.distance_to(at)
	if phase == 0:
		_fin_sound()
		_swim(at, lerpf(float(numbers.cruise) * 1.9, 4.6, 1.0 - smoothstep(2.0, 9.0, gap)) * _facing(at), delta, 2.4)
		_want_gape = 1.0 - smoothstep(1.4, 3.6, gap)
		if gap < 1.0:
			phase = 1
			since = 0.0
			bait.bitten()
			WorldSounds.play_at(&"bite_snap", at, -3.0, 0.8)
			Bits.splash(self, _surface(at), 1.4)
		return
	_want_gape = 0.22 + 0.16 * sin(since * 17.0)
	_shake = maxf(_shake, 0.55)
	_speed = 1.6
	_yaw = wrapf(_yaw + sin(since * 9.0) * 1.9 * delta, -PI, PI)
	_pitch = lerpf(_pitch, 0.12 * sin(since * 5.0), 1.0 - exp(-6.0 * delta))
	var want := at - global_basis * mouth
	want.y = _top() + 0.12 # and up with it, where you can reach
	_at = _at.lerp(want, 1.0 - exp(-(9.0 if absf(want.y - _at.y) < 0.4 else 4.0) * delta))
	_place()
	bait.jaws = global_transform * mouth
	bait.shaken(delta)
	if target and is_aboard(target): # it drags it along the raft, into reach of whoever dares to stand at the edge
		bait.dragged(_beside_the_raft(target), DRAGS * delta)
	if since > SHAKES:
		break_off(target.global_position if target else at, randf_range(6.0, 8.0))


## Is this your moment: is it slow, or busy with the bait?
func is_open() -> bool:
	return doing in [&"dazed", &"worn"] or (doing == &"take" and phase == 1)


# ---------------------------------------------------------------- a rush: straight in with its fin up

## False if there is no clear run at them. For somebody on the raft it takes the side they stand at, and it is the raft it hits.
func rush() -> bool:
	if target == null:
		return false
	_for_raft = target.mode != Player.Mode.SWIM
	if _for_raft:
		if not is_aboard(target) or not _pick_a_side(target, RUN_UP):
			return false
	elif Dangers.of(self) and not Dangers.of(self).claim(self, target, 12.0):
		return false
	begin(&"rush", 16.0)
	return true


## The side of the raft closest to somebody with this much open water in front of it.
func _pick_a_side(who: Player, run: float) -> bool:
	var ship := world.ship
	var on_ship := ship.to_local(who.global_position)
	var some: Array[Array] = []
	for cell in ship.deck.floors:
		var middle := Deck.centre_of(cell)
		if Vector2(middle.x - on_ship.x, middle.z - on_ship.z).length() > 7.0:
			continue
		for side in ship.deck.open_sides(cell):
			var out := Vector3(side.x, 0, side.y)
			var edge := middle + out * Deck.CELL * 0.5
			some.append([Vector2(edge.x - on_ship.x, edge.z - on_ship.z).length() + randf() * 0.6, edge, out])
	some.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for one: Array in some.slice(0, 8):
		var edge := ship.to_global(one[1])
		var out := ship.global_basis * (one[2] as Vector3)
		var from := edge + out * 1.2 + Vector3.DOWN * 1.0
		if _clear(from, from + out * run) and _ground_at(from + out * run) < -2.4 and _ground_at(from) < -1.8:
			_aim = one[1]
			_side_out = one[2]
			return true
	return false


func _rush(delta: float) -> void:
	if target == null or left <= 0.0 or (not _for_raft and target.mode != Player.Mode.SWIM):
		_let_go()
		break_off(centre(), 4.0)
		return
	_fin_sound()
	if phase == 0: # out to where the run begins
		var start := Vector3.ZERO
		if _for_raft:
			start = world.ship.to_global(_aim) + world.ship.global_basis * _side_out * RUN_UP
		else:
			var out := _at - target.global_position
			out.y = 0.0
			start = target.global_position + (out.normalized() if out.length() > 0.5 else _ahead()) * (RUN_UP - 3.0)
		_swim(_fin_up(start), float(numbers.cruise) * 2.3, delta, 1.9)
		var there := Vector2(start.x - _at.x, start.z - _at.z).length()
		if there < 3.2 or (not _for_raft and since > 1.0 and Vector2(target.global_position.x - _at.x, target.global_position.z - _at.z).length() > RUN_UP - 5.0):
			phase = 1
			since = 0.0
			warned.emit(target)
			WorldSounds.play_at(&"growl_low", _at, 3.0, 1.1)
		return
	var goal := world.ship.to_global(_aim) if _for_raft else _chest(target)
	var to := goal - _at
	if _for_raft:
		to.y = 0.0
	var far := to.length() - absf(nose_at) * 0.9
	if since < 0.8: # it turns its nose to you and gathers itself. That is the sign
		_want_hunch = 1.0
		_turn_to(to, 3.4, delta)
		_speed = move_toward(_speed, 0.4, 6.0 * delta)
		_at.y = lerpf(_at.y, _fin_up(_at).y if _for_raft or target.global_position.y > -2.4 else goal.y, 1.0 - exp(-3.0 * delta))
		_place()
		return
	Feel.hold(target, &"creak", clampf(1.0 - far / RUN_UP, 0.1, 1.0) * 0.6)
	if not _locked:
		_turn_to(to, 3.0, delta)
		_locked = far < LOCKS and not _for_raft
	_speed = move_toward(_speed, numbers.fast, 9.0 * delta)
	_want_gape = 1.0 - smoothstep(2.0, 5.0, far)
	var step := (_ahead() if _locked else to.normalized()) * _speed * delta
	if _for_raft:
		step.y = 0.0
	var room := 1.0 if _for_raft and far < 3.0 else _room(step)
	_at += step * room
	if _for_raft or goal.y > -2.0:
		_at.y = lerpf(_at.y, _fin_up(_at).y, 1.0 - exp(-4.0 * delta))
	_place()
	if _for_raft:
		if far < 0.25:
			_hit_the_raft(world.ship.to_global(_aim), world.ship.global_basis * _side_out)
		elif room < 0.3:
			break_off(goal, 4.0)
		return
	var mouth_to := goal - global_transform * mouth
	if mouth_to.length() < 1.05:
		_let_go()
		bite(target, numbers.harm)
	elif room < 0.3 or mouth_to.dot(_ahead()) < -1.2 or since > 7.0: # you stepped aside
		_let_go()
		begin(&"dazed", DAZED)


func _turn_to(to: Vector3, rate: float, delta: float) -> void:
	_turn = clampf(wrapf(atan2(-to.x, -to.z) - _yaw, -PI, PI) * 3.0, -rate, rate)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_pitch = lerpf(_pitch, 0.0 if _for_raft else clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.8, 0.8), 1.0 - exp(-4.0 * delta))


## The whole raft jumps. Whoever stands right at that edge and isn't holding on goes in.
func _hit_the_raft(edge: Vector3, out: Vector3) -> void:
	var ship := world.ship
	ship.thump(edge, 12.0)
	var cell := Deck.cell_at(_aim - _side_out * 0.4)
	if ship.deck.floors.has(cell):
		ship.deck.floors[cell].jolt(1.0)
	WorldSounds.play_at(&"thud_big", edge, -4.0)
	WorldSounds.play_at(&"splash_big", edge, -4.0)
	Bits.splash(self, edge + out * 0.3, 2.2)
	Bits.splinters(self, edge + Vector3.UP * 0.1, 0.8)
	_shake = 1.0
	for who in world.players:
		if not is_aboard(who):
			continue
		var to := who.global_position - edge
		var near := absf(Vector2(to.x, to.z).dot(Vector2(out.x, out.z)))
		var along := absf(Vector2(to.x, to.z).dot(Vector2(out.z, -out.x)))
		who.shake(0.9 if near < 3.0 else 0.5)
		Feel.play(who, &"thud", 1.0)
		if near < KNOCKS and along < 2.2 and who.mode == Player.Mode.WALK and not who.crouching and who.holding_on == null:
			who.velocity += out * 5.0 + Vector3.UP * 3.4
	begin(&"dazed", DAZED)


# ---------------------------------------------------------------- from below: the water boils, and then it is there

func rise() -> bool:
	if target == null:
		return false
	_for_raft = target.mode != Player.Mode.SWIM
	if _for_raft:
		if not is_aboard(target) or not _pick_a_side(target, 5.0):
			return false
		_aim += _side_out * 1.05
	else:
		if _ground_at(target.global_position) > -4.5 or (Dangers.of(self) and not Dangers.of(self).claim(self, target, 14.0)):
			return false
	begin(&"rise", 16.0)
	return true


func _rise(delta: float) -> void:
	if phase < 2 and (target == null or left <= 0.0 or (not _for_raft and target.mode != Player.Mode.SWIM)):
		_let_go()
		break_off(centre(), 4.0)
		return
	var spot := world.ship.to_global(_aim) if _for_raft else (_fear if _locked or target == null else target.global_position)
	match phase:
		0: # down, and under you
			var low := maxf(_ground_at(spot) + 1.3, -9.4)
			var under := Vector3(spot.x, minf(low, spot.y - 3.0), spot.z)
			_swim(under, float(numbers.fast) * 0.75, delta, 2.6)
			if _at.distance_to(under) < 2.4 or since > 6.0:
				phase = 1
				since = 0.0
				_boil = Boil.start(self, _surface(spot))
				warned.emit(target)
				WorldSounds.play_at(&"growl_low", _at, 4.0, 0.75)
		1: # the water boils. Get off that spot
			_speed = move_toward(_speed, 1.0, 6.0 * delta)
			_at = _at.lerp(Vector3(spot.x, _at.y, spot.z), 1.0 - exp(-3.0 * delta))
			_pitch = lerpf(_pitch, 1.25, 1.0 - exp(-2.5 * delta))
			_place()
			Feel.hold(target, &"creak", 0.2 + 0.7 * since / BOILS)
			if is_instance_valid(_boil):
				_boil.global_position = _surface(spot)
				_boil.strong = since / BOILS
			if not _for_raft and not _locked and since > BOILS - 0.75:
				_locked = true
				_fear = target.global_position
			if since >= BOILS:
				phase = 2
				since = 0.0
				_speed = 4.0
		2: # up
			_speed = move_toward(_speed, float(numbers.fast) * 1.15, 22.0 * delta)
			_pitch = lerpf(_pitch, 1.35, 1.0 - exp(-8.0 * delta))
			_want_gape = 1.0
			var way := spot - _at
			_at += Vector3(way.x * 2.0 * delta, _speed * delta, way.z * 2.0 * delta)
			_place()
			if not _for_raft and prey and (global_transform * mouth).distance_to(_chest(prey)) < 1.15:
				_let_go()
				_no_boil()
				bite(prey, numbers.harm)
				return
			if _at.y > Sea.height_at(_at.x, _at.z) - 0.9 or since > 4.0:
				phase = 3
				since = 0.0
				_fly = Vector3(0.0, _speed * 0.62, 0.0) + (world.ship.global_basis * _side_out if _for_raft else _ahead() * Vector3(1, 0, 1)) * 1.4
				_out_of_the_water(spot)
		3: # over, and down flat with a crash
			_fly.y -= 9.8 * delta
			_at += _fly * delta
			_pitch = lerpf(_pitch, -0.35, 1.0 - exp(-2.2 * delta))
			_want_roll = 0.9 * _way
			_place()
			if _fly.y < 0.0 and _at.y < _top() + 0.1:
				Bits.splash(self, _surface(_at), 2.6)
				WorldSounds.play_at(&"splash_big", _at, -2.0, 0.8)
				_let_go()
				_pitch = 0.0
				_speed = 0.8
				begin(&"dazed", DAZED + 0.3)


func _out_of_the_water(spot: Vector3) -> void:
	_no_boil()
	Bits.splash(self, _surface(spot), 3.0)
	WorldSounds.play_at(&"splash_big", spot, -1.0)
	for who in world.players:
		var to := who.global_position - spot
		to.y = 0.0
		if to.length() > 7.0:
			continue
		who.shake(0.8)
		Feel.play(who, &"splash", 1.0)
		if is_aboard(who) and to.length() < KNOCKS + 0.8 and who.mode == Player.Mode.WALK and not who.crouching and who.holding_on == null:
			who.velocity += to.normalized() * 4.5 + Vector3.UP * 2.6 # a wall of water throws you back over the deck
			who.needs.harm(6.0, &"knock")


func _no_boil() -> void:
	if is_instance_valid(_boil):
		_boil.stop()
	_boil = null


# ---------------------------------------------------------------- the end of it

## No fight left. It lies on its side at the surface, close to whoever is nearest, and somebody has to do the last part.
func _lie_there(delta: float) -> void:
	_want_roll = 1.1
	var who := target
	if who:
		var goal := who.global_position
		var close := 1.7
		if is_aboard(who): # alongside the raft
			goal = _beside_the_raft(who)
			close = 0.3
		var to := goal - _at
		to.y = 0.0
		if to.length() > close + 0.4:
			var way := to.normalized()
			_at += way * minf(1.5, to.length() - close) * delta * _room(way * 0.3)
	_speed = 0.5
	_pitch = lerpf(_pitch, 0.0, 1.0 - exp(-2.0 * delta))
	_at.y = lerpf(_at.y, Sea.height_at(_at.x, _at.z) - rides * 0.55, 1.0 - exp(-1.6 * delta))
	_place()
	var busy := false
	for p in world.players:
		if p.needs.health <= 0.0 or p.camera.global_position.distance_to(hold_at()) > REACH:
			continue
		p.hint("Hold [%s]  %s" % [p.controls.button_name(&"interact"), last_words()])
		if p.controls.held(&"interact"):
			busy = true
			held_on += delta / HOLDS
			left = maxf(left, 3.0)
			Feel.hold(p, &"strain", 0.3 + 0.7 * held_on)
			if held_on >= 1.0:
				finish(p)
				return
	if not busy:
		held_on = maxf(held_on - delta * 0.5, 0.0)
	if left <= 0.0: # you left it too long, and it has its breath back
		wounds = grit - 2
		act = clampi(wounds * 3 / maxi(grit, 1), 0, 2)
		break_off(target.global_position if target else _at, 9.0)


## A place in the water right beside the edge where somebody stands.
func _beside_the_raft(who: Player) -> Vector3:
	var on_ship := world.ship.to_local(who.global_position)
	var best := on_ship
	var least := 1e6
	for cell in world.ship.deck.floors:
		for side in world.ship.deck.open_sides(cell):
			var edge := Deck.centre_of(cell) + Vector3(side.x, 0, side.y) * (Deck.CELL * 0.5 + 0.75)
			var far := Vector2(edge.x - on_ship.x, edge.z - on_ship.z).length()
			if far < least:
				least = far
				best = edge
	return world.ship.to_global(best)


## Where you take hold, in the world.
func hold_at() -> Vector3:
	return global_transform * handle


func finish(who: Player) -> void:
	held_on = 0.0
	marked()
	begin(&"leave", 9.0)
	_fear = who.global_position
	ended.emit(who)


## How it looks different after that.
func marked() -> void:
	pass


func _go_for_good(delta: float) -> void:
	var out := Vector3(_at.x - _fear.x, 0.0, _at.z - _fear.z)
	out = out.normalized() if out.length() > 0.1 else _ahead()
	_swim(_at + out * 9.0 + Vector3.DOWN * 3.0, 1.0 + minf(since * 0.8, 3.4), delta, 1.4)
	if left <= 0.0:
		leave(0.0)
		queue_free()


# ---------------------------------------------------------------- how it looks

func _place() -> void:
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, clampf(_turn * 0.30, -0.6, 0.6) + roll)), _at)


func _process(delta: float) -> void:
	super(delta)
	if not visible or _wake == null:
		return
	var step := minf(delta, 0.1)
	var out := fin_top + _at.y - Sea.height_at(_at.x, _at.z)
	var white := smoothstep(0.0, 0.22, out) * smoothstep(0.8, 2.4, _speed) if absf(_pitch) < 0.5 else 0.0
	var wild := 0.9 if (doing == &"rush" and phase == 1 and since > 0.8) or doing == &"dazed" else (0.45 if doing == &"worn" else 0.0)
	_churn = lerpf(_churn, wild if out > -0.3 else 0.0, 1.0 - exp(-6.0 * step))
	_wake.visible = white > 0.01 or _churn > 0.02
	_foam.set_shader_parameter(&"amount", white)
	_foam.set_shader_parameter(&"churn", _churn)
	for m: MeshInstance3D in _worn:
		for dial: StringName in [&"swim", &"effort", &"gape", &"hunch", &"sweep", &"bend"]:
			(m.material_override as ShaderMaterial).set_shader_parameter(dial, _skin.get_shader_parameter(dial))
