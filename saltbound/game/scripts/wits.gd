class_name Wits
extends Node
## What an animal does to a person: the view thrown round and turned to what has bitten you, red and white water, stings that
## go on for a while and slow legs. And the bare hands' answers: a push on the nose, and a fish thrown to a shark.
## Everyone has one.

const PUSH_FROM := 2.5 ## metres from your eyes to its nose
const THROW_FROM := 24.0

static var _kept: Dictionary[bool, Mesh] = {}

var slow := 1.0 ## how much of your pace a sting leaves you, 1 is all of it
var held_by: Node3D = null ## an animal that will not let go

var _slow_for := 0.0
var _stings: Array[Array] = [] # [harm each second, seconds left]
var _until_pang := 1.0
var _kick := Vector3.ZERO # how far the view is thrown: up, round and over
var _kick_speed := Vector3.ZERO
var _turn_to: Node3D = null
var _turned := 0.0
var _turn_for := 0.0
var _until_look := 0.0
var _near: Node3D = null
var _far: Node3D = null
var _until_push := 0.0

@onready var who: Player = get_parent()


static func of(player: Player) -> Wits:
	return player.get_node_or_null("Wits") as Wits


func _ready() -> void:
	process_priority = 5 # after the player has set the camera and before the hands follow it
	process_physics_priority = 3


## Something has its teeth in you. "by" is what you get to see, and "way" is where it drags you.
func bitten(by: Node3D, harm: float, way: Vector3, mouth: Vector3, much := 1.0) -> void:
	var side := signf(who.camera.global_basis.x.dot(way)) if way.length() > 0.1 else 1.0
	_kick_speed += Vector3(randf_range(1.0, 2.2), side * 2.6, side * -4.6) * much
	_turn_to = by
	_turn_for = 0.75
	who.velocity += way * 3.4 * much + Vector3.UP * 0.5
	who.shake(1.0 * much)
	var part := who.outfit.part_at(mouth)
	Feel.play(who, &"bite", clampf(much, 0.3, 1.0) * who.outfit.share(&"bite", part)) # through armour it is a dull push
	who.sounds.play("hurt", -8.0)
	WorldSounds.play_at(&"bite_snap", mouth, -4.0)
	Wits.cloud(who, mouth, false, much)
	Wits.cloud(who, mouth, true, much)
	who.needs.harm(harm, &"bite", part)
	var all := Dangers.of(who)
	if all and much > 0.5:
		all.smell(mouth, 0.35)


## Knocked, but not bitten.
func bumped(way: Vector3, harm := 0.0) -> void:
	_kick_speed += Vector3(0.8, 0.0, signf(who.camera.global_basis.x.dot(way)) * -2.6)
	who.velocity += way * 3.0
	who.shake(0.5)
	Feel.play(who, &"bump")
	WorldSounds.play_at(&"splash_big", who.camera.global_position, -16.0, 0.6)
	if harm > 0.0:
		who.needs.harm(harm, &"knock")


## Four tenths at once and the rest over some seconds.
func stung(kind: StringName, harm: float, seconds: float, pace: float, slow_for: float) -> void:
	Feel.play(who, &"sting")
	who.sounds.play("hurt", -8.0)
	WorldSounds.play_at(&"sting", who.global_position, -4.0)
	_kick_speed += Vector3(1.6, 0.0, randf_range(-1.5, 1.5))
	who.shake(0.6)
	who.needs.harm(harm * 0.4, &"sting", &"legs" if kind == &"stingray" else &"")
	_stings.append([harm * 0.6 / maxf(seconds, 1.0), seconds])
	slow = minf(slow, pace)
	_slow_for = maxf(_slow_for, slow_for)


## White water or red water.
static func cloud(near: Node, where: Vector3, red: bool, size := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.92
	p.amount = int((14 if red else 26) * size) + 3
	p.lifetime = 2.6 if red else 1.1
	p.spread = 180.0
	p.initial_velocity_min = 0.2 if red else 0.8
	p.initial_velocity_max = 0.9 if red else 2.8
	p.damping_min = 0.5
	p.damping_max = 1.2
	p.gravity = Vector3(0, 0.15 if red else 1.8, 0)
	p.scale_amount_min = (0.10 if red else 0.02) * (0.6 + 0.5 * size)
	p.scale_amount_max = (0.34 if red else 0.075) * (0.6 + 0.5 * size)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.45, 1.0))
	grow.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = grow
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	if not _kept.has(red):
		_kept[red] = load("res://scenes/bits/%s.res" % ("blood" if red else "drops"))
	p.mesh = _kept[red]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where
	near.get_tree().current_scene.add_child(p)


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_kick_speed += (-_kick * 60.0 - _kick_speed * 9.0) * delta
	_kick += _kick_speed * delta
	_turn_for -= delta
	_turned = move_toward(_turned, 1.0 if _turn_for > 0.0 and is_instance_valid(_turn_to) else 0.0, delta * (8.0 if _turn_for > 0.0 else 2.6))
	var turn := Vector3.ZERO
	var cam := who.camera
	if _turned > 0.0 and is_instance_valid(_turn_to): # you get to see what it was
		var to := cam.global_basis.inverse() * (_turn_to.global_position - _turn_to.global_basis.z * 0.9 - cam.global_position)
		var s := smoothstep(0.0, 1.0, _turned)
		turn.y = clampf(atan2(-to.x, -to.z), -1.5, 1.5) * s * 0.85
		turn.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.9, 0.9) * s * 0.7
	if _kick.length_squared() + turn.length_squared() > 0.000001:
		cam.global_basis = (cam.global_basis * Basis.from_euler(turn + _kick)).orthonormalized()


func _physics_process(delta: float) -> void:
	_hurt_on(delta)
	_until_push -= delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.12
		_look_for_sharks()
	if held_by:
		if not is_instance_valid(held_by):
			held_by = null
		return
	if who.needs.health <= 0.0 or who._target != null:
		return
	if is_instance_valid(_near):
		_hint("[%s] push it away" % who.controls.button_name(&"interact"))
		if _until_push <= 0.0 and who.controls.take(&"interact", 0.2):
			_until_push = 1.0
			_push()
	elif is_instance_valid(_far) and has_fish():
		_hint("[%s] throw it a fish" % who.controls.button_name(&"interact"))
		if _until_push <= 0.0 and who.controls.take(&"interact", 0.2):
			_until_push = 1.0
			Bait.throw(who)


func _hint(words: String) -> void:
	if who.hud:
		who.hint(words)


func _hurt_on(delta: float) -> void:
	if not _stings.is_empty():
		_until_pang -= delta
		if _until_pang <= 0.0:
			_until_pang = 1.0
			var much := 0.0
			for s in _stings:
				much += minf(s[1], 1.0) * float(s[0])
				s[1] = float(s[1]) - 1.0
			_stings = _stings.filter(func(s: Array) -> bool: return float(s[1]) > 0.01)
			who.needs.harm(much, &"sting")
			Feel.play(who, &"pinch", 0.5)
	if _slow_for > 0.0:
		_slow_for -= delta
		var most := (who.swim_speed if who.mode == Player.Mode.SWIM else who.walk_speed) * slow
		var flat := Vector2(who.velocity.x, who.velocity.z).limit_length(most)
		if who.mode != Player.Mode.CLIMB:
			who.velocity.x = flat.x
			who.velocity.z = flat.y
	else:
		slow = 1.0


func is_stung() -> bool:
	return not _stings.is_empty()


func has_fish() -> bool:
	return not who.pockets.fish.is_empty() or who.pockets.goods.get(&"raw_fish", 0) > 0


func _look_for_sharks() -> void:
	_near = null
	_far = null
	var eyes := who.camera.global_position
	var ahead := -who.camera.global_basis.z
	var all := Dangers.of(self)
	var friend := all != null and all.is_friend() and has_fish() # no need to push a friend away when you have something for it
	var close := PUSH_FROM
	var far := THROW_FROM
	for s: Node3D in get_tree().get_nodes_in_group(&"sharks"):
		if not s.visible:
			continue
		var nose := (s.global_transform * Vector3(0, 0, -1.4)) - eyes
		if nose.length() < close and nose.normalized().dot(ahead) > 0.6 and not (friend and s is Shark):
			close = nose.length()
			_near = s
		var to := s.global_position - eyes
		if to.length() < far and to.normalized().dot(ahead) > 0.45:
			far = to.length()
			_far = s


func _push() -> void:
	var s := _near
	_near = null
	_kick_speed += Vector3(-1.0, 0.0, 0.6)
	who.velocity -= -who.camera.global_basis.z * 1.6
	Feel.play(who, &"bump", 0.8)
	WorldSounds.play_at(&"splash_big", who.camera.global_position, -18.0, 0.8)
	Wits.cloud(who, who.camera.global_position - who.camera.global_basis.z * 1.1, false, 0.6)
	if s.has_method(&"pushed"):
		s.call(&"pushed", who)
	else:
		s.call(&"startle")
