class_name DragFloat
extends Node3D
## A float on a line that a big animal drags behind it. It hops over the waves, is pulled under, and comes up again when the
## animal does, so that you always know where that is. Its scene is scenes/jobs/drag_float.tscn.

const LONG := 5.5 ## metres of line

var beast: Node3D
var tied := Vector3.ZERO ## where the line is made fast, measured from the animal

var _loose := false
var _speed := Vector3.ZERO
var _spin := 0.0

@onready var _line := $Line as RopeLine
@onready var _body := $Float as Node3D


static func tie(to: Node3D, at: Vector3) -> DragFloat:
	var f := (load("res://scenes/jobs/drag_float.tscn") as PackedScene).instantiate() as DragFloat
	f.beast = to
	f.tied = at
	to.get_tree().current_scene.add_child(f)
	f.global_position = to.global_transform * at + to.global_basis.z * 1.5
	return f


func come_off() -> void:
	_loose = true
	get_tree().create_timer(25.0, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(beast):
		_loose = true
	var top := Sea.height_at(global_position.x, global_position.z)
	_speed.y += clampf((top + 0.02 - global_position.y) * 14.0, -9.8, 9.0) * delta
	_speed *= exp(-1.7 * delta)
	if not _loose:
		var from := beast.global_transform * tied
		var pull := from - global_position
		var over := pull.length() - LONG
		if over > 0.0:
			_speed += pull.normalized() * minf(over * 30.0, 60.0) * delta
			global_position += pull.normalized() * maxf(over - 1.0, 0.0)
	global_position += _speed * delta
	_spin += Vector2(_speed.x, _speed.z).length() * delta


func _process(_delta: float) -> void:
	var flat := Vector3(_speed.x, 0.0, _speed.z)
	var way := flat.normalized() if flat.length() > 0.2 else -global_basis.z
	_body.global_basis = _body.global_basis.slerp(Basis.looking_at(way, Vector3.UP) * Basis(Vector3.RIGHT, 0.35 * clampf(flat.length() * 0.3, 0.0, 1.0) + 0.1 * sin(_spin * 3.0)), 0.15).orthonormalized()
	_line.visible = not _loose
	if not _loose and is_instance_valid(beast):
		_line.draw(global_position, beast.global_transform * tied, 0.12)
