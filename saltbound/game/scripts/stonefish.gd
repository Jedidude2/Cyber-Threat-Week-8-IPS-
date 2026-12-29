class_name Stonefish
extends Node3D
## A reef stonefish. It looks like a stone, does nothing at all, and has thirteen needles in its back. Don't stand on it.
## Boots stop the needles. If you look closely, the stone has an eye and a mouth.

signal stood_on(who: Player)

const WIDE := 0.36
const RESTS := 20.0

@export var shallow := 0.0 ## on the sandbar: it lies where the water is this deep, on the way in from where it was put

var kind := &"stonefish"

var _rest := 0.0
var _placed := false
var _hop := 0.0

@onready var _body: MeshInstance3D = $Body


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"reef_dangers")


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	var close := Geometry3D.get_closest_points_between_segments(from, to, global_position, global_position + Vector3.UP * 0.12)
	return close[0].distance_to(close[1]) < radius + 0.10


func hurt(who: Player) -> void:
	who.struck.emit(self)
	_hop = 1.0


func startle() -> void:
	_hop = 0.6


## Sits down on the ground under it, tilted the way the ground is.
func _settle() -> void:
	_placed = true
	if shallow > 0.0:
		global_position = Dangers.up_the_beach(self, global_position, shallow)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, global_position - Vector3.UP * 2.5, 1 | 16))
	if hit.is_empty():
		return
	var up: Vector3 = hit.normal
	var ahead := global_basis.z.slide(up).normalized()
	global_transform = Transform3D(Basis(up.cross(ahead), up, ahead).orthonormalized(), (hit.position as Vector3) + up * 0.035)


func _physics_process(delta: float) -> void:
	if not _placed:
		_settle()
	_rest = maxf(_rest - delta, 0.0)
	_hop = move_toward(_hop, 0.0, delta * 2.0)
	_body.position.y = 0.05 * sin(_hop * PI)
	_body.set_instance_shader_parameter(&"motion", Vector4(_hop * 9.0, _hop, 0.0, _hop * 0.3))
	if _rest > 0.0:
		return
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var off := p.global_position - global_position
		if Vector2(off.x, off.z).length() > WIDE or off.y > 0.30 or off.y < -0.35 or p.needs.health <= 0.0:
			continue
		_rest = RESTS
		_hop = 1.0
		stood_on.emit(p)
		if p.outfit.wears(&"boots"):
			Feel.play(p, &"tap")
			var all := Dangers.of(self)
			if all:
				all.tell(p, &"stonefish_boots", "That was no stone. Your boots took the needles of a stonefish.")
		else:
			Dangers.sting(p, kind)
		return
