class_name BigFish
extends Carried
## A fish out of the water, in somebody's arms, in one hand if it is small, or flapping about on the deck. It lives 40 seconds.
## Get it into the sea, a tub (fish_bucket.gd) or a live well (live_well.gd) before that, or it is food.
##
##   BigFish.hand_to(who, {"kind": &"trevally", "kilos": 18.0, "by": 0})    puts one in somebody's arms
##   thing.fish            the living fish, or nothing if it has died
##   thing.take_fish()     gives you the living fish and takes it out of the world. Tanks, ponds and wells use this

const AIR := 40.0 ## seconds
const TOO_FAST := 1.3 ## times your walking pace with it. Any faster and it slips out of your arms
const SLIPS_AFTER := 0.55 ## seconds of that

var fish: Dictionary = {} ## the living one: {"kind", "kilos", "by" the number of who landed it}
var meat: Dictionary = {} ## the same, once it is dead
var air := AIR

var _body: LiveFish = null
var _twin: MeshInstance3D = null # the same fish for the other person, who sees it where it really is
var _last: Player = null # who had it last
var _too_fast := 0.0
var _until_slap := 3.0
var _until_hop := 1.0
var _jolt := Vector3.ZERO
var _jolt_speed := Vector3.ZERO
var _warned := false

static var _told: Dictionary[int, int] = {} # how often each person has heard how long it lives


## A new one in this person's arms, or at their feet if their arms are full.
static func hand_to(who: Player, one: Dictionary) -> BigFish:
	var ahead := Basis(Vector3.UP, who.camera.global_basis.get_euler().y)
	var made := Loose.of(who).drop(&"big_fish", Transform3D(ahead * Basis(Vector3.UP, PI * 0.5), who.global_position + Vector3.UP * 1.1 + ahead * Vector3(0, 0, -0.6)), Vector3.ZERO, {"fish": one}) as BigFish
	who.take_up(made)
	return made


## Is this one of the small kinds, that live in a tank?
static func is_small(kind: StringName) -> bool:
	return Species.ALL[kind].home == &"tank"


## A fish that somebody else wrote down, with everything checked. Nothing if it makes no sense.
static func read(d: Dictionary) -> Dictionary:
	var kind := StringName(str(d.get("kind", "")))
	if not Species.ALL.has(kind):
		return {}
	var k: Vector3 = Species.ALL[kind].kilos
	return {"kind": kind, "kilos": Saves.number(d, "kilos", k.y, k.x * 0.5, k.z * 1.5), "by": int(Saves.number(d, "by", 0, 0, 3))}


static func name_of(one: Dictionary) -> String:
	return String(Species.ALL[one.kind].name).to_lower()


## Lets a fish go in the sea. It runs for deep water and is gone.
static func swim_off(f: LiveFish, from: Vector3) -> void:
	var at := f.global_position
	var top := Sea.height_at(at.x, at.z)
	var home := f.get_tree().current_scene as Node3D
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, top + 1.0, at.z), Vector3(at.x, top - 14.0, at.z), 1)
	var hit := home.get_world_3d().direct_space_state.intersect_ray(ray)
	var bottom: float = -11.0 if hit.is_empty() else (hit.position as Vector3).y
	f.top_level = false
	f.reparent(home)
	f.let_go()
	f.global_position = Vector3(at.x, clampf(at.y, bottom + 0.1, top - 0.3), at.z)
	f.live_in_sea(at, 16.0, bottom + 0.1)
	f.flee(from, 4.0)
	f.get_tree().create_timer(5.0, false).timeout.connect(f.queue_free)


# ---------------------------------------------------------------- what it is

func pack() -> Dictionary:
	return {"fish": fish.duplicate(), "meat": meat.duplicate(), "air": snappedf(air, 0.1)}


func unpack(d: Dictionary) -> void:
	fish = read(Saves.part(d, "fish"))
	meat = read(Saves.part(d, "meat"))
	air = Saves.number(d, "air", AIR, 0.0, AIR)
	if fish.is_empty() and meat.is_empty():
		queue_free()
		return
	_show_it()


func _one() -> Dictionary:
	return meat if fish.is_empty() else fish


func _show_it() -> void:
	var one := _one()
	_body = LiveFish.make(one.kind, one.kilos)
	add_child(_body)
	_body.lie()
	if fish.is_empty():
		_body.die()
	var long := _body.metres
	title = name_of(one)
	size = Vector3(long * 0.34, long * 0.17, long) # it lies on its side
	density = 0.96
	mass = maxf(one.kilos, 0.4)
	slows = 0.0 if is_small(one.kind) else clampf(0.08 + 0.105 * sqrt(one.kilos) - 0.012 * maxf(one.kilos - 40.0, 0.0) * 0.1, 0.08, 0.8)
	var box := BoxShape3D.new() # each one is its own size
	box.size = size * Vector3(0.9, 1.0, 0.86)
	(get_node(^"Shape") as CollisionShape3D).shape = box


## Gives up the living fish and leaves the world. Nothing, and nothing happens, if it is dead.
func take_fish() -> Dictionary:
	var one := fish
	if one.is_empty():
		return {}
	fish = {}
	if holder:
		holder.hand_over()
	hide()
	queue_free()
	return one


# ---------------------------------------------------------------- in your arms

static func small_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.22, 1.20, 0.35)), Vector3(0.11, -0.235, -0.44))


## A big one lies across your chest with its head to the left, tipped a little so you see its side.
static func big_at(metres: float) -> Transform3D:
	var far := 0.60 + 0.10 * clampf(metres - 0.7, 0.0, 1.0)
	return Transform3D(Basis.from_euler(Vector3(0.07, 1.46, 0.42)), Vector3(0.02, -0.40, -far))


func held_at() -> Transform3D:
	var at := small_at() if is_small(_one().kind) else big_at(_body.metres)
	at.origin += Vector3(_jolt.x, _jolt.y, 0.0) * 0.5
	return at.rotated_local(Vector3.UP, _jolt.x * 0.8).rotated_local(Vector3.RIGHT, _jolt.z)


func pose() -> Array[Transform3D]:
	var at := held_at()
	var under := _body.metres * 0.11 if _body else 0.05
	if is_small(_one().kind):
		return [_from_camera(Transform3D(Basis.IDENTITY, at.origin + Vector3(0.01, -under * 0.8, 0.02))), Hands.AWAY]
	var apart := clampf(_body.metres * 0.22, 0.13, 0.27)
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		var p := at * Vector3(0.0, 0.0, side * apart) # its tail is on the right
		out.append(_from_camera(Transform3D(Basis(Vector3.UP, side * 0.35), p + Vector3(0.0, -under, 0.03))))
	return out


func grips() -> Array[StringName]:
	return [&"cradle", &"none" if is_small(_one().kind) else &"cradle"]


## Your hands are measured from the camera, and this from your eyes with your head level.
func _from_camera(at: Transform3D) -> Transform3D:
	if not is_instance_valid(holder):
		return at
	var eyes := holder.camera.global_transform
	return eyes.affine_inverse() * Transform3D(Basis(Vector3.UP, eyes.basis.get_euler().y), eyes.origin) * at


func words(who: Player) -> String:
	var one := _one()
	var first := "throw"
	if is_small(one.kind):
		first = "keep it to eat" if not fish.is_empty() else "hang it on your string"
	elif fish.is_empty():
		first = "cut it up"
	return "[%s]  %s      [%s]  put it down" % [who.controls.button_name(&"use_tool"), first, who.controls.button_name(&"aim")]


func used(who: Player) -> void:
	if is_small(_one().kind):
		_hang_up(who)
	elif fish.is_empty():
		_cut_up(who)
	else:
		who.put_down(3.2)


func taken(who: Player) -> void:
	super(who)
	_last = who
	_too_fast = 0.0
	_until_slap = randf_range(1.2, 2.5)
	_body.held(who)
	if fish.is_empty():
		_body.state = LiveFish.State.DEAD
	elif _told.get(who.number, 0) < 3 and air > AIR - 1.0:
		_told[who.number] = _told.get(who.number, 0) + 1
		who.say("It lives 40 seconds out of the water. Get it into a %s, or back in the sea" % ("fish bucket" if is_small(fish.kind) else "live well"), 5.0)
	_show_twin(who)


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed)
	if _twin:
		_twin.queue_free()
		_twin = null
	if _body:
		_body.lie()
		if fish.is_empty():
			_body.state = LiveFish.State.DEAD
	_until_hop = randf_range(0.4, 0.9)


func _show_twin(who: Player) -> void:
	if get_tree().get_nodes_in_group(&"players").size() < 2:
		return
	_twin = MeshInstance3D.new()
	_twin.mesh = _body._body.mesh
	_twin.material_override = load("res://materials/fish_%s.tres" % _one().kind)
	_twin.scale = _body._body.scale
	_twin.layers = who.body_layer
	add_child(_twin)


# ---------------------------------------------------------------- on the deck

func prompt(who: Player) -> String:
	if not fish.is_empty():
		return "Pick up the " + title
	if is_small(meat.kind):
		return "Hang the %s on your string" % title if who.pockets.fish.size() < Pockets.STRING else "Your string is full"
	return "Cut up the %s   (%d raw fish)" % [title, Pockets.portions(meat.kilos)]


func use(who: Player) -> void:
	if not fish.is_empty():
		super(who)
	elif is_small(meat.kind):
		_hang_up(who)
	else:
		_cut_up(who)


func _hang_up(who: Player) -> void:
	var one := _one()
	if not who.pockets.add_fish(one.kind, one.kilos):
		who.say("Your string is full", 2.5)
		who.sounds.play("cant", -19.0)
		return
	who.sounds.play("fish_flop", -15.0)
	who.say("On your string, to cook later", 2.0)
	_gone()


func _cut_up(who: Player) -> void:
	var many := Pockets.portions(meat.kilos)
	var left := who.pockets.add(&"raw_fish", many)
	if left >= many:
		return # no room for any of it, and the screen has said so
	if left > 0:
		Sack.drop_from(who, {&"raw_fish": left})
	who.sounds.play("chop_board" if WorldSounds.versions(&"chop_board") > 0 else "fish_flop", -12.0)
	Feel.play(who, &"tap")
	_gone()


func _gone() -> void:
	if holder:
		holder.hand_over()
	hide()
	queue_free()


# ---------------------------------------------------------------- staying alive

func _process(delta: float) -> void:
	var left := minf(delta, 0.1)
	while left > 0.0:
		var d := minf(left, 1.0 / 60.0)
		_jolt_speed += (-_jolt * 170.0 - _jolt_speed * 13.0) * d
		_jolt += _jolt_speed * d
		left -= d
	super(delta)
	if _twin and _body:
		for what: StringName in [&"motion", &"dials"]:
			_twin.set_instance_shader_parameter(what, _body._body.get_instance_shader_parameter(what))


func _physics_process(delta: float) -> void:
	super(delta)
	if is_queued_for_deletion() or _body == null:
		return
	if state == State.LOOSE and not fish.is_empty() and _in_the_sea():
		_swim_away()
		return
	if fish.is_empty():
		return
	air -= delta
	_body.life = clampf(air / AIR, 0.0, 1.0)
	if air <= 0.0:
		_die()
		return
	if air < 13.0 and not _warned:
		_warned = true
		if holder:
			holder.say("It won't last much longer", 2.5)
	if state == State.HELD:
		_struggle(delta)
	else:
		_hop_about(delta)


func _in_the_sea() -> bool:
	var top := Sea.height_at(global_position.x, global_position.z)
	return global_position.y < top - 0.02


func _swim_away() -> void:
	var pond := Pond.of(self)
	if pond and pond.has_inside(global_position) and pond.put_fish(fish, global_position): # it lives there from now on
		Bits.splash(self, global_position, 0.9)
		WorldSounds.play_at(&"fish_splash", global_position, -6.0)
		if is_instance_valid(_last):
			_last.say("The %s takes a look round its new home" % title, 3.0)
			Goals.tell(_last, &"pond")
		fish = {}
		queue_free()
		return
	var f := _body
	_body = null
	Bits.splash(self, global_position, clampf(f.metres, 0.3, 1.2))
	WorldSounds.play_at(&"fish_splash", global_position, -6.0)
	if is_instance_valid(_last) and _last.global_position.distance_to(global_position) < 9.0:
		_last.say("The %s swims off, none the worse for it" % title, 2.5)
	swim_off(f, _last.global_position if is_instance_valid(_last) else global_position + Vector3.UP)
	fish = {}
	queue_free()


func _die() -> void:
	meat = fish
	fish = {}
	_body.die()
	if holder:
		holder.say("The %s has died. It will do for dinner" % title, 3.0)


## It slaps you with its tail now and then, and if you run it is off.
func _struggle(delta: float) -> void:
	var small := is_small(fish.kind)
	var heavy := clampf(float(fish.kilos) / 20.0, 0.1, 1.0)
	_until_slap -= delta
	if _until_slap <= 0.0:
		_until_slap = randf_range(2.6, 6.0) * lerpf(2.2, 1.0, _body.life)
		var hard := (0.25 if small else lerpf(0.5, 1.0, heavy)) * lerpf(0.45, 1.0, _body.life)
		_jolt_speed += Vector3(randf_range(-1.0, 1.0) * 1.6, 1.3, randf_range(-1.0, 1.0) * 3.0) * hard
		_body._flop = 0.7
		holder.sounds.play("fish_flop", -13.0 + 6.0 * hard)
		Feel.play(holder, &"tail_kick" if not small else &"flop", hard)
		if not small:
			holder.shake(0.32 * hard)
	var fast := Vector2(holder.velocity.x, holder.velocity.z).length()
	_too_fast = _too_fast + delta if fast > holder.walk_speed * (1.0 - slows) * TOO_FAST and not small else maxf(_too_fast - delta, 0.0)
	if _too_fast > SLIPS_AFTER:
		holder.say("It slipped out. Don't run with it", 2.5)
		holder.put_down(1.6)


## On the deck it throws itself about, and with bad luck over the side.
func _hop_about(delta: float) -> void:
	_until_hop -= delta
	if _until_hop > 0.0:
		return
	var life := _body.life
	_until_hop = randf_range(0.9, 2.2) * lerpf(2.5, 1.0, life)
	var on := aboard if aboard else _touching
	if state != State.ABOARD and get_colliding_bodies().is_empty():
		return # in the air
	var up := lerpf(0.8, 2.1, life) * randf_range(0.8, 1.1)
	var a := randf() * TAU
	var speed := Vector3(cos(a) * 0.75, up, sin(a) * 0.75)
	if on:
		speed += on.velocity_at(global_position)
	var at := global_transform
	at.origin.y += 0.02
	_leave_ship()
	let_go(at, speed)
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-3, 3), randf_range(-1, 1))
	_until_hop = randf_range(0.9, 2.2) * lerpf(2.5, 1.0, life)
	_body._flop = 0.8
