class_name Boil
extends Node3D
## The water boils: something big is on its way up. Bubbles rise from below and the surface goes white, harder and harder.
## Its scene is scenes/jobs/boil.tscn.

var strong := 0.0 ## 0 to 1

var _ends := false
var _churn := 0.0

@onready var _bubbles := $Bubbles as CPUParticles3D
@onready var _froth := $Froth as MeshInstance3D
@onready var _foam := _froth.material_override as ShaderMaterial


static func start(near: Node, at: Vector3) -> Boil:
	var b := (load("res://scenes/jobs/boil.tscn") as PackedScene).instantiate() as Boil
	near.get_tree().current_scene.add_child(b)
	b.global_position = at
	WorldSounds.play_at(&"bubbles", at, -4.0, 0.7)
	return b


func _ready() -> void:
	_bubbles.emitting = true


func _process(delta: float) -> void:
	_churn = lerpf(_churn, 0.0 if _ends else 0.25 + 0.75 * strong, 1.0 - exp(-7.0 * delta))
	_foam.set_shader_parameter(&"amount", 0.0)
	_foam.set_shader_parameter(&"churn", _churn)
	_froth.scale = Vector3.ONE * lerpf(0.5, 1.15, strong)


func stop() -> void:
	_ends = true
	_bubbles.emitting = false
	get_tree().create_timer(1.6, false).timeout.connect(queue_free)
