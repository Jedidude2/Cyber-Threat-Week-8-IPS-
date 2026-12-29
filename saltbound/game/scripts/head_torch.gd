class_name HeadTorch
extends Node3D
## The light on your head. The torch button (T, or down on the controller) puts it on and off.
##
## It is worn in a place of its own, see Outfit, so it goes together with any hat or mask, and it works in air and in water.
## The light is in the world, so it lights things for everybody. Other people also see the lamp on your head and its beam,
## and you see the specks that drift through it.

const KIND := &"head_torch"
const BRIGHT := 3.0 ## a lantern is 1.6
const REACH := 27.0 ## metres
const WIDE := 25.0 ## degrees from the middle of the beam to its edge
const COMES_ON := 0.10 ## seconds
const LAGS := 16.0 ## how fast the beam follows your head. Lower trails further behind

var lit := false
var now := 0.0 ## how bright it is at this moment, 0 to 1

var _aim := Quaternion.IDENTITY
var _until_look := 0.0 # seconds until it looks whether you have a torch yet
var _made_ready := false
var _faint := 0 # pictures still to draw with the light too faint to see
var _body: Node = null # yours, if there is anybody to see it
var _lens: Array[MeshInstance3D] = []

@onready var player: Player = get_parent().get_parent()
@onready var light: SpotLight3D = $Light
@onready var beam: MeshInstance3D = $Beam
@onready var glare: MeshInstance3D = $Glare
@onready var specks: MeshInstance3D = $Specks


static func of(who: Player) -> HeadTorch:
	return who.head.get_node_or_null(^"Torch") as HeadTorch


func _ready() -> void:
	process_priority = 6 # after the camera and whatever shakes it
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	light.spot_range = REACH
	light.spot_angle = WIDE
	light.visible = false
	for n: Node3D in [beam, glare, specks]:
		n.visible = false
	specks.material_override = specks.material_override.duplicate() # two people have two beams
	if not player.is_node_ready():
		await player.ready
	beam.layers = player.body_layer # everyone sees these but you
	glare.layers = player.body_layer
	specks.layers = player.own_layer


## Do you have one on your head?
func worn() -> bool:
	return player.outfit.wears(KIND)


func _process(delta: float) -> void:
	if lit and not worn():
		lit = false
	if not player.builder.active and player.controls.take(&"torch"):
		press()
	now = move_toward(now, float(lit), delta / COMES_ON)
	var eyes := player.head.global_transform.orthonormalized()
	_aim = _aim.slerp(eyes.basis.get_rotation_quaternion(), 1.0 - exp(-LAGS * delta)) if now > 0.0 else eyes.basis.get_rotation_quaternion()
	global_transform = Transform3D(Basis(_aim), eyes * Vector3(0.0, 0.09, -0.06))
	var there := now > 0.01
	light.visible = _get_ready(delta) or there
	beam.visible = there
	glare.visible = there
	specks.visible = there
	if there:
		light.light_energy = BRIGHT * now
		var wet := float(player.eyes_under)
		beam.set_instance_shader_parameter(&"strength", now * lerpf(lerpf(0.02, 0.05, 1.0 - Weather.daylight), 0.075, wet))
		glare.set_instance_shader_parameter(&"strength", now)
		var paint := specks.material_override as ShaderMaterial
		paint.set_shader_parameter(&"amount", now)
		paint.set_shader_parameter(&"wet", wet)
		paint.set_shader_parameter(&"way", player.camera.global_basis.inverse() * -global_basis.z)
	_show_lamp()


## In a browser the picture stops for a moment when a light like this first falls on things. So that comes as you get your first
## torch, or behind the black start if you have one, and not when you press the button: three pictures with a light too faint to see.
func _get_ready(delta: float) -> bool:
	if not _made_ready:
		_until_look -= delta
		if _until_look > 0.0:
			return false
		_until_look = 0.5
		if player.needs.has_torch and not get_tree().current_scene.get_children().any(func(n: Node) -> bool: return n is WarmUp):
			_made_ready = true
			_faint = 3
	if _faint <= 0:
		return false
	_faint -= 1
	light.light_energy = 0.0005
	return true


## The button. If it is still in your bag you put it on first.
func press() -> void:
	if not worn():
		if player.pockets.have(KIND) < 1:
			player.say("You have no light yet. A head torch is made at a workbench, once you know how", 4.0)
			return
		var why := player.outfit.put_on(KIND)
		if why != "":
			player.say(why, 3.0)
			return
	lit = not lit
	player.sounds.play("torch_on" if lit else "torch_off", -12.0)


## The glass of the lamp on your body glows as well.
func _show_lamp() -> void:
	var body := player.get_node_or_null(^"Body")
	if body != _body:
		_body = body
		_lens.clear()
		if body:
			for m: MeshInstance3D in body.find_children("head_torch_lens", "MeshInstance3D", true, false):
				_lens.append(m)
	if body:
		for m in _lens:
			m.set_instance_shader_parameter(&"lit", now)
