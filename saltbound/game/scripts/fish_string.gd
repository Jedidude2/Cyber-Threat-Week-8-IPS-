class_name FishString
extends Node3D
## The string on a person's belt with the fish they have speared, for everyone to see. The fish are the ones in Pockets.fish,
## and here they get a body: they trail behind whoever swims, hang down from whoever walks, and slow a swimmer by their weight.
## Blood in the water brings sharks, and a shark will take a fish off the string if it can.
##
##   FishString.of(who).hang(kind, kilos)    puts one on. When it is full the smallest one goes
##   FishString.rip(who, where) -> bool      a shark takes the last one, and leaves its owner alone. False if there is none
##   crouch and interact, held together, drops the last one, and so does  drop_one()  from the bag

const APART := 0.30 ## metres of string between two fish
const BELT := Vector3(-0.30, -0.58, -0.16) ## the knot, measured from the eyes, with the head level. At the front, so that you see your fish when you look down
const HEAVY := 0.032 ## how much each kilo slows a swimmer
const DRIPS := 3.5 ## seconds between two whiffs of blood

var bodies: Array[LiveFish] = []

var _knots: Array[Vector3] = [] # where each mouth is
var _speeds: Array[Vector3] = []
var _until_smell := 2.0

@onready var player: Player = get_parent()
@onready var line: SpearLine = $Line


static func of(who: Player) -> FishString:
	return who.get_node(^"FishString") as FishString


static func rip(who: Player, where: Vector3) -> bool:
	return of(who).rip_one(where)


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 13
	process_physics_priority = 7
	(player.get_node(^"Pockets") as Pockets).changed.connect(_look_again) # the player itself isn't ready yet
	_look_again.call_deferred()


func kilos() -> float:
	var sum := 0.0
	for f in player.pockets.fish:
		sum += float(f.kilos)
	return sum


## Puts a fish on it. If there are five already, the smallest of them all goes back to the sea.
func hang(kind: StringName, weighs: float) -> void:
	if player.pockets.add_fish(kind, weighs):
		player.sounds.play("item_put", -16.0)
		return
	var least := -1
	for i in player.pockets.fish.size():
		if float(player.pockets.fish[i].kilos) < weighs and (least < 0 or float(player.pockets.fish[i].kilos) < float(player.pockets.fish[least].kilos)):
			least = i
	player.say("Your string is full, so the smallest one went back", 4.0)
	if least < 0:
		_float_off(kind, weighs, _belt())
		return
	var gone := player.pockets.take_fish(least)
	_float_off(gone.kind, gone.kilos, _belt())
	player.pockets.add_fish(kind, weighs)


## Lets the last one go. False if there is none.
func drop_one() -> bool:
	var where := _knots[-1] if not _knots.is_empty() else _belt()
	var gone := player.pockets.take_fish()
	if gone.is_empty():
		return false
	_float_off(gone.kind, gone.kilos, where)
	Feel.play(player, &"tap")
	var hunt := Hunt.of(self)
	if hunt:
		hunt.smell(where, 0.8)
	return true


func rip_one(where: Vector3) -> bool:
	var gone := player.pockets.take_fish()
	if gone.is_empty():
		return false
	SpearBits.blood(self, where, 1.2)
	SpearBits.scales(self, where, Vector3.UP, 1.0)
	WorldSounds.play_at(&"bite_snap", where, -6.0)
	Feel.play(player, &"strike")
	player.shake(0.5)
	player.say("It took a fish off your string", 3.5)
	return true


## A dead one that belongs to the sea again. It floats up, and can be speared once more.
func _float_off(kind: StringName, weighs: float, where: Vector3) -> void:
	var hunt := Hunt.of(self)
	if hunt == null or not Species.ALL.has(kind):
		return
	var f := WildFish.make(kind, weighs)
	f.lives_at = &"dropped"
	hunt.add_child(f)
	f.settle(where)
	f._die()


func _belt() -> Vector3:
	return player.camera.global_position + Basis(Vector3.UP, player.camera.global_rotation.y) * BELT


## The pockets have changed. Are these still the right bodies?
func _look_again() -> void:
	var same := bodies.size() == player.pockets.fish.size()
	for i in bodies.size() if same else 0:
		same = same and bodies[i].kind == StringName(player.pockets.fish[i].kind) and absf(bodies[i].kilos - float(player.pockets.fish[i].kilos)) < 0.001
	if same:
		return
	for b in bodies:
		b.queue_free()
	bodies.clear()
	var old := _knots.duplicate()
	_knots.clear()
	_speeds.clear()
	for f in player.pockets.fish:
		var b := LiveFish.make(StringName(f.kind), float(f.kilos))
		add_child(b)
		b.die()
		b.set(&"_limp", 1.0)
		var at: Vector3 = old[bodies.size()] if bodies.size() < old.size() else _belt()
		b.global_position = at + Vector3.DOWN * b.metres * 0.5
		b.led(at, 0.0)
		bodies.append(b)
		_knots.append(at)
		_speeds.append(Vector3.ZERO)
	line.visible = not bodies.is_empty()


func _physics_process(delta: float) -> void:
	if player.controls.held(&"crouch") and not bodies.is_empty() and player._target == null and player.controls.take(&"interact", 0.2):
		drop_one() # but not while you dive for something and mean to pick it up
		return
	if bodies.is_empty():
		return
	var swims := player.mode == Player.Mode.SWIM
	var before := _belt()
	for i in bodies.size():
		var b := bodies[i]
		var wet := _knots[i].y < Sea.height_at(_knots[i].x, _knots[i].z)
		_speeds[i] *= exp(-(3.2 if wet else 0.8) * delta)
		_speeds[i].y -= (0.55 if wet else 9.0) * delta
		var was := _knots[i]
		var to := was + _speeds[i] * delta
		var off := to - before
		if off.length() > APART:
			to = before + off.normalized() * APART
		_speeds[i] = ((to - was) / delta).limit_length(9.0)
		_knots[i] = to
		# the body swings down below its mouth, slowly in the water and at once in the air
		b.global_position += Vector3.DOWN * (0.10 if wet else 2.4) * delta
		b.led(to, 0.0)
		before = to
	if swims:
		player.velocity *= exp(-minf(kilos() * HEAVY, 1.5) * delta)
		_until_smell -= delta
		if _until_smell <= 0.0:
			_until_smell = DRIPS
			var hunt := Hunt.of(self)
			if hunt:
				hunt.smell(_knots[-1], clampf(0.05 + kilos() * 0.008, 0.05, 0.35))


func _process(_delta: float) -> void:
	if not bodies.is_empty():
		line.draw(_belt(), _knots[-1], 0.0, 0.0, player.camera.global_position)
