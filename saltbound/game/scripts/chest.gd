class_name Chest
extends Find
## A chest out of the ground, or out of the hold of a ship. Pry it open, and take what is in it. Then it is a box you can carry.

enum Lid { SHUT, PRYING, OPEN }

const PRY := 1.5 ## seconds
const WIDE_OPEN := -1.85 ## radians

var what := &"" ## the treasure in it, or nothing
var goods := {} ## and the rest
var lid := Lid.SHUT

var _clock := 0.0
var _shown: Node3D = null

@onready var _lid := $Lid as Node3D
@onready var _coins := $Coins as Node3D


func _ready() -> void:
	super()
	_show()


func full() -> bool:
	return what != &"" or not goods.is_empty()


func prompt(_who: Player) -> String:
	match lid:
		Lid.SHUT: return "Pry the chest open"
		Lid.PRYING: return ""
	if what != &"":
		return "Take the " + String(Treasures.ALL[what].name).to_lower()
	if not goods.is_empty():
		return "Take   " + Catalogue.in_words(goods)
	return "Pick up the empty chest"


func usable(who: Player) -> bool:
	return state in [State.LOOSE, State.ABOARD] and (who.carrying == null or (lid == Lid.OPEN and what == &"" and not goods.is_empty()))


func use(who: Player) -> void:
	if lid == Lid.SHUT:
		lid = Lid.PRYING
		_clock = 0.0
		who.sounds.play("tug", -14.0, 0.05, 0.8)
		who.controls.rumble(0.4, 0.2, 0.5)
		return
	if lid == Lid.PRYING:
		return
	if what != &"":
		var id := what
		var at := _shown.global_transform if _shown else global_transform.translated_local(Vector3.UP * 0.2)
		what = &""
		_show()
		var thing := Loose.of(who).drop(StringName("treasure_" + id), at)
		who.take_up(thing)
		return
	if not goods.is_empty():
		var before := goods.duplicate()
		goods = who.pockets.add_all(goods)
		if goods != before:
			who.sounds.play("coins" if before.has(&"old_coin") else "stow", -13.0)
		_show()
		return
	super(who)


func _process(delta: float) -> void:
	super(delta)
	if lid != Lid.PRYING:
		return
	_clock += delta
	var t := _clock / PRY
	if t < 0.5: # it gives a little, and sticks, and gives a little more
		_lid.rotation.x = -0.05 * smoothstep(0.0, 1.0, fract(t * 6.0)) - 0.02 * sin(_clock * 46.0) * t
	else:
		if _lid.rotation.x > -0.11 and t - delta / PRY < 0.5:
			WorldSounds.play_at(&"chest", global_position, -7.0)
		var k := clampf((t - 0.5) / 0.5, 0.0, 1.0)
		_lid.rotation.x = lerpf(-0.08, WIDE_OPEN, 1.0 - pow(1.0 - k, 3.0) + 0.06 * sin(k * PI * 2.0) * (1.0 - k))
	if t >= 1.0:
		lid = Lid.OPEN
		_show()


static func fract(x: float) -> float:
	return x - floorf(x)


## Puts something in it before anybody has seen it.
func fill(treasure: StringName, more: Dictionary) -> void:
	what = treasure
	goods = more
	if is_node_ready():
		_show()


func _show() -> void:
	if lid != Lid.PRYING:
		_lid.rotation.x = WIDE_OPEN if lid == Lid.OPEN else 0.0
	_coins.visible = goods.has(&"old_coin")
	var want := what if Treasures.ALL.has(what) else &""
	if _shown and StringName(_shown.name) != want:
		_shown.free()
		_shown = null
	if want != &"" and _shown == null:
		_shown = Chest.model_of(want)
		_shown.name = want
		add_child(_shown)
		_shown.transform = ($Bed as Node3D).transform * (Transform3D(Basis(Vector3.UP, PI * 0.5)) if want in [&"bronze_shark", &"old_dagger", &"spider_shell"] else Transform3D.IDENTITY)


## What a treasure looks like, without anything that makes it work.
static func model_of(id: StringName) -> Node3D:
	var real := (load("res://scenes/loose/treasure_%s.tscn" % id) as PackedScene).instantiate()
	var look := real.get_node(^"Look") as Node3D
	real.remove_child(look)
	real.free()
	look.owner = null
	return look


func pack() -> Dictionary:
	var d := super()
	d["lid"] = lid == Lid.OPEN
	d["what"] = String(what)
	d["goods"] = goods.duplicate()
	return d


func unpack(d: Dictionary) -> void:
	super(d)
	lid = Lid.OPEN if Saves.yes(d, "lid") else Lid.SHUT
	what = StringName(Saves.word(d, "what"))
	if not Treasures.ALL.has(what):
		what = &""
	goods = Saves.clean_goods(Saves.part(d, "goods"), 60)
	if is_node_ready():
		_show()


# ---------------------------------------------------------------- out of the ground

## Comes up out of a hole: a heave, a wait, and another heave. Then it tips over the edge and lies beside it.
func rise(from: Vector3, to: Vector3, hole: Node3D) -> void:
	var turned := global_basis
	lie_here(Transform3D(turned, from))
	_until_look = 1000.0 # nothing is under it on the way up, and that is fine
	collision_layer = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var beside := hole.global_position - hole.global_basis.z * 0.80
	var t := create_tween()
	t.tween_interval(0.55)
	t.tween_callback(func() -> void: WorldSounds.play_at(&"dig", from, -10.0, 0.8))
	t.tween_method(func(k: float) -> void:
		global_transform = Transform3D(turned * Basis(Vector3.BACK, sin(k * 9.0) * 0.07), from.lerp(to, 0.55 * k)), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.16)
	t.tween_method(func(k: float) -> void:
		global_transform = Transform3D(turned * Basis(Vector3.BACK, sin(k * 7.0) * 0.08), from.lerp(to, 0.55 + 0.45 * k)), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		if hole is Hole:
			(hole as Hole).take_lid())
	t.tween_method(func(k: float) -> void:
		global_transform = Transform3D(turned, to.lerp(beside + Vector3.UP * 0.30, k) + Vector3.UP * sin(k * PI) * 0.12), 0.0, 1.0, 0.36)
	t.tween_callback(func() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		resting = false
		let_go(global_transform, Vector3.ZERO)
		WorldSounds.play_at(&"knock", global_position, -9.0, 0.7))
