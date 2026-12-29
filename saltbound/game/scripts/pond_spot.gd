class_name PondSpot
extends Area3D
## One of the places at the pond where you can press the button. Its name says which. See pond.gd.


func prompt(who: Player) -> String:
	return (get_parent() as Pond).prompt_at(name, who)


func use(who: Player) -> void:
	(get_parent() as Pond).use_at(name, who)
