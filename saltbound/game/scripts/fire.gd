class_name Fire
extends Node3D
## Flames, embers, smoke and the light they give, for anything that burns. Set "burning" and it does the rest: 0 is out,
## 0.3 is glowing embers and 1 is a good blaze. The scene is scenes/bits/fire.tscn. Scale it down for a torch.

@export var smokes := 1.0 ## how much smoke it gives. 0 is none
@export var bright := 1.25 ## how strong its light is
@export var reach := 5.5 ## how far the light goes, in metres
@export var smoke_from := Vector3(0.0, 0.45, 0.0) ## where the smoke comes off it
@export var sound := &"fire" ## the loop it makes
@export var loud := -15.0

var burning := 0.0

var _now := 0.0
var _t := randf() * 10.0
var _wind := Vector2.ZERO
var _until_wind := 0.0
var _voice: AudioStreamPlayer3D

@onready var flames: MeshInstance3D = $Flames
@onready var embers: CPUParticles3D = $Embers
@onready var smoke: CPUParticles3D = $Smoke
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	flames.material_override = flames.material_override.duplicate()
	smoke.position = smoke_from
	_show()


## Straight to how it should be, with no growing up or dying down.
func be(amount: float) -> void:
	burning = amount
	_now = amount
	if is_node_ready():
		_show()


func _process(delta: float) -> void:
	if _now == 0.0 and burning == 0.0:
		return
	_t += delta
	_now = move_toward(_now, burning, delta * 0.9)
	_until_wind -= delta
	if _until_wind <= 0.0:
		_until_wind = 0.4
		_wind = Weather.wind_at(global_position.x, global_position.z)
	_show()


func _show() -> void:
	var on := _now > 0.01
	flames.visible = _now > 0.12
	light.visible = on
	embers.emitting = _now > 0.25
	smoke.emitting = on and smokes > 0.0
	if on and _voice == null and is_inside_tree():
		_voice = WorldSounds.loop(sound, self, loud, 3.0, 30.0)
	if not on:
		if _voice:
			_voice.queue_free()
			_voice = null
		return
	var paint := flames.material_override as ShaderMaterial
	paint.set_shader_parameter(&"strength", clampf((_now - 0.10) / 0.9, 0.0, 1.5))
	paint.set_shader_parameter(&"heart", _now)
	var push := (_wind * 0.022).limit_length(0.20) * global_basis.get_scale().y
	paint.set_shader_parameter(&"lean", Vector3(push.x, 0.0, push.y))
	var flicker := 1.0 + 0.055 * sin(_t * 11.0) + 0.045 * sin(_t * 27.0 + 1.0) + 0.03 * sin(_t * 4.3)
	light.light_energy = bright * minf(_now, 1.3) * flicker * lerpf(1.0, 0.35, Weather.daylight) # you hardly notice it in the sun
	light.omni_range = reach
	smoke.gravity = Vector3(_wind.x * 0.16, 0.30, _wind.y * 0.16)
	if _voice:
		_voice.volume_db = loud + linear_to_db(clampf(_now, 0.05, 1.0))


# ---------------------------------------------------------------- bursts

## Sparks from a hammer or a grindstone. "way" is where they fly.
static func sparks(near: Node, where: Vector3, way: Vector3, amount := 14, speed := 3.2) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _bit("spark")
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.95
	p.amount = maxi(amount, 2)
	p.lifetime = 0.5
	p.direction = way.normalized()
	p.spread = 32.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -7.0, 0)
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	p.scale_amount_curve = _dies_away()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where
	near.get_tree().current_scene.add_child(p)


## A cloud of steam that hisses up, for water on something hot. For smoke say "fumes".
static func steam(near: Node, where: Vector3, size := 1.0, kind := "steam") -> void:
	var p := CPUParticles3D.new()
	p.mesh = _bit(kind)
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.7
	p.amount = int(5 + 4 * size)
	p.lifetime = 1.3
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.3 * size
	p.initial_velocity_max = 0.9 * size
	p.gravity = Vector3(0, 0.3, 0)
	p.angle_max = 360.0
	p.scale_amount_min = 0.12 * size
	p.scale_amount_max = 0.26 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where
	near.get_tree().current_scene.add_child(p)


static var _kept: Dictionary[String, Mesh] = {} # or the graphics card would forget them each time the last one fades


static func _bit(kind: String) -> Mesh:
	if not _kept.has(kind):
		_kept[kind] = load("res://scenes/bits/%s.res" % kind)
	return _kept[kind]


static func _dies_away() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.5, 0.8))
	c.add_point(Vector2(1.0, 0.0))
	return c
