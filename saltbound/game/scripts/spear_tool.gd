class_name SpearTool
extends HuntTool
## The pole spear: a long stick with a point, and a loop of rubber at the back end.
##
## On a deck, or with a shark right in front of you, a press is a thrust. Under water you hold the button instead: your hand
## goes up the shaft and the loop stretches. Let go and the spear leaps out of your hand, as far as the cord on your wrist
## lets it. To shoot like that from a deck, hold the aim button first, or simply go on holding after the thrust.

const REACH := 3.1 ## metres from your eyes, for a thrust
const REST := 0.62 ## seconds between thrusts
const FULL := 0.6 ## seconds to draw it all the way
const TIRES := 3.0 ## seconds you can hold it like that before your arm starts to shake
const SLIDES := 0.46 ## metres the shaft slides back through your hand
const FLICK := 0.17 ## let go sooner than this and it is a thrust
const POINT := Vector3(0.0, 0.0, -1.46) ## where the point is on the model
const BUTT := 0.69 ## and where the loop is tied on
const SEAT := -0.10 ## how the shaft sits in the hand when nothing is drawn

var _keen := 0.0 # what a sharp point has saved up, see edges.gd
var drawn_for := 0.0 ## seconds at full draw

var _clock := 9.0
var _done := true
var _drawing := false
var _held_for := 0.0
var _down_for := 0.0 # on a deck, since the thrust
var _loosed := 0.0 # just after a shot

@onready var in_hand: Node3D = $"../Right/SpearInHand"
@onready var _loop: Node3D = in_hand.get_node(^"Loop")
@onready var _band: Node3D = in_hand.get_node(^"Band")
@onready var _web: Node3D = in_hand.get_node(^"Web")


func _ready() -> void:
	super()
	shaft.came_home.connect(func() -> void:
		in_hand.visible = (get_parent() as Hands).shows(&"spear"))


func work(delta: float) -> void:
	_clock += delta
	_loosed = maxf(_loosed - delta, 0.0)
	var c := player.controls
	if not _done and _clock > 0.08:
		_done = true
		_strike()
	if in_arms:
		if _arms_for > 0.5 and c.take(&"use_tool", 0.2):
			_hang_it()
		return
	if fighting():
		_pull = c.held(&"use_tool")
		return
	if shaft.is_out():
		return
	var nerves := Nerves.of(player)
	if _drawing:
		_draw_it(delta, nerves)
		return
	if c.held(&"aim"):
		nerves.aim(0.7, 1.12)
	_down_for = _down_for + delta if c.held(&"use_tool") else 0.0
	if _clock > REST and player.hands.ready_to_use() and c.take(&"use_tool", 0.25):
		_down_for = 0.0
		if (player.mode == Player.Mode.SWIM or c.held(&"aim")) and not _danger_ahead(4.4):
			_start_drawing()
		else:
			_thrust()
	elif _down_for > 0.95 and _done and player.hands.ready_to_use():
		_start_drawing()


func _start_drawing() -> void:
	_drawing = true
	_held_for = 0.0
	drawn_for = 0.0
	power = 0.0
	_sound(&"band_stretch", &"throw", -17.0, 0.8)


func _draw_it(delta: float, nerves: Nerves) -> void:
	_held_for += delta
	if not player.controls.held(&"use_tool"):
		_drawing = false
		if _held_for < FLICK:
			power = 0.0
			_thrust()
		else:
			_let_fly()
		return
	var was := power
	power = minf(power + delta / FULL, 1.0)
	if power >= 1.0:
		if was < 1.0:
			Feel.play(player, &"tap", 0.8)
		drawn_for += delta
	var shakes := clampf((drawn_for - TIRES) / 2.5, 0.0, 1.0)
	nerves.aim(lerpf(0.5, 1.0, power), 1.0 + 0.16 * power)
	nerves.shaky = shakes
	Feel.hold(player, &"band", power)
	if shakes > 0.0:
		Feel.hold(player, &"strain", 0.25 + 0.75 * shakes)
	if player.mode == Player.Mode.SWIM: # it is hard to swim with one arm stretched out
		player.velocity *= exp(-0.9 * power * delta)


func _let_down() -> void:
	_drawing = false
	power = 0.0


func _let_fly() -> void:
	var from := in_hand.global_transform * Transform3D(Basis.IDENTITY, POINT)
	var hard := power
	power = 0.0
	_loosed = 0.35
	_clock = 0.45 # soon ready for a thrust again
	in_hand.hide()
	Feel.play(player, &"release", 0.45 + 0.55 * hard)
	player.shake(0.10 + 0.10 * hard)
	_sound(&"spear_shot", &"throw", -14.0 + 5.0 * hard)
	shaft.shoot(from, _aim_point(5.0), hard, line_start())


func _thrust() -> void:
	_clock = 0.0
	_done = false
	player.sounds.play("stab", -15.0)


func _strike() -> void:
	var from := player.camera.global_position
	var to := from - player.camera.global_basis.z * REACH
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if not n is WildFish and n.call(&"touched_by", from, to, 0.30):
			n.call(&"hurt", player)
			_keen += player.hands.edge(&"spear") - 1.0 # with a sharp point every third hit counts for two
			if _keen >= 1.0:
				_keen -= 1.0
				n.call(&"hurt", player)
			Feel.play(player, &"spear_hit")
			player.shake(0.35)
			return
	var best: WildFish = null
	var where := {}
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		var one := f.where_hit(from, to, 0.07)
		if not one.is_empty() and (best == null or one.far < where.far):
			best = f
			where = one
	if best:
		var at := in_hand.global_transform * Transform3D(Basis.IDENTITY, POINT)
		in_hand.hide()
		shaft.stab(at, best, where, 0.62, line_start())
		return
	if Trees.tap(player, REACH - 0.3): # it takes an axe to cut wood
		return
	if from.y > Sea.height_at(from.x, from.z) and to.y < Sea.height_at(to.x, to.z):
		WorldSounds.play_at(&"splash_small", to, -18.0, 1.2)
		Bits.splash(self, Vector3(to.x, Sea.height_at(to.x, to.z), to.z), 0.4)
		var hunt := Hunt.of(self)
		if hunt:
			hunt.noise(to, 0.4)


# ---------------------------------------------------------------- how it looks

func _process(delta: float) -> void:
	super(delta)
	var back := SLIDES * power
	in_hand.position.z = SEAT + back
	in_hand.position.y = sin(Time.get_ticks_msec() * 0.055) * 0.0016 if drawn_for > TIRES and _drawing else 0.0
	var pulled := power > 0.04
	_loop.visible = not pulled
	_band.visible = pulled
	_web.visible = pulled
	if pulled: # from the crook of the thumb to the back end, and thinner the longer it gets
		var hand := -in_hand.position.z
		var thin := lerpf(1.25, 0.86, power)
		_band.position.z = hand
		_web.position.z = hand
		_band.scale = Vector3(thin, thin, BUTT - hand)


func pose() -> Array[Transform3D]:
	if in_arms:
		return _arms_round_it()
	if fighting():
		return _on_the_line()
	if shaft.is_out() or _loosed > 0.0:
		return [Hands.at(Vector3(0.16, -0.15, -0.60), Vector3(-2, 4, 0)), Hands.at(Vector3(-0.23, -0.24, -0.40), Vector3(6, -24, 6))]
	if _drawing:
		var d := smoothstep(0.0, 1.0, power)
		return [Hands.at(Vector3(0.235 - 0.085 * d, -0.265 + 0.095 * d, -0.20 - 0.32 * d), Vector3(9 - 7 * d, 13 - 10 * d, 0)),
			Hands.at(Vector3(-0.10 - 0.13 * d, -0.26 + 0.03 * d, -0.46 + 0.03 * d), Vector3(9 * d, -20 * d, 0))]
	var k := sin(clampf(_clock / 0.10, 0.0, 1.0) * PI / 2.0) if _clock < 0.10 else 1.0 - smoothstep(0.10, 0.45, _clock)
	var back := Hands.at(Vector3(0.225 - 0.07 * k, -0.235 + 0.03 * k, -0.33 - 0.34 * k), Vector3(9 - 6 * k, 15 - 9 * k, 0))
	return [back, back * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.27 + 0.04 * k))] # the left hand holds further along it


func grips() -> Array[StringName]:
	if in_arms:
		return [&"thick", &"cradle"]
	if fighting():
		return _line_grips()
	if shaft.is_out() or _loosed > 0.0:
		return [&"rest", &"rest"]
	if _drawing:
		return [&"hold", &"rest"]
	return [&"hold", &"hold"]
