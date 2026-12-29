class_name Door
extends Node3D
## A door in a doorway. It swings away from whoever opens it, and it is only in the way while it is shut.

const WIDE := 0.90
const TIME := 0.45 ## seconds to swing
const OPEN := 1.75 ## how far it swings, in radians

var open := false

var _frame: Frame
var _part: Frame.Part
var _leaf := Node3D.new()
var _block: CollisionShape3D
var _now := 0.0 # how far it has swung, -1 to 1
var _way := 1.0


func start(frame: Frame, part: Frame.Part) -> void:
	_frame = frame
	_part = part
	_leaf.position = Vector3(-WIDE * 0.5, 0.0, 0.0) # the hinges
	add_child(_leaf)
	for one: Array in Crowd.looks_of(&"door_tin" if part.kind == &"doorway_tin" else &"door")[0]:
		var m := MeshInstance3D.new()
		m.mesh = one[0]
		m.material_override = one[1]
		m.transform = one[2]
		_leaf.add_child(m)
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE + 0.04, 2.02, 0.07)
	_block = frame.solid(box, transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.03, 0)))
	var use_it := UseSpot.new()
	use_it.of = self
	use_it.collision_layer = 8
	use_it.collision_mask = 0
	use_it.monitoring = false
	var shape := CollisionShape3D.new()
	var feel := BoxShape3D.new()
	feel.size = Vector3(WIDE, 2.0, 0.16)
	shape.shape = feel
	shape.position = Vector3(WIDE * 0.5, 1.02, 0.0)
	use_it.add_child(shape)
	_leaf.add_child(use_it)
	set_process(false)


func stop() -> void:
	_block.queue_free()


## Is this solid shape the door itself?
func is_block(shape: Node) -> bool:
	return shape == _block


func prompt(_who: Player) -> String:
	return "Shut the door" if open else "Open the door"


func use(who: Player) -> void:
	if not open:
		_way = 1.0 if to_local(who.global_position).z > 0.0 else -1.0
	elif _someone_in_the_way():
		who.say("Someone is standing in the doorway" if to_local(who.global_position).length() > 0.75 else "Step out of the doorway first", 2.0)
		who.sounds.play("cant", -19.0)
		return
	swing(not open)
	who.hands.swing()
	who.controls.rumble(0.15, 0.2, 0.08)


## Opens or shuts it. at_once: without anyone seeing it move.
func swing(to_open: bool, at_once := false) -> void:
	open = to_open
	_block.set_deferred(&"disabled", open)
	if at_once:
		_now = _way if open else 0.0
		_leaf.rotation.y = _now * OPEN
	else:
		WorldSounds.play_at(&"metal_door" if _part.kind == &"doorway_tin" else &"gate", global_position + Vector3.UP, -9.0, 1.0 if open else 0.92)
		set_process(true)
		_frame.deck.changed.emit()


func _someone_in_the_way() -> bool:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var at := to_local(who.global_position)
		if absf(at.x) < WIDE * 0.5 + 0.25 and absf(at.z) < 0.38 and at.y > -1.0 and at.y < 2.0:
			return true
	return false


func _process(delta: float) -> void:
	var to := _way if open else 0.0
	_now = move_toward(_now, to, delta / TIME)
	var eased := signf(_now) * smoothstep(0.0, 1.0, absf(_now))
	_leaf.rotation.y = eased * OPEN
	if _now == to:
		set_process(false)
		if not open:
			WorldSounds.play_at(&"build", global_position + Vector3.UP, -22.0, 0.8)
			_frame.jolt(_part)
