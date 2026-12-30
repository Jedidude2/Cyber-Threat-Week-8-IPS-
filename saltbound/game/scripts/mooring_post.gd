class_name MooringPost
extends StaticBody3D
## A bollard on the quay, or the cleat on your raft: something to tie the raft up with. See mooring.gd.

@export var mooring: Mooring


func usable(who: Player) -> bool:
	return mooring.usable(who)


func prompt(who: Player) -> String:
	return mooring.prompt(who)


func use(who: Player) -> void:
	mooring.start(who, self)
