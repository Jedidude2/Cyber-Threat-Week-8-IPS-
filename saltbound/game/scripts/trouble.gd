class_name Trouble
extends Node3D
## What you carry is trouble all by itself. It leaks, and something in the water follows the smell. It smokes, and has to be doused
## with sea water before it burns through. Or it stinks, and the gulls come. You see it on the thing: drops and a trail of stains,
## smoke, flies. The button does something about it, and that holds for a while. The scene is scenes/jobs/trouble.tscn, and
## twist_cargo.gd says what is wrong with which goods.

signal eased(who: Player) ## somebody has done something about it, or null if the sea has
signal started ## it is bad again
signal burnt_through

const BURNS := 110.0 ## seconds from the first smoke until there is nothing left
const TOO_HOT := 2.6 ## seconds that you can hold a thing that smoulders
const POURS := 3 ## handfuls of water that put it out
const WATER_IN_REACH := 3.2 ## metres over the sea
const HOLDS := Vector2(85.0, 125.0) ## seconds until the first remedy gives way
const TIMES := 2 ## remedies until it holds for good
const SMELLS_EVERY := 13.0
const STAINS := 7
const STAIN_EVERY := 1.3 ## metres

var how := &"leaks" ## or &"smokes" or &"stinks"
var target: Node3D = null
var bad := false ## right now
var fixed := 0 ## times that somebody did something about it
var burnt := 0.0
var bleeds := false ## blood and not oil
var somebody := false ## it is somebody and not something

var _strong := 0.0
var _holds := 0.0
var _poured := 0
var _until_smell := 3.0
var _hot := 0.0
var _size := Vector3(0.6, 0.5, 0.6)
var _stains: Array[Slick] = []
var _next_stain := 0
var _last: Slick = null
var _film: Slick = null
var _hiss: AudioStreamPlayer3D = null

@onready var _drip := $Drip as CPUParticles3D
@onready var _smoke := $Smoke as CPUParticles3D
@onready var _embers := $Embers as CPUParticles3D
@onready var _steam := $Steam as CPUParticles3D
@onready var _flies := $Flies as CPUParticles3D
@onready var _wrap := $Wrap as Node3D
@onready var _use := $Use as Area3D
@onready var _box := $Use/Shape as CollisionShape3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_box.shape = _box.shape.duplicate()
	_wrap.visible = false


## Oil is dark and blood is red.
func colour() -> Color:
	return Color(0.40, 0.07, 0.06, 0.72) if bleeds else Color(0.09, 0.08, 0.07, 0.78)


## What it is about. This can change, when a fish goes from the tub into the live well.
func on(what: Node3D) -> void:
	if what == target:
		return
	target = what
	var s: Variant = what.get(&"size")
	_size = s if s is Vector3 else (Vector3(1.0, 1.5, 1.0) if somebody else Vector3(1.1, 1.0, 1.1))
	(_box.shape as BoxShape3D).size = _size + Vector3.ONE * (0.5 if somebody else 0.14) # you find this first, before the thing itself
	_drip.emission_box_extents = Vector3(_size.x * 0.42, 0.01, _size.z * 0.42)
	_drip.position.y = -_size.y * 0.3
	_drip.color = Color(colour(), 1.0)
	_wrap.scale = _size + Vector3(0.03, 0.0, 0.03)
	_place()


func start() -> void:
	bad = true
	_poured = 0
	_until_smell = 3.0
	_wrap.visible = false
	started.emit()


func is_over() -> bool:
	return fixed >= TIMES and not bad


func _middle() -> Vector3:
	if target is AdriftBoat: # low on its side, near the stern
		var b := target as AdriftBoat
		return b.to_global(Vector3(b.wide * 0.38, b.deck_height + 0.35, b.long * 0.22))
	if target is Carried:
		return target.global_position
	return target.global_position + target.global_basis.y.normalized() * _size.y * 0.5


func _place() -> void:
	global_transform = Transform3D(Basis.IDENTITY if somebody else target.global_basis.orthonormalized(), _middle())


func holder() -> Player:
	return (target as Carried).holder if is_instance_valid(target) and target is Carried else null


## Is it wet all over?
func _is_in_the_sea() -> bool:
	if not target is Carried or (target as Carried).state == Carried.State.ABOARD:
		return false
	return global_position.y < Sea.height_at(global_position.x, global_position.z) + _size.y * 0.3


func _process(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		_be_seen(delta, false)
		return
	_place()
	if not bad and _holds > 0.0:
		_holds -= delta
		if _holds <= 0.0:
			start()
	if bad:
		match how:
			&"leaks": _leak(delta)
			&"smokes": _smoulder(delta)
			&"stinks": _stink(delta)
	_use.collision_layer = 8 if bad and holder() == null else 0
	_be_seen(delta, bad)


func _be_seen(delta: float, now: bool) -> void:
	_strong = move_toward(_strong, 1.0 if now else 0.0, delta * 0.8)
	_drip.emitting = now and how == &"leaks" and not _is_in_the_sea()
	_smoke.emitting = now and how == &"smokes"
	_embers.emitting = now and how == &"smokes" and burnt > 0.35
	_flies.emitting = now and how == &"stinks"
	if how == &"smokes" and now:
		_smoke.scale_amount_max = lerpf(0.35, 1.1, burnt)
		_smoke.color = Color(1, 1, 1).lerp(Color(0.35, 0.33, 0.33), burnt)
		if _hiss == null:
			_hiss = WorldSounds.loop(&"fire_smoke", self, -14.0)
	if _hiss:
		_hiss.volume_db = lerpf(-60.0, lerpf(-16.0, -5.0, burnt), _strong)
	for s in _stains:
		if is_instance_valid(s):
			s.much = move_toward(s.much, 0.0, delta * (0.008 if now else 0.04))
	if _film:
		_film.much = move_toward(_film.much, 1.0 if now and how == &"leaks" else 0.0, delta * 0.12)


# ---------------------------------------------------------------- it leaks

func _leak(delta: float) -> void:
	var at := global_position
	var ship := _ship_under()
	if ship:
		var foot := ship.to_local(at + Vector3.DOWN * _size.y * 0.5)
		if not is_instance_valid(_last) or _last.get_parent() != ship or Vector2(foot.x - _last.position.x, foot.z - _last.position.z).length() > STAIN_EVERY:
			_drop_a_stain(ship, foot)
		elif is_instance_valid(_last):
			_last.much = minf(_last.much + delta * 0.06, 1.0) # it spreads where the thing stands
	if _film == null:
		_film = _slick("slick", self)
		_film.wide = 7.0
		_film.paint(Color(colour(), 0.5))
	_until_smell -= delta
	if _until_smell > 0.0:
		return
	_until_smell = SMELLS_EVERY
	var all := Dangers.of(self)
	if all and at.y < Sea.height_at(at.x, at.z) + 4.0 and not Dangers.is_town_water(at):
		all.smell(at, 0.75)


func _ship_under() -> Ship:
	if target is Ship:
		return null
	if target is Carried:
		var c := target as Carried
		return c.aboard if c.aboard else (c.holder.ship if c.holder else null)
	var world := get_tree().current_scene as World
	return world.ship if world and world.ship and world.ship.deck.covers(world.ship.to_local(target.global_position), 0.3) else null


func _slick(scene: String, under: Node) -> Slick:
	var s := (load("res://scenes/jobs/%s.tscn" % scene) as PackedScene).instantiate() as Slick
	under.add_child(s)
	return s


func _drop_a_stain(ship: Ship, at: Vector3) -> void:
	if not ship.deck.covers(at, 0.0):
		return
	_stains.assign(_stains.filter(func(one: Variant) -> bool: return is_instance_valid(one)))
	if _stains.size() < STAINS:
		_last = _slick("stain", ship)
		_stains.append(_last)
	else:
		_next_stain = (_next_stain + 1) % STAINS
		_last = _stains[_next_stain]
		if _last.get_parent() != ship:
			_last.reparent(ship)
	_last.paint(colour())
	var wide := randf_range(0.55, 0.85)
	_last.transform = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(wide, 1.0, wide)), Vector3(at.x, 0.015 + 0.001 * _stains.find(_last), at.z))
	_last.much = 0.4


# ---------------------------------------------------------------- it smokes

func _smoulder(delta: float) -> void:
	if _is_in_the_sea():
		ease_it(null)
		return
	burnt = minf(burnt + delta / BURNS, 1.0)
	var who := holder()
	_hot = _hot + delta if who else 0.0
	if who and _hot > TOO_HOT:
		_hot = 0.0
		who.say("Ow! It's too hot to hold", 3.0)
		who.controls.rumble(0.4, 0.5, 0.2)
		who.put_down()
	if burnt >= 1.0:
		bad = false
		Bits.dust(self, global_position, 1.0)
		WorldSounds.play_at(&"quench", global_position, -4.0, 0.7)
		burnt_through.emit()


# ---------------------------------------------------------------- it stinks

func _stink(delta: float) -> void:
	_until_smell -= delta
	if _until_smell > 0.0:
		return
	_until_smell = SMELLS_EVERY
	var birds := Birds.of(self)
	if birds and not Weather.is_night():
		var near: Player = holder()
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if near == null and p.global_position.distance_to(global_position) < 7.0:
				near = p
		if near:
			birds.mob(near, SMELLS_EVERY - 1.0)
			WorldSounds.play_at(&"gull", near.global_position + Vector3.UP * 4.0, -6.0)
		else:
			birds.circle_over(global_position, SMELLS_EVERY)
	elif Dangers.of(self) and not Dangers.is_town_water(global_position):
		Dangers.of(self).smell(global_position, 0.4) # gulls sleep. Something else doesn't


# ---------------------------------------------------------------- what you can do about it

## What the remedy costs: a palm leaf covers a smell as well as a cloth does.
func _cost(who: Player) -> Dictionary:
	if how == &"stinks" and who.pockets.have(&"palm_leaf") > 0:
		return {&"palm_leaf": 1}
	return {&"cloth": 1}


func _is_high_up() -> bool:
	return global_position.y - Sea.height_at(global_position.x, global_position.z) > WATER_IN_REACH


func prompt(who: Player) -> String:
	var can := how == &"smokes" or who.pockets.can_pay(_cost(who))
	match how:
		&"smokes":
			if _is_high_up():
				return "It is smouldering, and there is no water up here"
			return "Throw sea water over it" if _poured == 0 else "More water. %d to go" % (POURS - _poured)
		&"leaks":
			if somebody:
				return "Bandage the cut" if can else "It won't stop bleeding. You need a cloth"
			return "Tie a cloth round it" if can else "It leaks. You need a cloth"
	return "Cover it up" if can else "It stinks. You need a cloth or a palm leaf"


func usable(who: Player) -> bool:
	return bad and is_instance_valid(target) and holder() == null and who.needs.health > 0.0


func use(who: Player) -> void:
	if not usable(who):
		return
	if how == &"smokes":
		if _is_high_up():
			who.say("Take it down to the water", 3.0)
			return
		_poured += 1
		Bits.splash(self, global_position, 0.7)
		WorldSounds.play_at(&"splash_small", global_position, -6.0)
		_steam.restart()
		who.controls.rumble(0.2, 0.2, 0.1)
		if _poured >= POURS:
			ease_it(who)
		return
	if not who.pockets.pay(_cost(who)):
		who.say(prompt(who), 3.0)
		return
	WorldSounds.play_at(&"rope_tie", global_position, -8.0)
	ease_it(who)


## That is better. It holds for a while, and the second time it holds for good.
func ease_it(who: Player) -> void:
	if not bad:
		return
	bad = false
	fixed += 1
	_poured = 0
	_holds = 0.0 if fixed >= TIMES else randf_range(HOLDS.x, HOLDS.y) * (0.7 if how == &"smokes" else 1.0)
	if how == &"smokes":
		WorldSounds.play_at(&"hiss_out", global_position, -4.0)
		_steam.restart()
	else:
		_wrap.visible = not somebody
	eased.emit(who)


func clear_up() -> void:
	for s: Variant in _stains:
		if is_instance_valid(s):
			(s as Node).queue_free()
	_stains.clear()


func pack() -> Dictionary:
	return {"bad": bad, "fixed": fixed, "burnt": burnt, "holds": _holds}


func unpack(d: Dictionary) -> void:
	fixed = int(Saves.number(d, "fixed", 0, 0, TIMES))
	burnt = Saves.number(d, "burnt", 0.0, 0.0, 0.95)
	_holds = Saves.number(d, "holds", 0.0, 0.0, 500.0)
	bad = Saves.yes(d, "bad")
	_wrap.visible = not bad and fixed > 0 and how != &"smokes" and not somebody
