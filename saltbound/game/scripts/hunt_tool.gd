class_name HuntTool
extends HandTool
## What the pole spear and the spear gun have in common: a shaft on a line (spear_shaft.gd), the fight with whatever is on it,
## and the moment you have it in both hands. Then it goes on the string at your belt (fish_string.gd).

const SHOWS_IT := 2.1 ## seconds you hold a fish up before it goes on the string
const PULL_EVERY := 0.92 ## seconds for one pull with both hands
const KICKS := 0.15 ## seconds between two kicks of a tail at least
const STINGS := 9.0 ## what it costs to take hold of a living lionfish with bare hands

var fish: WildFish = null ## the one on the line
var in_arms: LiveFish = null ## the one in both your hands
var power := 0.0 ## how far the band is drawn, for the ring round the dot
var strain := 0.0 ## and how close the point is to tearing out
var drives := 1.0 ## how hard it hits, next to a pole spear
var held_as := &"spear" ## its name in Hands

var _pull := false # hauling
var _pulls := 0.0
var _arms_for := 0.0
var _last_beat := 0
var _since_kick := 0.0
var _until_zip := 0.0
var _until_tug := 0.0

@onready var shaft: SpearShaft = $Shaft


func _ready() -> void:
	shaft.hit_fish.connect(_on_fish)
	shaft.hit_other.connect(_on_other)
	shaft.missed.connect(_on_miss)
	(player.get_node("Controls") as PlayerInput).interrupted.connect(_let_down)


func in_water() -> bool:
	return true


func fighting() -> bool:
	return is_instance_valid(fish) and fish.fight != null and not fish.fight.line_of(shaft).is_empty()


## Where the line starts: at your right hand, unless the tool knows better.
func line_start() -> Vector3:
	return player.hands.right.global_position


## A half drawn band goes slack again, without a shot.
func _let_down() -> void:
	pass


## Whatever it was in the middle of is off. The line stays on your wrist while you climb out.
func put_away() -> void:
	if player.mode == Player.Mode.CLIMB:
		return
	_let_down()
	if in_arms:
		_hang_it()
	if fighting():
		fish.lose(shaft, false)
	fish = null
	strain = 0.0
	shaft.call_back()


# ---------------------------------------------------------------- hits and misses

func _on_fish(f: WildFish, where: Dictionary, hard: float) -> void:
	var hunt := Hunt.of(self)
	var how := f.speared(shaft, where, hard * drives)
	player.struck.emit(f)
	var c := player.controls
	match how:
		&"clean":
			fish = f
			Feel.play(player, &"clean_hit")
			player.shake(0.12)
			if hunt and f.kilos >= 1.0:
				hunt.tell(player, "clean", "Dead at once. Hold [%s] to bring it in" % c.button_name(&"use_tool"))
		&"on":
			fish = f
			Feel.play(player, &"spear_hit")
			player.shake(0.30)
			if hunt:
				hunt.tell(player, "fight", "It is on! Hold [%s] to haul it in, and let it have line when it runs, or the point tears out" % c.button_name(&"use_tool"), 8.0)
		&"tore":
			Feel.play(player, &"tear")
			if hunt:
				hunt.tell(player, "tail", "That only tore its fin. Aim for the head, or just behind it")
		_:
			Feel.play(player, &"bump", 0.7)
			if hunt:
				hunt.tell(player, "glance", "It bounced off. A big one needs a full draw from close by, or a spear gun")


func _on_other(creature: Node) -> void:
	creature.call(&"hurt", player)
	Feel.play(player, &"spear_hit")
	player.shake(0.35)


func _on_miss(what: StringName) -> void:
	var hunt := Hunt.of(self)
	match what:
		&"rock":
			Feel.play(player, &"stone_hit", 0.9)
			if hunt:
				hunt.noise(shaft.point(), 0.75)
		&"sand", &"wood":
			Feel.play(player, &"thud", 0.45)
			if hunt:
				hunt.noise(shaft.point(), 0.45)
		&"line":
			Feel.play(player, &"tap", 1.0)
			player.sounds.play("tug", -20.0, 0.08, 1.2)
			if hunt:
				hunt.noise(shaft.point(), 0.35)


# ---------------------------------------------------------------- the fight

func _physics_process(delta: float) -> void:
	shaft.hold_at(line_start())
	if shaft.has_meta(&"torn"): # the fish pulled it out
		shaft.remove_meta(&"torn")
		Feel.play(player, &"tear")
		player.say("It tore itself loose", 3.0)
	if fighting():
		_fight(delta)
	elif fish:
		fish = null
		strain = 0.0
	else:
		strain = 0.0
	if in_arms:
		_arms_for += delta
		if _arms_for > SHOWS_IT:
			_hang_it()
	_pull = false # work() says so again each step


func _fight(delta: float) -> void:
	var l := fish.fight.line_of(shaft)
	l.hand = line_start()
	l.pull = _pull or (fish.is_dead() and fish.kilos < 1.0) # a little one comes back with the spear
	strain = l.strain
	var pulls: float = fish.fight.power
	var tight: bool = l.tight
	Feel.hold(player, &"fish_run", clampf(pulls * (1.1 if tight else 0.35), 0.0, 1.0), fish.beat())
	if l.pull and strain > 0.3:
		Feel.hold(player, &"strain", (strain - 0.3) / 0.7)
	var beat := floori(fish.beat() / TAU)
	_since_kick += delta
	if beat != _last_beat and _since_kick > KICKS: # every beat of its tail comes up the line, but no faster than a hand can tell them apart
		_last_beat = beat
		_since_kick = 0.0
		if tight and pulls > 0.2:
			Feel.play(player, &"tail_kick", 0.3 + 0.6 * pulls)
			player.shake(0.10 * pulls)
	_until_zip -= delta
	if float(l.runs) > 0.4:
		Feel.hold(player, &"line_run", clampf(float(l.runs) / 5.0, 0.1, 1.0))
		if _until_zip <= 0.0:
			_until_zip = 0.5
			player.sounds.play("line_zip", -16.0, 0.08)
	_until_tug -= delta
	if l.pull:
		_pulls += delta / PULL_EVERY * clampf(1.2 - pulls, 0.25, 1.0)
		if _until_tug <= 0.0 and fish.kilos >= 1.0:
			_until_tug = PULL_EVERY * 0.5
			player.sounds.play("tug", -23.0, 0.08)
	if fish.fight.can_land(l) and l.pull:
		_take_it()


## It is close enough: into both hands with it.
func _take_it() -> void:
	var kind := fish.kind
	var kilos := fish.kilos
	var alive := not fish.is_dead()
	var hunt := Hunt.of(self)
	if hunt:
		hunt.landed(fish)
	fish.end()
	fish = null
	strain = 0.0
	shaft.put_home()
	in_arms = LiveFish.make(kind, kilos)
	add_child(in_arms)
	in_arms.held(player)
	in_arms.transform = _across()
	_both_hands(true)
	_arms_for = 0.0
	if alive:
		Feel.play(player, &"flop")
		player.sounds.play("fish_flop", -10.0)
		if kind == &"lionfish" and not player.outfit.worn.has(&"hands"):
			player.needs.harm(STINGS, &"sting")
			Feel.play(player, &"sting")
			player.sounds.play("sting", -10.0)
			player.say("Its spines sting. Wear gloves for this one", 4.0)
	else:
		in_arms.die()
	var crew := Crew.of(self)
	if crew:
		crew.caught(kind, kilos, player)
	Goals.tell(player, &"speared")


## How it lies in your arms: across in front of you with its nose to the left, and further off the longer it is.
func _across() -> Transform3D:
	var long := in_arms.metres if in_arms else 0.5
	return Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(78.0), deg_to_rad(6.0))), Vector3(0.02, -0.17 - long * 0.05, -0.36 - long * 0.30))


## Holding up a fish takes both hands, so what you hunt with is out of sight for as long.
func _both_hands(full: bool) -> void:
	(get(&"in_hand") as Node3D).visible = not full and (get_parent() as Hands).shows(held_as)


func _hang_it() -> void:
	var one := in_arms
	in_arms = null
	if one == null:
		return
	_both_hands(false)
	FishString.of(player).hang(one.kind, one.kilos)
	one.queue_free()


# ---------------------------------------------------------------- aiming

## What the middle of the picture is on, so that the shaft crosses the line of sight there and not somewhere in front of it.
func _aim_point(far: float) -> Vector3:
	var eyes := player.camera.global_transform
	var from := eyes.origin
	var way := -eyes.basis.z
	var least := far
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * far, 1 | 2 | 16, [player.get_rid()]))
	if not hit.is_empty():
		least = from.distance_to(hit.position)
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		var off := f.place().origin - from
		var along := off.dot(way)
		if along > 0.5 and along < least and (off - way * along).length() < f.metres * 0.7:
			least = along
	return from + way * maxf(least, 1.6)


## Is something that bites right in front of you? Then there is no time to draw.
func _danger_ahead(far: float) -> bool:
	var from := player.camera.global_position
	var to := from - player.camera.global_basis.z * far
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if not n is WildFish and n.call(&"touched_by", from, to, 0.7):
			return true
	return false


# ---------------------------------------------------------------- how it looks

func _process(_delta: float) -> void:
	if in_arms:
		in_arms.transform = in_arms.transform.interpolate_with(_across(), 0.2)


## Hand over hand along a line. "t" counts pulls. Each hand hauls for a bit more than half of the time, then lets go and reaches out.
func _haul(t: float) -> Array:
	var p := fposmod(t, 1.0)
	if p < 0.58:
		return [lerpf(0.17, -0.10, smoothstep(0.0, 1.0, p / 0.58)), 0.0]
	var q := (p - 0.58) / 0.42
	return [lerpf(-0.10, 0.17, smoothstep(0.0, 1.0, q)), sin(q * PI)]


## Both fists on the line, whichever way it goes, as far as arms can.
func _on_the_line() -> Array[Transform3D]:
	var eyes := player.camera.global_transform.affine_inverse()
	var middle := Vector3(0.05, -0.215, -0.43)
	var way := (eyes * shaft.tail() - middle).normalized()
	var off := way.angle_to(Vector3.FORWARD)
	if off > 0.6:
		way = Vector3.FORWARD.slerp(way, 0.6 / off) if off < 3.0 else Vector3.FORWARD
	var along := Basis.looking_at(way)
	var a := _haul(_pulls)
	var b := _haul(_pulls + 0.5)
	return [Transform3D(along, middle + way * a[0] + Vector3(0.035, 0.035, 0.0) * a[1]), Transform3D(along, middle + way * b[0] + Vector3(-0.045, 0.030, 0.0) * b[1])]


func _arms_round_it() -> Array[Transform3D]:
	var fish_now := _across()
	var long := minf(in_arms.metres, 1.15)
	var tail := fish_now * Vector3(0.0, 0.0, long * 0.30)
	var head := fish_now * Vector3(0.0, -long * 0.09, -long * 0.20)
	return [Transform3D(fish_now.basis * Basis(Vector3.UP, PI), tail), Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(-52.0), 0.0)), head)]


func _line_grips() -> Array[StringName]: # a hand that reaches out has let go
	return [&"rest" if _haul(_pulls)[1] > 0.25 else &"fist", &"rest" if _haul(_pulls + 0.5)[1] > 0.25 else &"fist"]


## The sound itself, or the closest thing we have until it is made.
func _sound(kind: StringName, instead: StringName, loud: float, pitch := 1.0) -> void:
	if WorldSounds.versions(kind) > 0:
		player.sounds.play(kind, loud, 0.04, pitch)
	else:
		player.sounds.play(instead, loud - 2.0, 0.04, pitch)
