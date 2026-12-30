class_name Tiller
extends Thing
## A rudder on the edge of the raft. Take hold of it, and left and right steer while you look round as you like. It bites
## better the faster water runs past it. A raft that lies still is turned by wagging it, which is slow.
##
## Whoever holds it has the rope of the sail in hand as well, so on any course that a sail can take, it stays full. Where there
## is no wind to be had, or it comes from right ahead, forward sculls: the blade goes to and fro and drives the raft slowly on.

const MOST := 0.62 ## how far the blade turns to each side, in radians
const BITE := 95.0 ## how hard it turns the raft at one metre a second. Twice the speed turns it four times as hard
const WAG := 0.75 ## metres a second of water that wagging it is worth
const STROKE := 1.15 ## seconds for the blade to go to and fro once
const SWEEP := 0.40 ## how far it goes to each side then
const DRIVES := 130.0 ## newtons from sculling, and as many for each piece below. It is no use to a raft that is faster than HELPS
const EACH := 25.0
const HELPS := 1.75 ## metres a second
const PIN := 0.885 ## where it turns, behind the middle of the piece

var blade := 0.0 ## where it is turned to. Above 0 turns the raft to the right

var _holder: Player = null
var _want := 0.0
var _sculls := false
var _stroke := 0.0 # where the blade is on its way to and fro, 0 to 1
var _wag := 0.0 # and how far that puts it to one side
var _until_sound := 0.0
var _until_look := 0.0
var _into_it := 0.0 # seconds that the bow has pointed into the wind with a sail up
var _aside := 0.0 # and that the sea has carried the raft to one side of where it points
var _hush := 0.0 # seconds before the same thing is said again
var _sails: Array[Sail] = [] # the ones on this raft

@onready var _helm: Node3D = $Helm


func _ready() -> void:
	if piece == null:
		set_physics_process(false)
		return
	piece.deck.changed.connect(_find_water, CONNECT_DEFERRED)
	_find_water.call_deferred()


## The blade hangs over an open side. If someone built there it turns itself to another one.
func _find_water() -> void:
	if not is_instance_valid(piece) or piece.thing != self:
		return
	var open := piece.deck.open_sides(piece.cell)
	if open.is_empty() or open.has(Deck.SIDES[turn]):
		return
	var before := transform
	turn = Deck.SIDES.find(open[0])
	rotation.y = -turn * PI / 2.0
	for s in solids:
		s.transform = transform * before.affine_inverse() * s.transform


func _has_water() -> bool:
	return not piece.deck.floors.has(piece.cell + Deck.SIDES[turn])


func prompt(_who: Player) -> String:
	if not _has_water():
		return "The rudder needs water beside it"
	return "Take the tiller" if _holder == null else ""


func use(who: Player) -> void:
	if _holder != null or not _has_water():
		return
	who.take_hold(self)
	if who.holding_on == self:
		_holder = who
		WorldSounds.play_at(&"tiller", _helm.global_position + Vector3.UP * 0.9, -14.0)


func let_go(_who: Player) -> void:
	_holder = null
	_want = 0.0
	_sculls = false


## Left and right steer, and forward sculls. A step back takes you away from it.
func walk(who: Player, push: Vector2) -> Vector2:
	if push.y < -0.6 and -push.y >= absf(push.x):
		who.let_go()
		return push
	_want = push.x if absf(push.x) > 0.12 else 0.0
	_sculls = push.y > 0.4
	return Vector2.ZERO


func words(who: Player) -> String:
	return "Left and right steer      Forward sculls      [%s]  let go" % who.controls.button_name(&"interact")


func pose(who: Player) -> Array[Transform3D]:
	var eyes := who.camera.global_transform.affine_inverse()
	var bar := eyes * _helm.get_global_transform_interpolated() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.964, 1.03))
	return [bar, bar * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.17))]


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


func _physics_process(delta: float) -> void:
	if not is_instance_valid(piece): # the raft is just being swapped for another one
		return
	var ship := piece.deck.ship
	_until_sound -= delta
	if not is_instance_valid(_holder): # the second player can leave the game at any moment
		_holder = null
		_want = 0.0
		_sculls = false
	if _holder:
		ship.steered()
		if _holder.controls.take(&"interact") or _holder.global_position.distance_to(_helm.global_transform * Vector3(0, 0, 0.9)) > 2.9:
			_holder.let_go()
	if _holder:
		var bow := Vector2(-ship.global_basis.z.x, -ship.global_basis.z.z)
		for t in _sails:
			if is_instance_valid(t):
				t.follow(bow, delta)
		_until_look -= delta
		_hush -= delta
		if _until_look <= 0.0:
			_until_look = 0.5
			_sails.assign(ship.deck.things().filter(func(t: Thing) -> bool: return t is Sail))
			_teach(ship)
	_scull(ship, delta)
	var before := blade
	blade = move_toward(blade, _want * MOST, (1.7 if _want != 0.0 else 1.1) * delta)
	if absf(blade - before) > 0.005 and _until_sound <= 0.0:
		_until_sound = 1.4
		WorldSounds.play_at(&"tiller", _helm.global_position + Vector3.UP * 0.9, -19.0)
	if absf(blade) < 0.01 or not _has_water():
		return
	var at := _helm.global_transform * Vector3(0.0, -0.6, -0.2)
	var water := ship.through_water(at)
	var fast := water.length()
	if fast < WAG and _holder and _want != 0.0:
		water = Vector2(-ship.global_basis.z.x, -ship.global_basis.z.z) * WAG
		fast = WAG
	elif fast < 0.05:
		return
	var middle := ship.to_global(Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y))
	var arm := Vector2(at.x - middle.x, at.z - middle.z)
	var lever := maxf(absf(arm.dot(water / fast)), arm.length() * 0.35)
	var area := ship.deck.half.x * ship.deck.half.y * 4.0
	ship.twist(-blade / MOST * BITE * fast * fast * lever * pow(area / 9.0, 0.7))


## To and fro, and each way it pushes the water back.
func _scull(ship: Ship, delta: float) -> void:
	if not _sculls or not _has_water():
		_wag = move_toward(_wag, 0.0, 1.6 * delta)
		_stroke = 0.0
		return
	var before := _stroke
	_stroke = fposmod(_stroke + delta / STROKE, 1.0)
	_wag = sin(_stroke * TAU) * SWEEP
	var bow := -ship.global_basis.z
	var middle := ship.to_global(Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y))
	var way := ship.velocity.dot(Vector2(bow.x, bow.z))
	var hard := (DRIVES + EACH * ship.deck.floors.size()) * clampf(HELPS - way, 0.0, 1.0) * _holder.needs.pace()
	ship.push(Vector3(middle.x, ship.global_position.y - 0.4, middle.z), Vector3(bow.x, 0.0, bow.z) * hard * (0.55 + 0.7 * absf(cos(_stroke * TAU))))
	if (before < 0.5) != (_stroke < 0.5): # it turns round at either side
		var at := _helm.global_transform * Vector3(0.0, 0.0, -0.45)
		at.y = Sea.height_at(at.x, at.z)
		WorldSounds.play_at(&"paddle", at, -15.0, 0.9)
		Bits.splash(self, at, 0.14)
		_holder.controls.rumble(0.12, 0.0, 0.08)


func _process(_delta: float) -> void:
	_helm.rotation.y = blade + _wag


## Two things that nobody is born knowing: a sail can't go into the wind, and the sea carries a raft to one side.
func _teach(ship: Ship) -> void:
	var sails := ship.deck.things().any(func(t: Thing) -> bool: return t is Sail and (t as Sail).up > 0.5)
	var bow := Vector2(-ship.global_basis.z.x, -ship.global_basis.z.z)
	var fast := ship.speed()
	var into := absf(bow.angle_to(Weather.wind_at(ship.global_position.x, ship.global_position.z))) > deg_to_rad(150.0)
	_into_it = _into_it + 0.5 if sails and into and fast < 0.9 and not ship.anchored and not _sculls else 0.0
	if _into_it > 5.0 and _hush <= 0.0:
		_hush = 90.0
		_holder.say("Right into the wind a sail is no use. The flag shows where it blows\nHold forward to scull, or turn to one side until the sail fills", 7.0)
	var off := bow.angle_to(ship.velocity) # above 0 is to the right
	var told := &"carried_right" if off > 0.0 else &"carried_left" # once for each side, because on the way home it is the other one
	if _holder.goals == null or _holder.goals.has_seen(told):
		return
	_aside = _aside + 0.5 if sails and fast > 0.8 and absf(off) > deg_to_rad(14.0) and absf(off) < deg_to_rad(60.0) else 0.0
	if _aside > 8.0:
		Goals.tell(_holder, told)
		_holder.say("Wind and current carry you to the %s\nSteer a little to the %s of where you want to go" % (["right", "left"] if off > 0.0 else ["left", "right"]), 7.0)
