class_name SalvageMotor
extends Heavy
## An outboard motor that went down with its boat. Nobody can carry it: it takes lift bags to get it up and a raft to take it
## to the dock. See job_salvage.gd.

var wanted_by := 0 ## the number of the note it belongs to, see Jobs.offers


func can_open() -> bool:
	return false


func pack() -> Dictionary:
	return super().merged({"wanted_by": wanted_by})


func unpack(d: Dictionary) -> void:
	super(d)
	wanted_by = int(Saves.number(d, "wanted_by", 0, 0, 1e9))
