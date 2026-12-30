class_name SiteLight
extends Node3D
## The drowned light. Its lamp turns and throws a beam over the sea while its clockwork runs, see the crank in site_thing.gd,
## and its radio mast leans until somebody puts it up again, see job_repair.gd.

const TURNS := 11.0 ## seconds for the lens to go round once
const LEANS := Vector3(9.0, 0.0, 15.0) ## how far the mast hangs over, in degrees

@export var paints: Array[ShaderMaterial] = [] ## of the lens, the glow and the beam

var lit := 0.0
var hang := 1.0 ## 1 with the mast hanging over, 0 with it upright. job_repair.gd moves it too
var swing := 0.0 ## and how far it swings while it is loose, in degrees

var _creak := 4.0
var _t := 0.0

@onready var lens: Node3D = $Tower/Lens
@onready var beam: Node3D = $Tower/Lens/Beam
@onready var glow: Node3D = $Tower/LensGlow
@onready var lamp: OmniLight3D = $Tower/LampLight
@onready var mast: Node3D = $Tower/MastFoot/Mast
@onready var red: Node3D = $Tower/MastFoot/Mast/RedGlow
@onready var stays: Array[RopeLine] = [$Tower/Stay1Rope, $Tower/Stay2Rope, $Tower/Stay3Rope]


func _ready() -> void:
	var sites := Sites.of(self)
	sites.changed.connect(catch_up)
	catch_up()
	_burn(0.0)


func catch_up() -> void:
	if not is_in_group(&"being_mended"):
		hang = 0.0 if Sites.of(self).mast_up else 1.0


func _process(delta: float) -> void:
	_t += delta
	var burns := Sites.of(self).lamp_burns() and (Weather.is_night() or Weather.daylight < 0.45 or Weather.storm > 0.3)
	_burn(move_toward(lit, 1.0 if burns else 0.0, delta * 0.5))
	if lit > 0.0:
		lens.rotate_y(delta * TAU / TURNS)
	_creak -= delta
	if _creak <= 0.0:
		_creak = randf_range(7.0, 15.0)
		if hang > 0.5:
			WorldSounds.play_at(&"metal_groan", mast.global_position + Vector3.UP * 3.0, -20.0, randf_range(0.9, 1.2))
	var wind := 0.35 * sin(_t * 0.9) + 0.2 * sin(_t * 1.7)
	mast.rotation_degrees = LEANS * hang + Vector3(wind * 0.6, 0.0, wind + swing) * (0.25 + 0.75 * hang)
	var up := Sites.of(self).mast_up and hang < 0.05
	red.visible = up and Weather.is_night() and fmod(_t, 2.4) < 1.2
	for i in stays.size():
		var from: Node3D = $Tower/Marks.get_node("Stay%d" % (i + 1))
		var to: Node3D = mast.get_node("Tie%d" % (i + 1))
		stays[i].draw(from.global_position, to.global_position, lerpf(0.25, 2.4 if i > 0 else 0.6, hang))


func _burn(how: float) -> void:
	if how == lit and how != 0.0 and how != 1.0:
		return
	lit = how
	for p in paints:
		p.set_shader_parameter(&"lit", lit)
		p.set_shader_parameter(&"power", lit)
	beam.visible = lit > 0.0
	glow.visible = lit > 0.0
	lamp.visible = lit > 0.0
	lamp.light_energy = 2.2 * lit
