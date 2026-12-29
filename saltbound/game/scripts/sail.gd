class_name Sail
extends Thing
## A mast with a sail on a boom. Hold on to the rope at the mast to raise it, press to let it down. Take hold of the rope
## at the end of the boom and walk it round to where you want it.
##
## The sail pulls straight out from the boom, on the side away from the wind. Before the wind it wants to stand square
## across it, and across the wind at a slant. Pointed into the wind it only flaps. While it is up a board goes down in the
## water that lets the raft slide well along the way the mast piece faces, and badly to the sides.

const BOOM_HIGH := 2.05
const BOOM_LONG := 1.86
const TALL := 1.78 ## how far the yard goes up
const PULL := 60.0 ## newtons in a wind of one metre a second. Twice the wind pulls four times as hard
const BOARD := 6000.0 ## how hard the board holds
const RAISE := 2.5 ## seconds
const LOWER := 1.0
const STEADY := Vector2(4.6, 2.0) ## the wind there is if nothing else says

var up := 0.0 ## 0 is down, 1 is all the way up
var angle := 0.0 ## where the boom points, round the mast. 0 is to the right of the piece it stands on
var full := 0.0 ## how well it catches the wind, 0 to 1
var pull := 0.0 ## newtons

var _hauler: Player = null
var _walker: Player = null
var _lowering := false
var _fill := 0.0 # for the picture: which side it bulges to, and how far
var _flap := 0.0
var _until_sound := 0.0
var _hum: AudioStreamPlayer3D
var _paint: ShaderMaterial

@onready var _boom: Node3D = $Boom
@onready var _yard: Node3D = $Boom/Yard
@onready var _cloth: MeshInstance3D = $Boom/Cloth
@onready var _furled: Node3D = $Boom/Furled
@onready var _tail: Node3D = $Boom/Tail


func _ready() -> void:
	_paint = _cloth.material_override.duplicate()
	_cloth.material_override = _paint
	_boom.rotation.y = angle
	_show()
	if piece == null: # only a picture of one
		set_physics_process(false)
		return
	_hum = WorldSounds.loop(&"sail_full", _boom, -80.0, 4.0, 35.0)


## The wind up there, in metres a second, x and z.
func wind() -> Vector2:
	var w := get_node_or_null(^"/root/Weather")
	return w.call(&"wind_at", global_position.x, global_position.z) if w else STEADY


# ---------------------------------------------------------------- using it

func prompt_for(part: StringName, who: Player) -> String:
	if part == &"boom":
		return "Take hold of the boom" if _walker == null else ""
	if _hauler != null:
		return ""
	if who.ship == null:
		return ""
	return "Lower the sail" if up > 0.02 and not _lowering else "Hold to raise the sail"


func use_part(part: StringName, who: Player) -> void:
	piece.deck.ship.steered()
	if part == &"boom":
		if _walker == null:
			who.take_hold(self)
			if who.holding_on == self:
				_walker = who
	elif up > 0.02 and not _lowering:
		_lowering = true
		WorldSounds.play_at(&"sail_down", global_position + Vector3.UP * 2.5, -9.0)
	elif _hauler == null:
		who.take_hold(self)
		if who.holding_on == self:
			_hauler = who
			_lowering = false
			_until_sound = 0.0


func let_go(who: Player) -> void:
	if _hauler == who:
		_hauler = null
		if up < 0.2:
			_lowering = true
	if _walker == who:
		_walker = null


func walk(who: Player, push: Vector2) -> Vector2:
	return push * 0.6 if who == _walker else Vector2.ZERO


func words(who: Player) -> String:
	var use_it := who.controls.button_name(&"interact")
	return "Walk to turn the boom      [%s]  let go" % use_it if who == _walker else "[%s]  keep hauling" % use_it


func pose(who: Player) -> Array[Transform3D]:
	var eyes := who.camera.global_transform.affine_inverse()
	if who == _walker:
		var grip := eyes * _rope_in_hand(who)
		return [grip, grip * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.17))]
	var t := Time.get_ticks_msec() / 1000.0 * 4.4
	var out: Array[Transform3D] = []
	var side := (who.camera.global_position - global_position) * Vector3(1, 0, 1)
	for k in 2: # one hand over the other, down the rope
		var at := global_position + side.normalized() * 0.09 + Vector3.UP * (1.42 + 0.24 * sin(t + k * PI))
		out.append(eyes * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at))
	return out


func grips() -> Array[StringName]:
	return [&"fist", &"fist"]


## The rope runs from the end of the boom to your hands, which are in front of you.
func _rope_in_hand(who: Player) -> Transform3D:
	var from := _boom.global_transform * Vector3(BOOM_LONG, -0.05, 0.0)
	var to := who.camera.global_transform * Vector3(0.12, -0.24, -0.50)
	var way := (from - to).normalized()
	return Transform3D(Basis.looking_at(way, Vector3.FORWARD if absf(way.y) > 0.9 else Vector3.UP), to)


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	if not is_instance_valid(piece): # the raft is just being swapped for another one
		return
	var ship := piece.deck.ship
	_until_sound -= delta
	_work(ship, delta)
	var air := wind() - ship.velocity
	var fast := air.length()
	full = 0.0
	pull = 0.0
	var way := global_basis * Vector3(cos(angle), 0.0, -sin(angle))
	var along := Vector2(way.x, way.z).normalized()
	var out := Vector2(-along.y, along.x)
	if out.dot(air) < 0.0:
		out = -out
	if fast > 0.3 and up > 0.05:
		var off := absf(rad_to_deg(along.angle_to(air))) # 0 is trailing like a flag, 90 is square across the wind
		full = smoothstep(12.0, 28.0, off) * (1.0 - smoothstep(105.0, 130.0, off))
		pull = PULL * fast * fast * full * up
		var middle := ship.to_global(Vector3(ship.deck.middle.x, 0.0, ship.deck.middle.y))
		var at := middle.lerp(global_position, 0.1) # it can seldom stand right in the middle, so that hardly turns the raft
		at.y = global_position.y + 2.9
		ship.push(at, Vector3(out.x, 0.0, out.y) * pull)
		ship.keel(global_basis.z, BOARD * up)
	var side := signf((_boom.global_basis.z * Vector3(1, 0, 1)).dot(Vector3(out.x, 0.0, out.y)))
	_fill = lerpf(_fill, side * full * clampf(0.35 + fast * 0.09, 0.0, 1.1), 1.0 - exp(-5.0 * delta))
	_flap = lerpf(_flap, (1.0 - full) * clampf(fast / 6.0, 0.15, 1.3), 1.0 - exp(-4.0 * delta))
	if up > 0.3 and full < 0.5 and _until_sound <= 0.0:
		_until_sound = randf_range(0.45, 0.95)
		WorldSounds.play_at(&"sail_flap", global_position + Vector3.UP * 3.0, -20.0 + fast)
	_hum.volume_db = lerpf(_hum.volume_db, -80.0 if pull < 50.0 else clampf(-26.0 + pull * 0.007, -26.0, -10.0), 1.0 - exp(-4.0 * delta))


func _work(ship: Ship, delta: float) -> void:
	if not is_instance_valid(_hauler): # the second player can leave the game at any moment
		_hauler = null
	if not is_instance_valid(_walker):
		_walker = null
	if _hauler:
		if _hauler.holding_on == self and _hauler.controls.held(&"interact") and up < 1.0:
			up = minf(up + delta / RAISE, 1.0)
			ship.steered()
			if _until_sound <= 0.0:
				_until_sound = 0.9
				WorldSounds.play_at(&"sail_up", global_position + Vector3.UP * 2.0, -10.0)
				_hauler.controls.rumble(0.15, 0.05, 0.1)
		else:
			_hauler.let_go()
	if _lowering:
		up = maxf(up - delta / LOWER, 0.0)
		_lowering = up > 0.0
	if _walker:
		var p := to_local(_walker.global_position)
		var end := Vector3(cos(angle), 0.0, -sin(angle)) * BOOM_LONG
		if _walker.controls.take(&"interact") or Vector2(p.x - end.x, p.z - end.z).length() > 2.6:
			_walker.let_go()
		elif Vector2(p.x, p.z).length() > 0.35:
			var before := angle
			angle = rotate_toward(angle, atan2(-p.z, p.x), 1.7 * delta)
			if absf(angle_difference(before, angle)) > 0.001:
				ship.steered()
	else:
		_keep_clear(ship, delta)


## The boom comes to rest beside another mast, never in it.
func _keep_clear(ship: Ship, delta: float) -> void:
	var poles: Array[Vector3] = [to_local(ship.global_position)]
	for t in ship.deck.things():
		if t is Sail and t != self:
			poles.append(to_local(t.global_position))
	for p in poles:
		var far := Vector2(p.x, p.z).length()
		if far < 0.3 or far > BOOM_LONG + 0.15:
			continue
		var off := angle_difference(atan2(-p.z, p.x), angle)
		if absf(off) < 0.16:
			angle += (0.5 if off >= 0.0 else -0.5) * delta


# ---------------------------------------------------------------- how it looks

func _process(delta: float) -> void:
	_boom.rotation.y = lerp_angle(_boom.rotation.y, angle, 1.0 - exp(-12.0 * delta))
	_show()


func _show() -> void:
	_yard.position.y = lerpf(0.13, TALL, up)
	_yard.rotation.z = -0.38 * (1.0 - smoothstep(0.0, 0.35, up))
	_cloth.visible = up > 0.03
	_furled.visible = up < 0.45
	_furled.scale = Vector3(1.0, 1.0 - up * 1.4, 1.0 - up * 1.4)
	_paint.set_shader_parameter(&"up", up)
	_paint.set_shader_parameter(&"fill", _fill)
	_paint.set_shader_parameter(&"flap", _flap)
	if _walker and is_instance_valid(_walker):
		var hand := _rope_in_hand(_walker).origin
		var from := _boom.global_transform * Vector3(BOOM_LONG, 0.0, 0.0)
		var down := (from - hand).normalized()
		var side := down.cross(Vector3.RIGHT if absf(down.x) < 0.9 else Vector3.BACK).normalized()
		_tail.global_transform = Transform3D(Basis(side, down * maxf(from.distance_to(hand) / 0.70, 0.3), side.cross(down)), from)
	else:
		var sway := sin(Time.get_ticks_msec() * 0.0013 + position.x) * 0.06
		_tail.transform = Transform3D(Basis(Vector3.RIGHT, sway + _fill * 0.05), Vector3(BOOM_LONG, 0.0, 0.0))


func pack() -> Dictionary:
	return {"up": snappedf(up, 0.01), "angle": snappedf(wrapf(angle, -PI, PI), 0.01)}


func unpack(d: Dictionary) -> void:
	up = Saves.number(d, "up", 0.0, 0.0, 1.0)
	angle = Saves.number(d, "angle", 0.0, -4.0, 4.0)
	_boom.rotation.y = angle
	_show()
