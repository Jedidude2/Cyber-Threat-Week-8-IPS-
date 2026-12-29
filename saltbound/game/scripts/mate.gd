class_name Mate
extends Node
## Looking after each other, with two players. It does nothing while one person plays alone.
##
## Out of health you go down on your back for half a minute, and your mate can help you up by holding the button. A swimmer
## who looks up at somebody on the edge can be pulled aboard with one press.

signal gave_up ## nobody came in time

const HELP_TIME := 4.0 ## seconds to hold the button
const DOWN_TIME := 30.0 ## and how long you have until you pass out
const LEAVE_IT := 1.6 ## seconds to hold the button if you would rather not wait
const HELPED_HEALTH := 30.0
const REACH := 2.1 ## metres along the ground to somebody you help up
const PULL_REACH := 2.7 ## and to somebody you pull out of the water
const HIGHEST := 2.4 ## how far below your feet they may be

var other: Player = null ## your mate. world.gd sets this
var down_for := 0.0 ## seconds you have left while you are down. 0 when you are not
var held_for := 0.0 ## how long the button has been held, as part of all the time it takes
var words := "" ## what the button would do, for your own screen

var _helped := false # somebody is helping you just now, so the time stands still
var _offered := 0.0 # your mate is about to pull you up

@onready var player: Player = get_parent()


func _ready() -> void:
	process_physics_priority = -6 # before the player looks at the same button


func _physics_process(delta: float) -> void:
	if other == null and down_for <= 0.0:
		return
	words = ""
	_offered -= delta
	if down_for > 0.0:
		_wait_for_help(delta)
	elif _offered > 0.0:
		words = "Your mate can pull you up"
	elif other and is_instance_valid(other):
		_look_after_them(delta)
	if words == "":
		held_for = 0.0


## You are out of health, but your mate can still help. They have half a minute.
func go_down() -> void:
	player.lie_down()
	down_for = DOWN_TIME
	held_for = 0.0
	player.sounds.play("gasp", -12.0, 0.04, 0.9)
	player.controls.rumble(0.4, 0.9, 0.5)


func is_down() -> bool:
	return down_for > 0.0


## On your feet again, however that came about.
func up_again() -> void:
	down_for = 0.0
	held_for = 0.0
	words = ""
	player.get_up()


func _wait_for_help(delta: float) -> void:
	var c := player.controls
	if not _helped:
		down_for = maxf(down_for - delta, 0.001)
	_helped = false
	words = "Your mate can help you up.  %d\nHold [%s] to pass out now" % [ceili(down_for), c.button_name(&"interact")]
	held_for = held_for + delta / LEAVE_IT if c.held(&"interact") else 0.0
	if down_for <= 0.001 or held_for >= 1.0 or other == null:
		down_for = 0.0
		held_for = 0.0
		gave_up.emit()


func _look_after_them(delta: float) -> void:
	if player.mode != Player.Mode.WALK and player.mode != Player.Mode.SWIM or player.controls.in_list or player.builder.active:
		return
	var c := player.controls
	var to := other.global_position - player.global_position
	var far := Vector2(to.x, to.z).length()
	if _can_pull(to, far):
		words = "[%s]  Pull your mate up" % c.button_name(&"interact")
		other.mate._offered = 0.2
		if c.take(&"interact", 0.2):
			_pull()
	elif other.mate.is_down() and far < REACH and absf(to.y) < 2.2 and _looks_at(other.global_position + Vector3.UP * 0.2, 0.55):
		words = "Hold [%s] to help your mate up" % c.button_name(&"interact")
		c.take(&"interact", 0.3) # or the same press would use whatever they are lying on
		if c.held(&"interact"):
			held_for += delta / HELP_TIME
			other.mate._helped = true
			if held_for >= 1.0:
				held_for = 0.0
				words = ""
				_help_up()
		else:
			held_for = 0.0


func _looks_at(where: Vector3, how_well: float) -> bool:
	var from := player.head.global_position
	return (-player.head.global_basis.z).dot((where - from).normalized()) > how_well


func _help_up() -> void:
	other.needs.recover()
	other.needs.health = HELPED_HEALTH
	other.mate.up_again()
	if other.hud:
		other.hud.fade(0.0, 0.4)
	other.say("Your mate has helped you up", 4.0)
	other.sounds.play("breath_in", -10.0)
	other.controls.rumble(0.2, 0.4, 0.25)
	player.sounds.play("done", -18.0, 0.0)
	player.controls.rumble(0.2, 0.4, 0.2)


# ---------------------------------------------------------------- out of the water

func _can_pull(to: Vector3, far: float) -> bool:
	if player.mode != Player.Mode.WALK or not player.is_on_floor() or player.carrying or far > PULL_REACH:
		return false
	var floats := other.mode == Player.Mode.SWIM or (other.mode == Player.Mode.DOWN and not other.is_on_floor())
	if other.ship != null or other.depth < 0.05 or not floats:
		return false
	var surface := other.global_position.y + other.depth
	var above := player.global_position.y - surface
	if above < -0.4 or above > HIGHEST or other.head.global_position.y < surface - 0.6: # too low, too high, or they are too deep
		return false
	if not _looks_at(other.head.global_position, 0.70):
		return false
	return other.mode == Player.Mode.DOWN or other.mate._looks_at(player.global_position + Vector3.UP * 1.1, 0.70)


func _pull() -> void:
	var way := other.global_position - player.global_position
	way.y = 0.0
	way = way.normalized()
	var spot := player.global_position
	var space := player.get_world_3d().direct_space_state
	for out: float in [0.55, 0.40, 0.25]: # as near the edge as there is something to stand on
		var at := player.global_position + way * out
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.7, at + Vector3.DOWN * 0.5, player.collision_mask))
		if hit and hit.normal.y > 0.7 and other.has_room(hit.position):
			spot = hit.position
			break
	other.mate._offered = 0.0
	other.be_pulled_up(spot, player.ship)
	other.sounds.play("splash", -16.0)
	other.controls.rumble(0.3, 0.6, 0.3)
	player.sounds.play("stow", -14.0, 0.06, 0.8)
	player.controls.rumble(0.3, 0.8, 0.3)
