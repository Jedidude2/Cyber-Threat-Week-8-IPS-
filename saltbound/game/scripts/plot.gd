class_name Plot
extends Ship
## A building on land. It is a ship that never moves, so floors, walls, and everything that can stand on a raft work here too.


func _ready() -> void:
	sync_to_physics = false
	deck.on_land = true
	deck.rooted = []
	deck.start(self)


## Everything below is what a ship does because it floats. A building does none of it.

func _physics_process(_delta: float) -> void:
	pass


func carry(point: Vector3) -> Vector3:
	return point


func slide(_point: Vector3) -> Vector3:
	return Vector3.ZERO


func velocity_at(_point: Vector3) -> Vector3:
	return Vector3.ZERO


func deck_changed() -> void:
	pass


func push(_at: Vector3, _force: Vector3) -> void:
	pass


func twist(_how_hard: float) -> void:
	pass


func keel(_along: Vector3, _how_hard: float) -> void:
	pass


func set_free() -> void:
	pass


func add_weight(_point: Vector3, _kilos: float) -> void:
	pass


func thump(_point: Vector3, _speed: float) -> void:
	pass


func smooth_yaw() -> float:
	return global_rotation.y
