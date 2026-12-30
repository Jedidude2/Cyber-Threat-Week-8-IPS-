class_name TiedBuoy
extends Node3D
## A small buoy with something tied to it, for what didn't fit on the first trip. With "what" set it shows the thing as well, which
## nobody can take yet.

var what := &"" ## a scene in scenes/loose
var called := ""

var _shown: Node3D = null


func _ready() -> void:
	if called == "": # the thing itself is here now, and this would only be in the way
		($Buoy/Use as Area3D).collision_layer = 0


func _process(_delta: float) -> void:
	if _shown == null and what != &"" and is_inside_tree():
		var thing := (load("res://scenes/loose/%s.tscn" % what) as PackedScene).instantiate()
		_shown = Node3D.new()
		for n in thing.get_children(): # only its looks. The thing itself comes with the second trip
			if n is MeshInstance3D:
				thing.remove_child(n)
				n.owner = null
				_shown.add_child(n)
		thing.free()
		_shown.position = Vector3(1.3, 0.05, 0.0)
		$Buoy.add_child(_shown)


func prompt(_who: Player) -> String:
	return "The %s. Too much for one trip, take in what you have first" % called if called != "" else ""


func use(who: Player) -> void:
	who.sounds.play("cant", -19.0)
