class_name Moray
extends Node3D
## A giant moray in its hole in the reef. This node is the hole, and it looks out along -z.
##
## It sways, breathes with its mouth and watches you. Come closer and it leans out and gapes, which is the warning. Come right up to
## the hole and it strikes, faster than you can see, and holds on. Pull each time it eases its grip and you get free.
## Gloves of steel mesh stop the teeth.

signal warned(who: Player)
signal caught(who: Player)
signal freed(who: Player)

enum State { WATCH, WARN, STRIKE, HOLD, HIDE }

const OUT := 0.44 ## how far it leans out when nothing is up
const LEAN := 0.60
const REACH := 1.25

var state := State.WATCH
var prey: Player = null
var pulls := 0
var kind := &"moray"

var _head := Vector3(0, 0.02, -OUT)
var _face := Vector3(0, 0, -1)
var _out := OUT
var _gape := 0.2
var _sting := 0.0
var _until := 0.0
var _clock := randf() * 20.0
var _held_for := 0.0
var _until_harm := 1.0
var _pressed_in := -1 # which beat the last good pull was in

@onready var _body: MeshInstance3D = $Body


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"reef_dangers")


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if state == State.HIDE:
		return false
	var close := Geometry3D.get_closest_points_between_segments(from, to, global_position, to_global(_head))
	return close[0].distance_to(close[1]) < radius + 0.09


func hurt(who: Player) -> void:
	_sting = 1.0
	WorldSounds.play_at(&"stab_hit", global_position, -12.0)
	Wits.cloud(self, to_global(_head), true, 0.5)
	who.struck.emit(self)
	_hide(30.0)


func startle() -> void:
	_hide(8.0)


func _hide(seconds: float) -> void:
	_free()
	state = State.HIDE
	_until = seconds


func _free() -> void:
	if prey:
		var wits := Wits.of(prey)
		if wits and wits.held_by == self:
			wits.held_by = null
			if prey.hud:
				prey.hint("")
			freed.emit(prey)
		var all := Dangers.of(self)
		if all:
			all.let_go(self, prey)
	prey = null


func _chest(p: Player) -> Vector3:
	return p.camera.global_position - Vector3.UP * 0.25


## The nearest person in front of the hole, and nothing in between.
func _nearest(far: float) -> Player:
	var best: Player = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var d := _chest(p).distance_to(global_position)
		if d < far and p.needs.health > 0.0 and to_local(_chest(p)).z < 0.25:
			far = d
			best = p
	return best


func _physics_process(delta: float) -> void:
	_clock += delta
	_until -= delta
	var d := Dangers.KINDS[kind]
	var all := Dangers.of(self)
	var want := Vector3(0.05 * sin(_clock * 0.7), 0.03 + 0.03 * sin(_clock * 0.9), -OUT)
	var face := Vector3(0.25 * sin(_clock * 0.31), 0.05, -1)
	var quick := 3.0
	var open := 0.16 + 0.14 * sin(_clock * 1.9)
	match state:
		State.WATCH, State.WARN:
			var who := _nearest(6.0)
			if who:
				var at := to_local(_chest(who))
				var far := at.length()
				face = at - want
				if far < float(d.warns_at):
					if state == State.WATCH:
						state = State.WARN
						_until = 0.6
						warned.emit(who)
						if all:
							all.tell(who, kind)
					want = at.normalized() * lerpf(OUT, LEAN, 0.9) + Vector3(0.03 * sin(_clock * 5.0), 0.02, 0)
					want.z = minf(want.z, -0.30)
					open = 0.75 + 0.15 * sin(_clock * 6.0)
					quick = 6.0
					if far < float(d.strikes_at) and _until <= 0.0 and (all == null or all.claim(self, who, 12.0)):
						prey = who
						state = State.STRIKE
						_until = 0.13
				elif state == State.WARN:
					state = State.WATCH
			else:
				state = State.WATCH
		State.STRIKE:
			want = _at_prey()
			face = want
			quick = 34.0
			open = 1.0
			if prey == null or not is_instance_valid(prey):
				_hide(4.0)
			elif _until <= 0.0:
				_got_them(d)
		State.HOLD:
			want = _at_prey()
			face = want
			quick = 26.0
			_hold(delta, d)
			open = 0.10 + (0.34 if _eases() else 0.0)
		State.HIDE:
			want = Vector3(0, 0, -0.10)
			face = Vector3(0, 0, -1)
			quick = 9.0
			open = 0.0
			if _until <= 0.0 and _nearest(1.7) == null:
				state = State.WATCH
	var ease_in := 1.0 - exp(-quick * delta)
	_head = _head.lerp(want, ease_in)
	_out = lerpf(_out, maxf(_head.length() * 1.04, 0.09), ease_in)
	face = face.normalized()
	if face.z > -0.35:
		face.z = -0.35
	_face = _face.lerp(face.normalized(), 1.0 - exp(-minf(quick, 12.0) * delta)).normalized()
	_gape = lerpf(_gape, open, 1.0 - exp(-14.0 * delta))
	_sting = move_toward(_sting, 0.0, delta * 2.4)
	_body.set_instance_shader_parameter(&"head", _head)
	_body.set_instance_shader_parameter(&"facing", _face)
	_body.set_instance_shader_parameter(&"dials", Vector4(clampf(_gape, 0.0, 1.0), _out, 0.0, _sting))


func _at_prey() -> Vector3:
	if prey == null or not is_instance_valid(prey):
		return _head
	return to_local(_chest(prey) - Vector3.UP * 0.12).limit_length(REACH)


func _got_them(d: Dictionary) -> void:
	WorldSounds.play_at(&"bite_snap", to_global(_head), -3.0, 1.2)
	if prey.outfit.wears(&"mesh_gloves"):
		var all := Dangers.of(self)
		if all:
			all.tell(prey, &"mesh_gloves", "The eel bit the steel mesh of your gloves and let go.")
		Feel.play(prey, &"bump", 0.7)
		_hide(10.0)
		return
	var wits := Wits.of(prey)
	if wits:
		wits.bitten(self, d.harm, global_basis.z, to_global(_head), 0.45)
		wits.held_by = self
	state = State.HOLD
	pulls = 0
	_held_for = 0.0
	_until_harm = 1.0
	_pressed_in = -1
	caught.emit(prey)


## Its grip comes and goes like a heartbeat. This is the moment to pull.
func _eases() -> bool:
	return fposmod(_held_for, float(Dangers.KINDS[kind].beat)) > float(Dangers.KINDS[kind].beat) * 0.56


func _hold(delta: float, d: Dictionary) -> void:
	if prey == null or not is_instance_valid(prey) or prey.needs.health <= 0.0:
		_hide(8.0)
		return
	_held_for += delta
	var off := global_transform * Vector3(0, 0, -0.95) - _chest(prey)
	prey.velocity = prey.velocity * exp(-7.0 * delta) + off * 14.0 * delta
	_until_harm -= delta
	if _until_harm <= 0.0:
		_until_harm = 1.0
		prey.needs.harm(d.each_second, &"bite")
		Wits.cloud(self, to_global(_head), true, 0.2)
	var beat := int(_held_for / float(d.beat))
	var press := prey.controls.take(&"interact", 0.05)
	var now := _eases()
	if prey.hud:
		prey.hint(("[%s]  PULL" if now else "[%s]  wait") % prey.controls.button_name(&"interact"))
	Feel.hold(prey, &"strain", 0.25 if now else 0.8)
	if press and now and beat != _pressed_in:
		_pressed_in = beat
		pulls += 1
		prey.velocity += (global_transform.basis * Vector3(0, 0.1, -1)).normalized() * 1.6
		prey.shake(0.35)
		Feel.play(prey, &"tail_kick")
	if pulls >= int(d.pulls) or _held_for > float(d.holds):
		var who := prey
		_hide(14.0)
		who.velocity += (global_transform.basis * Vector3(0, 0.2, -1)).normalized() * 3.0
