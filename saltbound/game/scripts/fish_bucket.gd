class_name FishBucket
extends Carried
## A tub of sea water with a rope loop on each side. One small fish lives in it for as long as you like, on the deck or in your
## arms. Throw it and everything in it goes flying. Give it a fish with put_fish() and take it out with take_fish().

const REFILL := 1.5 ## seconds near the sea

var fish: Dictionary = {} ## {"kind", "kilos", "by"}, or nothing
var full := true ## there is water in it

var _swimmer: LiveFish = null
var _dry_for := 0.0
var _stir := 0.0
var _was := Vector3.ZERO

@onready var water: MeshInstance3D = $Water


func _ready() -> void:
	super()
	mass = 12.0
	water.material_override = water.material_override.duplicate()
	axis_lock_angular_x = true # it stands up by itself
	axis_lock_angular_z = true
	_show()


func pack() -> Dictionary:
	return {"fish": fish.duplicate(), "full": full}


func unpack(d: Dictionary) -> void:
	fish = BigFish.read(Saves.part(d, "fish"))
	if not fish.is_empty() and not BigFish.is_small(fish.kind):
		fish = {}
	full = Saves.yes(d, "full") or not fish.is_empty() or d.is_empty()
	_show()


# ---------------------------------------------------------------- the fish in it

## Puts a living fish in. False if there is no room or no water for it.
func put_fish(one: Dictionary) -> bool:
	if one.is_empty() or not fish.is_empty() or not full or not BigFish.is_small(one.kind):
		return false
	fish = one
	_stir = 1.0
	_show()
	return true


## Takes the fish out. The water stays. Nothing if there is none.
func take_fish() -> Dictionary:
	var one := fish
	fish = {}
	_stir = 1.0
	_show()
	return one


func _show() -> void:
	if not is_node_ready():
		return
	water.visible = full
	if _swimmer:
		_swimmer.queue_free()
		_swimmer = null
	if not fish.is_empty():
		_swimmer = LiveFish.make(fish.kind, fish.kilos)
		_swimmer.scale = Vector3.ONE * minf(0.22 / _swimmer.metres, 1.0) # a long one has to curl up a bit
		add_child(_swimmer)
		_swimmer.live_in(AABB(Vector3(-0.115, -0.09, -0.115), Vector3(0.23, 0.17, 0.23)))
	title = "bucket" if fish.is_empty() else "bucket with the %s" % BigFish.name_of(fish)


# ---------------------------------------------------------------- carrying it

func held_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.10, 0.0, 0.0)), Vector3(0.0, -0.47, -0.50))


func pose() -> Array[Transform3D]:
	var at := held_at()
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		out.append(_from_camera(Transform3D(Basis.IDENTITY, at * Vector3(side * 0.246, 0.190, 0.0))))
	return out


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


func _from_camera(at: Transform3D) -> Transform3D:
	if not is_instance_valid(holder):
		return at
	var eyes := holder.camera.global_transform
	return eyes.affine_inverse() * Transform3D(Basis(Vector3.UP, eyes.basis.get_euler().y), eyes.origin) * at


func words(who: Player) -> String:
	return "[%s]  %s      [%s]  put it down" % [who.controls.button_name(&"use_tool"), "throw" if fish.is_empty() else "tip it out", who.controls.button_name(&"aim")]


func used(who: Player) -> void:
	if fish.is_empty():
		who.put_down(3.2)
		return
	var ahead := Basis(Vector3.UP, who.camera.global_basis.get_euler().y)
	_spill(who.global_position + Vector3.UP * 1.0 + ahead * Vector3(0, 0, -0.95), ahead * Vector3(0, 0.4, -1.8) + who.velocity)


func let_go(at: Transform3D, speed: Vector3) -> void:
	at.basis = Basis(Vector3.UP, at.basis.get_euler().y)
	super(at, speed)
	var on := speed
	var drift := Drift.of(self)
	if drift and drift.ship.is_over_deck(at.origin):
		on -= drift.ship.velocity_at(at.origin)
	if on.length() > 2.6 and full:
		_spill(at.origin + Vector3.UP * 0.25, speed * 1.15 + Vector3.UP)


## Out it all goes.
func _spill(where: Vector3, speed: Vector3) -> void:
	WorldSounds.play_at(&"bucket", where, -7.0)
	Bits.splash(self, where, 0.8)
	full = false
	_dry_for = 0.0
	var one := take_fish()
	if not one.is_empty():
		var out := Loose.of(self).drop(&"big_fish", Transform3D(Basis(Vector3.UP, randf() * TAU), where), speed, {"fish": one}) as BigFish
		out._last = holder


# ---------------------------------------------------------------- filling it

## Someone with a small fish in their hand can put it in, and anybody can take it up.
func usable(who: Player) -> bool:
	if state not in [State.LOOSE, State.ABOARD]:
		return false
	return who.carrying == null or _fits(who.carrying)


func _fits(thing: Carried) -> bool:
	return thing is BigFish and fish.is_empty() and full and not (thing as BigFish).fish.is_empty() and BigFish.is_small((thing as BigFish).fish.kind)


func prompt(who: Player) -> String:
	if who.carrying and _fits(who.carrying):
		return "Put the %s in the bucket" % (who.carrying as BigFish).title
	return "Pick up the " + title


func use(who: Player) -> void:
	if who.carrying and _fits(who.carrying):
		put_fish((who.carrying as BigFish).take_fish())
		WorldSounds.play_at(&"bucket", global_position, -9.0, 1.2)
		Bits.splash(self, global_position + Vector3.UP * 0.12, 0.25)
		Feel.play(who, &"tap")
	else:
		super(who)


func _process(delta: float) -> void:
	super(delta)
	var moved := global_position.distance_to(_was) / maxf(delta, 0.001)
	_was = global_position
	_stir = maxf(lerpf(_stir, clampf(moved * 0.12, 0.10, 0.5), 1.0 - exp(-1.5 * delta)), 0.10)
	if water.visible:
		(water.material_override as ShaderMaterial).set_shader_parameter(&"stir", _stir)


func _physics_process(delta: float) -> void:
	super(delta)
	if full:
		return
	var top := Sea.height_at(global_position.x, global_position.z) # you dip it in as you go past
	_dry_for = _dry_for + delta if global_position.y - top < 2.1 and (state != State.LOOSE or global_position.y < top + 0.1) else 0.0
	if _dry_for > REFILL:
		full = true
		_stir = 1.0
		WorldSounds.play_at(&"bucket", global_position, -12.0, 1.1)
		_show()
