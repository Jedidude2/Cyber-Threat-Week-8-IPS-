class_name BeastBait
extends Carried
## What brings a named animal up: a tub of old fish, a box that ticks like a heart, or a plate that flashes. Throw it in where the
## animal lives, at the hour when it hunts. It stays about where it went in, on a stone, so a fight has a middle to go round.

@export var what := &"tub"
@export var hangs := 0.0 ## metres of line from the float down to the thing itself. 0 if it floats

var jaws := Vector3.INF ## where the mouth is that has hold of what hangs from it
var wanted_by := 0 ## the number of the note it belongs to, see Jobs.offers

var _wet := 0.0 # seconds in the water
var _moor := Vector3.INF # where it went in
var _deep := 0.0 # how far down it hangs
var _jerk := 0.0
var _clock := 0.0

@onready var _hang := get_node_or_null(^"Hang") as Node3D
@onready var _line := get_node_or_null(^"Line") as RopeLine
@onready var _glint := get_node_or_null(^"Hang/Glint") as Node3D
@onready var _slick := get_node_or_null(^"Slick") as Slick


func _init() -> void:
	super()
	precious = true
	hookable = true
	swims = true


func _ready() -> void:
	super()
	add_to_group(&"beast_bait")
	if _hang:
		_hang.set_meta(&"home", _hang.transform)


## The one that belongs to this note, or null.
static func for_note(near: Node, id: int) -> BeastBait:
	for n in near.get_tree().get_nodes_in_group(&"beast_bait"):
		if n is BeastBait and (n as BeastBait).wanted_by == id and not n.is_queued_for_deletion():
			return n as BeastBait
	return null


## It lies in the water where something can come for it.
func is_out() -> bool:
	return state == State.LOOSE and _wet > 0.5


## Where the thing itself is.
func place() -> Vector3:
	return _hang.global_position if _hang and is_out() else global_position


## Whatever has hold of it pulls it along to here.
func dragged(to: Vector3, step: float) -> void:
	if not _moor.is_finite():
		return
	_moor = _moor.move_toward(Vector3(to.x, _moor.y, to.z), step)
	var off := Vector3(_moor.x - global_position.x, 0.0, _moor.z - global_position.z) * 3.0
	linear_velocity = Vector3(lerpf(linear_velocity.x, off.x, 0.2), linear_velocity.y, lerpf(linear_velocity.z, off.z, 0.2))


## Where it hangs when nobody has hold of it.
func hangs_at() -> Vector3:
	return global_position + Vector3.DOWN * maxf(_deep, 0.1)


func bitten() -> void:
	_jerk = 1.0


## Something has it in its mouth.
func shaken(delta: float) -> void:
	_jerk = 1.0
	apply_central_force(Vector3(sin(_clock * 19.0), -0.6 + 0.5 * sin(_clock * 13.0), cos(_clock * 17.0)) * mass * 9.0 * (delta * 60.0))


func taken(who: Player) -> void:
	super(who)
	_wet = 0.0
	_moor = Vector3.INF


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed * 0.55) # not far. You want to reach what comes for it
	_wet = 0.0
	_moor = Vector3.INF


func words(who: Player) -> String:
	return "[%s]  throw it in      [%s]  put down" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")]


func _physics_process(delta: float) -> void:
	super(delta)
	_clock += delta
	_jerk = maxf(_jerk - delta * 1.5, 0.0)
	if state != State.LOOSE:
		return
	if global_position.y > Sea.height_at(global_position.x, global_position.z) + size.y * 0.5:
		return
	_wet += delta
	if _wet > 1.0 and not _moor.is_finite():
		_moor = global_position
		var all := Dangers.of(self)
		var low := all.ground_at(global_position) if all else -11.0
		_deep = clampf(-low - 0.35, 0.0, hangs)
		WorldSounds.play_at(&"plop", global_position, -10.0)
	if _moor.is_finite():
		var off := Vector3(_moor.x - global_position.x, 0.0, _moor.z - global_position.z)
		apply_central_force((off * 1.6 - Vector3(linear_velocity.x, 0.0, linear_velocity.z) * 0.8).limit_length(5.0) * mass)


func _process(delta: float) -> void:
	super(delta)
	var out := is_out()
	if _slick:
		_slick.much = move_toward(_slick.much, 1.0 if out else 0.0, delta * 0.25)
	if _hang == null:
		return
	if not out:
		_hang.top_level = false
		_hang.transform = _hang.get_meta(&"home")
		_line.visible = false
		if _glint:
			_glint.visible = false
		return
	_hang.top_level = true
	var down := _deep * clampf((_wet - 0.5) / 2.5, 0.05, 1.0)
	var at := global_position + Vector3(0.12 * sin(_clock * 0.9), -maxf(down, 0.35), 0.12 * cos(_clock * 0.7)) + Vector3(sin(_clock * 23.0), 0.0, cos(_clock * 19.0)) * 0.22 * _jerk
	if jaws.is_finite():
		at = jaws
	_hang.global_transform = Transform3D(Basis(Vector3.UP, _clock * 1.3) * Basis(Vector3.RIGHT, 0.25 * sin(_clock * 1.7)), at)
	_line.visible = true
	_line.draw(global_position, at, 0.05)
	if _glint:
		var f := maxf(sin(_clock * 1.3 * 2.0), 0.0)
		_glint.visible = f > 0.1
		_glint.scale = Vector3.ONE * (0.4 + 2.0 * f)


func pack() -> Dictionary:
	return {"wanted_by": wanted_by}


func unpack(d: Dictionary) -> void:
	wanted_by = int(Saves.number(d, "wanted_by", 0, 0, 1e9))


## Not while the animal lies beside it with no fight left. The same button takes hold of that one, and nobody wants a tub of fish then.
func usable(who: Player) -> bool:
	for b: NamedBeast in get_tree().get_nodes_in_group(&"named_beasts"):
		if b.doing == &"worn" and b.global_position.distance_to(global_position) < 9.0:
			return false
	return super(who)
