class_name Pond
extends Node3D
## The lagoon of the home island, closed off with a gate of poles and netting. Big fish live in it for as long as the gate is shut.
## Its middle is the middle of the island. Pond.of(node) finds it from anywhere.

const KEPT_AS := "pond"
const ROOM := 12
const COST := {&"timber": 10, &"rope": 4, &"twine": 6}
const MIDDLE := Vector3(14.0, 0.0, 17.0)
const WIDE := 6.6 ## metres from the middle that they swim
const BOTTOM := -2.55
const SURFACE := -0.16
const DOOR := Vector3(18.6, -0.8, 27.0) ## the middle of the part that lifts, under water
const OUT := Vector3(0.5, 0.0, 0.866) ## the way out to sea from there
const LIFT := 1.42 ## metres
const SURE := 6.0 ## seconds to press again and let them all out

@export var land: LandMap

var built := false
var open := false
var fish: Array[Dictionary] = [] ## each {"kind", "kilos", "by"}

var _swimmers: Array[LiveFish] = []
var _asked := {} # who has been told what an open gate does, and how long ago
var _until_leave := 0.0
var _up := 0.0
var _rise := 1.0 # the gate coming up out of the ground as it is built

@onready var _gate := $Gate as Node3D
@onready var _door := $Gate/Door as Node3D
@onready var _mark := $Mark as Node3D
@onready var _board := $Board as Node3D


static func of(node: Node) -> Pond:
	return node.get_tree().get_first_node_in_group(&"pond") as Pond


func _enter_tree() -> void:
	add_to_group(&"pond")
	add_to_group(&"kept")


func _ready() -> void:
	_show()


func pack() -> Dictionary:
	return {"built": built, "open": open, "fish": fish.duplicate(true)}


func unpack(d: Dictionary) -> void:
	built = Saves.yes(d, "built")
	open = Saves.yes(d, "open")
	fish.clear()
	for one: Variant in Saves.list(d, "fish").slice(0, ROOM):
		var f := BigFish.read(one) if one is Dictionary else {}
		if built and not f.is_empty() and not BigFish.is_small(f.kind):
			fish.append(f)
	_rise = 1.0
	_up = LIFT if open else 0.0
	if is_node_ready():
		_show(true)


## Is this point of the world in the water behind the gate?
func has_inside(at: Vector3) -> bool:
	var p := to_local(at)
	return built and Vector2(p.x - MIDDLE.x, p.z - MIDDLE.z).length() < 12.0 and (p - DOOR).dot(OUT) < 0.0 and land.height(Vector2(p.x, p.z)) < 0.1 and p.y < 0.6


func has_room() -> bool:
	return built and fish.size() < ROOM


## Puts a big living fish in, where it is now or by the board. False if it can't live here.
func put_fish(one: Dictionary, from := Vector3.INF) -> bool:
	if one.is_empty() or BigFish.is_small(one.kind) or not has_room() or open:
		return false
	fish.append(one)
	var f := _add(one)
	if from.is_finite():
		var p := to_local(from)
		var way := Vector2(p.x - MIDDLE.x, p.z - MIDDLE.z).limit_length(WIDE - 0.6)
		f.position = Vector3(MIDDLE.x + way.x, clampf(p.y, -1.2, -0.45), MIDDLE.z + way.y)
		f.flee(from + Vector3.UP)
	_show_board()
	return true


func take_fish(which := -1) -> Dictionary:
	if fish.is_empty() or which >= fish.size():
		return {}
	var one: Dictionary = fish.pop_at(which)
	var f: LiveFish = _swimmers.pop_at(which)
	f.queue_free()
	_show_board()
	return one


# ---------------------------------------------------------------- what there is to see

func _show(again := false) -> void:
	_mark.visible = not built
	_gate.visible = built
	_board.visible = built
	for spot: String in ["MarkUse", "GateUse", "DoorUse", "BoardUse"]:
		(get_node(NodePath(spot)) as Area3D).collision_layer = 8 if built != (spot == "MarkUse") else 0
	for c: CollisionShape3D in $Solid.find_children("*", "CollisionShape3D", true, false):
		c.disabled = not built or (c.name == "Door" and open)
	_place_door()
	if again:
		for f in _swimmers:
			f.queue_free()
		_swimmers.clear()
	while _swimmers.size() < fish.size():
		_add(fish[_swimmers.size()])
	_show_board()


func _add(one: Dictionary) -> LiveFish:
	var f := LiveFish.make(one.kind, one.kilos)
	_swimmers.append(f)
	add_child(f)
	f.ground = func(x: float, z: float) -> float: return land.height(Vector2(x, z))
	f.live_in_pond(MIDDLE, WIDE, BOTTOM, SURFACE)
	return f


func _place_door() -> void:
	_door.position.y = _up
	_gate.position.y = -1.6 * (1.0 - _rise)


## A little board for each fish, with its picture and its weight.
func _show_board() -> void:
	for i in ROOM:
		var plate := $Board/Plates.get_child(i) as Node3D
		plate.visible = i < fish.size()
		if not plate.visible:
			continue
		var card := plate.get_node(^"Card") as MeshInstance3D
		if plate.get_meta(&"kind", &"") != fish[i].kind:
			plate.set_meta(&"kind", fish[i].kind)
			var paper := (card.material_override as ShaderMaterial).duplicate() as ShaderMaterial
			paper.set_shader_parameter(&"icon", Catalogue.icon(StringName("fish_" + String(fish[i].kind))))
			card.material_override = paper
		(plate.get_node(^"Weight") as Label3D).text = Species.in_words(fish[i].kilos)


# ---------------------------------------------------------------- using it

func _looked_at(who: Player) -> int:
	var eyes := who.camera.global_transform
	var best := -1
	var most := 0.93
	for i in fish.size():
		var near := (($Board/Plates.get_child(i) as Node3D).global_position - eyes.origin).normalized().dot(-eyes.basis.z)
		if near > most:
			most = near
			best = i
	return best


## The same words wherever you stand with a fish in your arms, or nothing if you haven't got one.
func _with_fish(who: Player) -> String:
	if not (who.carrying is BigFish) or (who.carrying as BigFish).fish.is_empty():
		return ""
	var one := (who.carrying as BigFish).fish
	if BigFish.is_small(one.kind):
		return "That one belongs in a tank"
	if open:
		return "Shut the gate first"
	return "Let the %s go in the pond" % BigFish.name_of(one) if has_room() else "The pond is full. Twelve is plenty"


## Each spot is a child of its own. See PondSpot.
func prompt_at(spot: StringName, who: Player) -> String:
	if spot == &"MarkUse":
		if who.carrying:
			return "Too late for this one. The lagoon has no gate yet" if who.carrying is BigFish else ""
		var short := who.pockets.short_of(COST)
		return "Close off the lagoon for a fish pond   (%s)" % Catalogue.in_words(COST) if short.is_empty() else "A gate here makes a fish pond. You still need   " + Catalogue.in_words(short)
	var words := _with_fish(who)
	if words != "" or who.carrying:
		return words
	if spot == &"BoardUse":
		var i := _looked_at(who)
		if i >= 0:
			return "Net the %s      %s" % [BigFish.name_of(fish[i]), FishTank.about(fish[i], who)]
		return "Fish pond, %d of %d" % [fish.size(), ROOM]
	if open:
		return "Shut the gate"
	return "Open the gate" if fish.is_empty() else "Open the gate and let %s out" % ("it" if fish.size() == 1 else "all %d fish" % fish.size())


func use_at(spot: StringName, who: Player) -> void:
	if spot == &"MarkUse":
		_build(who)
		return
	if _with_fish(who) != "":
		var thing := who.carrying as BigFish
		if not BigFish.is_small(thing.fish.kind) and not open and has_room():
			var from := who.global_position + (to_global(MIDDLE) - who.global_position).normalized() * 2.0
			put_fish(thing.take_fish(), from)
			Bits.splash(self, Vector3(from.x, 0.05, from.z), 0.9)
			WorldSounds.play_at(&"fish_splash", from, -4.0, 0.9)
			who.controls.rumble(0.35, 0.3, 0.15)
			Goals.tell(who, &"pond")
		return
	if who.carrying:
		return
	if spot == &"BoardUse":
		var i := _looked_at(who)
		if i >= 0:
			BigFish.hand_to(who, take_fish(i))
			WorldSounds.play_at(&"fish_splash", who.global_position, -6.0)
		return
	if not open and not fish.is_empty() and Time.get_ticks_msec() - int(_asked.get(who.number, -100000)) > SURE * 1000.0:
		_asked[who.number] = Time.get_ticks_msec()
		who.say("An open gate lets them out to sea. Press again if you mean it", 5.0)
		who.sounds.play("cant", -20.0)
		return
	open = not open
	_until_leave = 1.6
	WorldSounds.play_at(&"gate", to_global(DOOR), -4.0)
	who.controls.rumble(0.3, 0.2, 0.3)
	for c: CollisionShape3D in $Solid.find_children("Door", "CollisionShape3D", true, false):
		c.set_deferred(&"disabled", open)


func _build(who: Player) -> void:
	if built or who.carrying:
		return
	if not who.pockets.pay(COST):
		who.say("You still need  " + Catalogue.in_words(who.pockets.short_of(COST)), 4.0)
		who.sounds.play("cant", -19.0)
		return
	built = true
	open = false
	_up = 0.0
	_rise = 0.0
	_show()
	who.controls.rumble(0.3, 0.3, 0.2)
	for i in 4:
		get_tree().create_timer(0.1 + i * 0.42, false).timeout.connect(func() -> void: WorldSounds.play_at(&"stake" if i % 2 == 0 else &"build", to_global(DOOR), -6.0))
	who.say("The lagoon is a fish pond now. Bring it a big one", 5.0)


# ---------------------------------------------------------------- the gate

func _process(delta: float) -> void:
	if not built:
		return
	if _rise < 1.0:
		_rise = minf(_rise + delta / 1.7, 1.0)
		_place_door()
	var want := LIFT if open else 0.0
	if _up != want:
		_up = move_toward(_up, want, delta * 0.85)
		_place_door()
	if open and not fish.is_empty():
		_until_leave -= delta
		if _until_leave <= 0.0:
			_until_leave = randf_range(0.7, 1.5)
			_let_out()


## One of them finds the way out: to the gate, through it, and off to sea.
func _let_out() -> void:
	fish.remove_at(0)
	var f: LiveFish = _swimmers.pop_front()
	_show_board()
	var path: Array[Vector3] = [f.position, Vector3(16.9, -0.95, 23.0), DOOR, DOOR + OUT * 6.0 + Vector3(0.6, 0.1, 0.0), DOOR + OUT * 22.0 + Vector3(4.0, -1.6, 0.0)]
	var t := create_tween()
	var speed := clampf(f.metres * 2.6, 1.8, 4.5)
	f.driven(speed, 0.0, 0.6)
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		t.tween_method(func(k: float) -> void:
			f.position = a.lerp(b, k)
			var to := (b - a).normalized()
			f.basis = f.basis.orthonormalized().slerp(Basis.looking_at(to), 0.12), 0.0, 1.0, a.distance_to(b) / speed)
	t.tween_callback(f.queue_free)
