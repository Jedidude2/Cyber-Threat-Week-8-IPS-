class_name Tiller
extends Thing
## A rudder on the edge of the raft. Take hold of it, and left and right steer while you look round as you like. It only
## bites when water runs past it, so a raft that lies still can't be turned with it.

const MOST := 0.62 ## how far the blade turns to each side, in radians
const BITE := 95.0 ## how hard it turns the raft at one metre a second. Twice the speed turns it four times as hard
const PIN := 0.885 ## where it turns, behind the middle of the piece

var blade := 0.0 ## where it is turned to. Above 0 turns the raft to the right

var _holder: Player = null
var _want := 0.0
var _until_sound := 0.0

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


## Left and right steer. Any other step takes you away from it.
func walk(who: Player, push: Vector2) -> Vector2:
	if absf(push.y) > 0.6 and absf(push.y) >= absf(push.x):
		who.let_go()
		return push
	_want = push.x if absf(push.x) > 0.12 else 0.0
	return Vector2.ZERO


func words(who: Player) -> String:
	return "Left and right steer      [%s]  let go" % who.controls.button_name(&"interact")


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
	if _holder:
		ship.steered()
		if _holder.controls.take(&"interact") or _holder.global_position.distance_to(_helm.global_transform * Vector3(0, 0, 0.9)) > 2.9:
			_holder.let_go()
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
	if fast < 0.05:
		return
	var middle := ship.to_global(Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y))
	var arm := Vector2(at.x - middle.x, at.z - middle.z)
	var lever := maxf(absf(arm.dot(water / fast)), arm.length() * 0.35)
	var area := ship.deck.half.x * ship.deck.half.y * 4.0
	ship.twist(-blade / MOST * BITE * fast * fast * lever * pow(area / 9.0, 0.7))


func _process(_delta: float) -> void:
	_helm.rotation.y = blade
