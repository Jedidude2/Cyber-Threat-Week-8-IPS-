class_name WreckLights
extends Node3D
## The lamps along the cable light the ship by themselves, because that light is painted on. People, their hands and what they
## carry need real light, and there are only a few of those to go round. These stand in for the lit lamps nearest to each person.

const BRIGHT := 1.5
const REACH := 8.0
const EVERY := 0.2

var _at: Array[int] = [-1, -1, -1, -1] # which lamp each one stands in for
var _until := 0.0

@onready var wreck := Wreck.of(self)


func _process(delta: float) -> void:
	_until -= delta
	if _until <= 0.0:
		_until = EVERY
		_choose()
	for i in get_child_count():
		var l := get_child(i) as OmniLight3D
		l.light_energy = move_toward(l.light_energy, BRIGHT if _at[i] >= 0 else 0.0, delta * 5.0)
		l.visible = l.light_energy > 0.0


func _choose() -> void:
	var want: Array[int] = []
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var here := to_local(p.camera.global_position)
		if here.length() > 80.0:
			continue
		var near: Array[Vector2] = [] # how far, and which
		for i in wreck.lamps.size():
			var l := wreck.lamps[i]
			var far := here.distance_to(Vector3(l.x, l.y, l.z))
			if far < REACH and l.w <= wreck.power:
				near.append(Vector2(far, i))
		near.sort()
		for n in near.slice(0, 2):
			if not want.has(int(n.y)):
				want.append(int(n.y))
	for i in _at.size():
		if want.has(_at[i]):
			want.erase(_at[i])
		else:
			_at[i] = -1
	for i in _at.size():
		if want.is_empty():
			break
		if _at[i] < 0:
			_at[i] = want.pop_front()
			var l := wreck.lamps[_at[i]]
			var light := get_child(i) as OmniLight3D
			light.position = Vector3(l.x, l.y, l.z)
			light.light_energy = 0.0
