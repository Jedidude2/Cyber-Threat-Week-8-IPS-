class_name LostGood
extends Cargo
## Something to bring up for a salvage job, light enough to carry: the bright box out of the plane, or the crate that floats.
## It can be strapped down, and then nobody gets it off its place until the straps are undone. See job_salvage.gd.

var tied := false


static func tie(it: LostGood, on: bool) -> void:
	it.tied = on
	it.freeze = on
	it.sleeping = false


func usable(who: Player) -> bool:
	return not tied and super(who)


func let_go(at: Transform3D, speed: Vector3) -> void:
	super(at, speed)
	if tied:
		freeze = true


func _physics_process(delta: float) -> void:
	if not tied:
		super(delta)


func pack() -> Dictionary:
	return super().merged({"tied": tied})


func unpack(d: Dictionary) -> void:
	super(d)
	tied = Saves.yes(d, "tied")
