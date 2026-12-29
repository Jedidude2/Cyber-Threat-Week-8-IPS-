class_name FelledLog
extends Carried
## One length of palm trunk. It goes on your shoulder with both hands up, so you take one at a time. It rolls, floats and
## stacks, the hook can tow it, and so can you when you swim. An axe splits it in two, and a saw bench gets twice as much out of it.

const THICK := 0.12 ## half as wide as the model
const LONG := 1.45 ## and as long
const BLOWS := 3 ## to split it

var thick := 1.0 ## how much thicker than the model it is
var long := 1.0
var towed_by: Player = null ## someone swimming, who has it by a rope

@onready var picture: MeshInstance3D = $Picture
@onready var solid: CollisionShape3D = $Shape
@onready var rope: RopeLine = $Rope

var _wood: CutWood = null
var _deep := 0.0
var _blows := 0
var _before := Vector3.ZERO
var _since_knock := 1.0
var _since_roll := 1.0


func _ready() -> void:
	super()
	add_to_group(&"choppable")
	hookable = true
	rope.top_level = true
	rope.hide()


func pack() -> Dictionary:
	return {"thick": snappedf(thick, 0.01), "long": snappedf(long, 0.01)}


func unpack(d: Dictionary) -> void:
	thick = Saves.number(d, "thick", 1.0, 0.6, 1.8)
	long = Saves.number(d, "long", 1.0, 0.6, 1.3)
	size = Vector3(THICK * 2.0 * thick, THICK * 2.0 * thick, LONG * long)
	mass = size.x * size.y * size.z * density * 1000.0
	picture.scale = Vector3(thick, thick, long)
	var can := CylinderShape3D.new()
	can.radius = THICK * thick
	can.height = LONG * long - 0.10
	solid.shape = can


# ---------------------------------------------------------------- on your shoulder

func held_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.08, -0.09, 0.4)), Vector3(0.40 + 0.02 * thick, -0.215, -0.20))


## The hands stay on the log when you look up and down.
func pose() -> Array[Transform3D]:
	var level := Transform3D.IDENTITY
	if holder and is_instance_valid(holder):
		var eyes := holder.camera.global_transform
		level = eyes.affine_inverse() * Transform3D(Basis(Vector3.UP, eyes.basis.get_euler().y), eyes.origin)
	return [level * Hands.at(Vector3(0.39, -0.355, -0.44), Vector3(8, 6, 0)), level * Hands.at(Vector3(0.29, -0.165, -0.58), Vector3(12, -24, -50))] # one below it, one steadying the front


func grips() -> Array[StringName]:
	return [&"cradle", &"open"]


func used(who: Player) -> void:
	who.put_down(2.6)


func use(who: Player) -> void:
	if who.mode == Player.Mode.SWIM:
		towed_by = who
		state = State.TOWED
		who.sounds.play("log_pick", -16.0)
		who.say("You have the log by a rope. Swim, and press %s to let it go" % who.controls.button_name(&"interact"), 4.0)
		return
	super(who)


func prompt(who: Player) -> String:
	return "Tow the log" if who.mode == Player.Mode.SWIM else "Take the log on your shoulder"


func taken(who: Player) -> void:
	super(who)
	who.sounds.play("log_pick", -11.0)


# ---------------------------------------------------------------- lying about

func _physics_process(delta: float) -> void:
	super(delta)
	_since_knock += delta
	_since_roll += delta
	if state == State.LOOSE or state == State.TOWED:
		var jolt := (linear_velocity - _before).length()
		if get_contact_count() > 0:
			if jolt > 1.1 and _since_knock > 0.18:
				_since_knock = 0.0
				WorldSounds.play_at(&"log_drop", global_position, clampf(-22.0 + jolt * 3.2, -20.0, -6.0), lerpf(1.1, 0.92, clampf(thick - 0.5, 0.0, 1.0)))
			elif absf(angular_velocity.dot(global_basis.z)) > 3.5 and _since_roll > 1.3 and linear_velocity.length() > 0.5:
				_since_roll = 0.0
				WorldSounds.play_at(&"log_roll", global_position, -17.0 + minf(linear_velocity.length() * 1.5, 6.0))
	_before = linear_velocity
	if towed_by:
		_follow_swimmer(delta)


func _follow_swimmer(delta: float) -> void:
	var who := towed_by
	var hold := who.global_position + Vector3.UP * 1.0
	var way := Vector3(hold.x - global_position.x, 0.0, hold.z - global_position.z)
	if state != State.TOWED or not is_instance_valid(who) or way.length() > 7.0 or who.carrying or who.controls.take(&"interact"):
		towed_by = null
		rope.hide()
		if state == State.TOWED:
			state = State.LOOSE
		return
	if way.length() > 2.1:
		tow(hold, clampf((way.length() - 1.9) * 3.0, 0.0, 4.2))
		if who.mode == Player.Mode.SWIM: # it is a weight to swim with
			who.velocity *= 1.0 - 1.5 * delta


func _process(delta: float) -> void:
	super(delta)
	if towed_by and is_instance_valid(towed_by):
		var way := towed_by.global_position - global_position
		var near := get_global_transform_interpolated() * Vector3(0, THICK * thick, size.z * 0.42 * (1.0 if global_basis.z.dot(way) >= 0.0 else -1.0))
		rope.show()
		rope.draw(towed_by.get_global_transform_interpolated().origin + Vector3.UP * 1.05, near, 0.10)


# ---------------------------------------------------------------- the axe

func axe_finds(from: Vector3, look: Vector3, reach: float, spare := 0.0) -> Dictionary:
	if state != State.LOOSE and state != State.ABOARD or global_position.distance_squared_to(from) > 20.0:
		return {}
	var back := global_transform.affine_inverse()
	var line := TrunkLine.new([Vector3(0, 0, -size.z * 0.5), Vector3(0, 0, size.z * 0.5)], [THICK * thick, THICK * thick])
	var hit := line.meet(back * from, (back.basis * look).normalized(), reach, 0.0, size.z, spare)
	if hit.is_empty():
		return {}
	hit.at = global_transform * (hit.at as Vector3)
	hit["side"] = hit.out
	hit.out = (global_basis * (hit.out as Vector3)).normalized()
	return hit


## Splits it along the grain.
func chop(_who: Player, hit: Dictionary, hard := 1.0) -> Dictionary:
	if _wood == null:
		_wood = CutWood.new()
		_wood.paint_for(picture)
	_blows += 1
	var before := _deep
	_deep += 0.36 * hard
	var up := (global_basis.inverse() * Vector3.UP) * Vector3(1, 1, 0)
	up = up.normalized() if up.length() > 0.2 else Vector3.UP
	var along := Vector3(0, 0, 1)
	_wood.split(along, up.rotated(along, randf_range(-0.05, 0.05)), THICK, _deep * 2.0 * THICK)
	Trees.of(self).litter.chips(hit.at, Vector3.UP, 5, 0.9)
	sleeping = false
	if state == State.LOOSE:
		apply_central_impulse(Vector3.DOWN * mass * 0.3)
	if _blows >= BLOWS:
		_come_apart(global_basis * up)
	return {"before": before * 2.0 * THICK * thick, "through": minf(_deep, 1.0)}


func _come_apart(up: Vector3) -> void:
	WorldSounds.play_at(&"tree_crack", global_position, -13.0, 1.5)
	Trees.of(self).litter.chips(global_position + up * 0.1, up, 12, 1.1)
	var z := global_basis.z.normalized()
	var side := up.cross(z).normalized()
	for s: float in [-1.0, 1.0]: # each half lies with its flat side outwards at first, then falls on its back
		var flat := -side * s
		var half := Transform3D(Basis(flat.cross(z), flat, z), global_position + side * s * 0.05)
		var one := Loose.of(self).drop(&"split", half, linear_velocity + side * s * 1.5 + Vector3.UP * 1.1, pack())
		one.angular_velocity = z * -s * 3.0
	queue_free()
	hide()
	collision_layer = 0
