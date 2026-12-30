class_name Bolting
extends Area3D
## A part that has to be put in its place and bolted down. Take hold of it and there is a spanner in your hands.
##
## First it has to be in line: it moves with your eyes until its holes sit over the threads. Then hold the button to pull on the
## spanner, and let go once it bites. Too soon and nothing turns, too late and the spanner slips. By yourself the part sags after
## every other pull and has to be lined up again. With a friend who holds it, it stays where it is.

signal bit(who: Player, all: int) ## one good pull. The number counts them from the start
signal slipped(who: Player)
signal finished(who: Player)

const PULLS := 4 ## good pulls for each bolt
const TAKES := 1.05 ## seconds to pull the spanner as far as it goes
const BITES := Vector2(0.60, 0.90) ## the part of a pull where letting go turns the bolt
const EASIER := 0.10 ## how much sooner it bites while somebody holds the part
const SAGS_AFTER := 2 ## good pulls by yourself
const IN_LINE := 0.032 ## metres
const FOLLOWS := 0.42 ## metres for each radian you turn your head
const LOOSEST := 0.17
const TOO_FAR := 2.7

@export var title := "bracket" ## what the prompt calls it

var asks := Callable() ## asks.call(who) gives a reason why not yet, or nothing
var is_open := true
var holder: Player = null ## has the spanner
var mate: Player = null ## holds it in place
var turned := PackedFloat32Array([0.0, 0.0]) ## how far each bolt is in, 0 to 1
var off := Vector2(0.10, -0.08) ## how far the part is out of line, in metres
var in_line := false
var pull := 0.0 ## how hard the spanner is pulled just now
var sweet := false ## letting go now turns the bolt

var _since_sag := 0
var _still := 0.0
var _before := Basis.IDENTITY
var _swung := 0.0 # where the spanner stands, in radians
var _t := 0.0
var _creak := 0.0

@onready var part: Node3D = $Part
@onready var bolts: Array[Node3D] = [$Part/Bolt1, $Part/Bolt2]
@onready var spanner: Node3D = $Spanner


static func make(home: Node, where: Transform3D, called: String) -> Bolting:
	var b := (load("res://scenes/jobs/bolting.tscn") as PackedScene).instantiate() as Bolting
	b.title = called
	home.add_child(b)
	b.global_transform = where
	return b


func _ready() -> void:
	spanner.hide()
	_show_it()


## player.gd lets go of anything that isn't part of a ship, unless it says this.
func works_ashore() -> bool:
	return true


func which() -> int:
	return 0 if turned[0] < 1.0 else 1


func all() -> int:
	return roundi((turned[0] + turned[1]) * PULLS)


func is_done() -> bool:
	return turned[0] >= 1.0 and turned[1] >= 1.0


# ---------------------------------------------------------------- taking hold of it

func usable(who: Player) -> bool:
	return is_open and not is_done() and who.carrying == null and who.mode == Player.Mode.WALK and (holder == null or (mate == null and holder != who))


func prompt(who: Player) -> String:
	var why := str(asks.call(who)) if asks.is_valid() else ""
	if why != "":
		return why
	return "Take the spanner to the %s" % title if holder == null else "Hold the %s in place" % title


func use(who: Player) -> void:
	if asks.is_valid() and str(asks.call(who)) != "":
		who.sounds.play("cant", -16.0)
		return
	who.take_hold(self)
	if who.holding_on != self:
		return
	if holder == null:
		holder = who
		pull = 0.0
		_before = who.camera.global_basis
		WorldSounds.play_at(&"spanner", global_position, -14.0, 1.2)
	else:
		mate = who
		in_line = true
		off = Vector2.ZERO
		who.sounds.play("stow", -14.0)
	Feel.play(who, &"tap", 1.0)


func let_go(who: Player) -> void:
	if who == holder:
		holder = null
		pull = 0.0
		if mate: # your mate takes over the spanner
			holder = mate
			mate = null
			_before = holder.camera.global_basis
	elif who == mate:
		mate = null
		_since_sag = 0
	spanner.visible = holder != null


## Stay where you are, or step right back to leave it.
func walk(who: Player, push: Vector2) -> Vector2:
	if push.y > 0.7:
		who.let_go()
		return push
	return Vector2.ZERO


func words(who: Player) -> String:
	var leave := "      [%s]  let go" % who.controls.button_name(&"interact")
	if who == mate:
		return "Hold it steady" + leave
	if not in_line:
		return "Look round to push it into line" + leave
	return "[%s]  pull, and let go when it bites%s" % [who.controls.button_name(&"use_tool"), leave]


func pose(who: Player) -> Array[Transform3D]:
	var eyes := who.camera.global_transform.affine_inverse()
	if who == mate or not in_line:
		var at := eyes * part.get_global_transform_interpolated()
		return [at * Transform3D(Basis.IDENTITY, Vector3(0.21, -0.02, 0.06)), at * Transform3D(Basis.IDENTITY, Vector3(-0.21, -0.02, 0.06))]
	var on := eyes * spanner.get_global_transform_interpolated()
	return [on * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.40)), on * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.27))]


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


## For the gauge on the screen. See work_gauge.gd.
func gauge(who: Player) -> Dictionary:
	if who != holder:
		return {}
	return {"pull": pull, "from": BITES.x - (EASIER if mate else 0.0), "to": BITES.y, "off": Vector2.ZERO if in_line else off / LOOSEST, "in_line": in_line, "done": turned, "sweet": sweet}


# ---------------------------------------------------------------- the work

func _physics_process(delta: float) -> void:
	_t += delta
	if holder and (not is_instance_valid(holder) or holder.holding_on != self):
		let_go(holder)
	if mate and (not is_instance_valid(mate) or mate.holding_on != self):
		let_go(mate)
	if holder and holder.controls.take(&"interact"):
		holder.let_go()
	if mate and mate.controls.take(&"interact"):
		mate.let_go()
	if holder == null:
		return
	var why := str(asks.call(holder)) if asks.is_valid() else ""
	if why != "": # something else has come up
		holder.hint(why)
		pull = 0.0
		sweet = false
	elif in_line:
		_pull(delta)
	else:
		_line_up(delta)
	if holder:
		_before = holder.camera.global_basis
	_show_it()


## It goes where you look.
func _line_up(delta: float) -> void:
	var moved := (_before.inverse() * holder.camera.global_basis).get_euler()
	off += Vector2(-moved.y, moved.x) * FOLLOWS
	off += Vector2(sin(_t * 1.9), cos(_t * 1.3)) * 0.02 * delta
	off = off.limit_length(LOOSEST)
	Feel.hold(holder, &"strain", 0.15 + 0.5 * off.length() / LOOSEST)
	_still = _still + delta if off.length() < IN_LINE else 0.0
	if _still > 0.22:
		_still = 0.0
		in_line = true
		_since_sag = 0
		off = Vector2.ZERO
		pull = 0.0
		WorldSounds.play_at(&"spanner", global_position, -9.0, 0.8)
		Feel.play(holder, &"latch", 1.0)


func _pull(delta: float) -> void:
	var opens := BITES.x - (EASIER if mate else 0.0)
	if holder.controls.held(&"use_tool"):
		pull += delta / TAKES * lerpf(1.25, 0.8, pull)
		var now := pull >= opens and pull <= BITES.y
		if now and not sweet:
			Feel.play(holder, &"nibble", 1.0)
			holder.sounds.play("tick", -14.0)
		sweet = now
		Feel.hold(holder, &"strain", pull)
		_creak -= delta
		if _creak <= 0.0:
			_creak = 0.34
			WorldSounds.play_at(&"creak", global_position, -21.0 + pull * 7.0, 1.2 + pull * 0.5)
		if pull >= 1.0:
			_slip()
	elif pull > 0.0:
		if sweet:
			_bite()
		pull = 0.0
		sweet = false


func _bite() -> void:
	var n := which()
	turned[n] = minf(turned[n] + 1.0 / PULLS, 1.0)
	if turned[n] > 0.99:
		turned[n] = 1.0
	_since_sag += 1
	WorldSounds.play_at(&"spanner", global_position, -5.0, 0.95 + 0.08 * turned[n])
	Feel.play(holder, &"latch", 1.0)
	holder.shake(0.05)
	var who := holder
	bit.emit(who, all())
	if is_done():
		if mate:
			mate.let_go()
		if holder:
			holder.let_go()
		_show_it()
		who.sounds.play("done", -12.0)
		finished.emit(who)
	elif mate == null and _since_sag >= SAGS_AFTER:
		knock_out(0.11)


func _slip() -> void:
	var n := which()
	turned[n] = maxf(turned[n] - 0.5 / PULLS, 0.0)
	pull = 0.0
	sweet = false
	WorldSounds.play_at(&"spanner", global_position, -3.0, 0.62)
	Bits.dust(self, bolts[n].global_position, 0.6)
	Feel.play(holder, &"stone_hit", 0.8)
	holder.shake(0.22)
	slipped.emit(holder)
	if mate == null:
		knock_out(0.08)


## Out of line again: it sags, or something has hit it.
func knock_out(how_far: float) -> void:
	in_line = false
	_since_sag = 0
	_still = 0.0
	pull = 0.0
	sweet = false
	off = Vector2.from_angle(randf_range(0.0, TAU)) * how_far
	WorldSounds.play_at(&"spanner", global_position, -10.0, 0.7)
	if holder:
		_before = holder.camera.global_basis
		Feel.play(holder, &"bump", 0.7)


func _show_it() -> void:
	part.position = Vector3(off.x, off.y, 0.0 if in_line else 0.035)
	part.rotation.z = -off.x * 1.6
	for i in 2:
		bolts[i].position.z = lerpf(0.085, 0.02, turned[i])
		bolts[i].rotation.z = -turned[i] * PULLS * PI / 3.0
	spanner.visible = holder != null and in_line
	if spanner.visible:
		_swung = lerpf(_swung, -0.35 - pull * 0.95, 0.35)
		var flat := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) # its long side lies along the part, and its thickness along the bolt
		spanner.transform = Transform3D(Basis(Vector3.BACK, _swung) * flat, bolts[which()].position + part.position + Vector3(0, 0, 0.02))


func pack() -> Dictionary:
	return {"a": snappedf(turned[0], 0.01), "b": snappedf(turned[1], 0.01)}


func unpack(d: Dictionary) -> void:
	turned[0] = Saves.number(d, "a", 0.0, 0.0, 1.0)
	turned[1] = Saves.number(d, "b", 0.0, 0.0, 1.0)
	_show_it()
