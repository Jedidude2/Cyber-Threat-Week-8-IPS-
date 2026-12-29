class_name Nerves
extends Node
## How steady one person is, and how much of them a fish can notice. Every player has one. A tool that is aimed says so each
## step with  aim(how_much, zoom)  and from then on the point wanders: a little when you are calm, and a lot when you swim, when
## you run out of air, or when you have held a stretched band for too long. Two seconds without moving calm you down.
##
##   Nerves.of(who).calm      0 to 1                Nerves.of(who).loud      0 to 1, how much noise you make by swimming
##   Nerves.of(who).still     seconds you haven't moved       .lying         you lie on the bottom, or hang just over it

const CALMS_AFTER := 2.0 ## seconds without moving
const STILL := 0.45 ## slower than this counts as not moving. The sea never lets you hang there quite still
const WANDERS := 0.0100 ## radians, when you have only just stopped
const CALM_WANDERS := 0.0016
const BREATHLESS := 0.016 ## more, with no air at all
const HEART := 0.011 ## how far a heartbeat knocks the point up when you are out of air
const NEAR_BOTTOM := 1.7 ## metres

var still := 0.0
var calm := 0.0
var loud := 0.0
var lying := false
var shaky := 0.0 ## 0 to 1, an arm that has had enough. A tool sets it each step

var _aiming := 0.0
var _aim_for := 0.0 # seconds left. It ends by itself if nobody asks again
var _want_zoom := 1.0
var _shown_aim := 0.0
var _zoom := 1.0
var _wide := 68.0
var _off := Vector2.ZERO
var _clock := 0.0
var _until_look := 0.0

@onready var player: Player = get_parent()


static func of(who: Player) -> Nerves:
	return who.get_node(^"Nerves") as Nerves


func _ready() -> void:
	_wide = (player.get_node(^"Camera") as Camera3D).fov # the player itself isn't ready yet
	_clock = randf() * 50.0


## Call this every step while something is being aimed. zoom: 1 is as usual, and 1.3 brings things a third closer.
func aim(how_much := 1.0, zoom := 1.0) -> void:
	_aiming = how_much
	_want_zoom = zoom
	_aim_for = 0.1


func _physics_process(delta: float) -> void:
	var speed := player.velocity.length()
	var moving := player.controls.move().length() > 0.05 or speed > STILL
	still = 0.0 if moving else still + delta
	calm = move_toward(calm, 1.0 if still > CALMS_AFTER else 0.0, delta * (1.6 if still > CALMS_AFTER else 2.5))
	var swims := player.mode == Player.Mode.SWIM
	var noise := clampf(player.effort - 0.9, 0.0, 1.1) * 0.75 + (0.18 if swims and not player.eyes_under and speed > 1.2 else 0.0)
	loud = lerpf(loud, clampf(noise, 0.0, 1.0) if swims else 0.0, 1.0 - exp(-3.0 * delta))
	_aim_for -= delta
	if _aim_for <= 0.0:
		_aiming = 0.0
		_want_zoom = 1.0
		shaky = 0.0
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.25
		lying = swims and player.eyes_under and still > 1.5 and _over_the_bottom()


func _over_the_bottom() -> bool:
	var from := player.global_position + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (NEAR_BOTTOM + 0.5), 1 | 16, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _process(delta: float) -> void:
	_clock += delta
	_shown_aim = lerpf(_shown_aim, _aiming, 1.0 - exp(-6.0 * delta))
	_zoom = lerpf(_zoom, _want_zoom, 1.0 - exp(-7.0 * delta))
	player.camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_wide) * 0.5) / maxf(_zoom, 0.1)))
	var want := Vector2.ZERO
	if _shown_aim > 0.002:
		var short := player.needs.short
		var size := lerpf(WANDERS, CALM_WANDERS, calm) + BREATHLESS * short + 0.005 * clampf(player.effort, 0.0, 1.5)
		want = Vector2(sin(_clock * 0.83) * 0.65 + sin(_clock * 2.17 + 1.0) * 0.35, sin(_clock * 1.21 + 2.0) * 0.60 + sin(_clock * 2.63) * 0.40) * size
		want.y += player.needs.beat * HEART * (0.2 + 0.8 * short) * float(short > 0.0)
		want += Vector2(sin(_clock * 57.0), sin(_clock * 49.0 + 1.0)) * 0.0045 * shaky
		want *= _shown_aim
	# Only the change is added, so your own aim is never pulled away for good.
	player.yaw = wrapf(player.yaw + want.x - _off.x, -PI, PI)
	player.pitch = clampf(player.pitch + want.y - _off.y, -1.52, 1.52)
	_off = want
