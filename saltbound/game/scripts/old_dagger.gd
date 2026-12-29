class_name OldDagger
extends TreasureItem
## The dagger from Gull rocks. The first time you hold it you draw it out of its scabbard, and after that you have one in each hand.

const SHEATHED := Vector3(0.0, 0.0, -0.145) ## where the scabbard sits when the blade is all the way in
const BESIDE := Vector3(0.062, 0.0, -0.095) ## and when the two lie side by side

@onready var _scabbard := $Look/Scabbard as Node3D


func _ready() -> void:
	super()
	_scabbard.transform = Transform3D(Basis.IDENTITY, BESIDE)


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed)
	if _scabbard:
		_scabbard.transform = Transform3D(Basis.IDENTITY, BESIDE)


## Where the empty scabbard is, measured from your eyes.
func _left_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(58, 24, 14) * PI / 180.0), Vector3(-0.20, -0.20, -0.46))


func _follow() -> void:
	super()
	if not is_instance_valid(holder) or not is_node_ready():
		return
	var eyes := holder.camera.global_transform
	var out := 1.0
	if _look > 0.0 and _long > AGAIN: # it comes out in one long pull
		out = smoothstep(0.22, 0.52, 1.0 - _look / _long)
	var home := (_scabbard.get_parent() as Node3D).global_transform
	var on := home * Transform3D(Basis.IDENTITY, SHEATHED)
	var pulled := home * Transform3D(Basis.IDENTITY, SHEATHED + Vector3(0, 0, -0.26 * clampf(out * 2.0, 0.0, 1.0)))
	var away := eyes * _left_at() * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.02))
	_scabbard.global_transform = _between(pulled if out < 0.5 else pulled, away, smoothstep(0.5, 1.0, out)) if out > 0.0 else on


func pose() -> Array[Transform3D]:
	var right := held_at() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.135))
	var left := _left_at()
	if _look > 0.0 and _long > AGAIN:
		var out := smoothstep(0.22, 0.52, 1.0 - _look / _long)
		var near := held_at() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.10 - 0.26 * clampf(out * 2.0, 0.0, 1.0)))
		left = _between(near, left, smoothstep(0.5, 1.0, out))
	return [right, left]


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]
