class_name BandageTool
extends HandTool
## The roll of bandage in your right hand, going round and round your left one. first_aid.gd says when.


@onready var _turns: Array[Node] = $"../Left/BandageInHand".get_children()


func _process(_delta: float) -> void:
	var gone := 1.0 - player.first_aid.busy / FirstAid.WRAP
	for i in _turns.size():
		(_turns[i] as Node3D).visible = gone > 0.20 + 0.26 * i


func in_water() -> bool:
	return true


func pose() -> Array[Transform3D]:
	var aid := player.first_aid
	var gone := 1.0 - aid.busy / FirstAid.WRAP
	var round_it := gone * TAU * 2.5
	var pull := smoothstep(0.86, 0.97, gone) # the last bit is pulled tight
	var middle := Vector3(-0.045, -0.185, -0.42)
	var at := middle + Vector3(0.030 + sin(round_it) * 0.055 + pull * 0.16, cos(round_it) * 0.055 + 0.02 + pull * 0.05, sin(round_it) * 0.02)
	return [Hands.at(at + Vector3(0.05, 0.0, 0.02), Vector3(18, 48 - sin(round_it) * 14, -20 + cos(round_it) * 22)), Hands.at(middle + Vector3(-0.02, -0.01, 0.0), Vector3(14, -50, 60 + sin(round_it) * 5))]


func grips() -> Array[StringName]:
	return [&"pinch", &"rest"]
