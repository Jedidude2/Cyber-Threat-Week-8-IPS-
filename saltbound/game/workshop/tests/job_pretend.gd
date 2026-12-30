extends Job
## A job that does nothing, for test_jobs.gd.

const READY := true

var cleared := false


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	d.title = "Pretend"
	d.says = "Go there and come back"
	d.where = [40.0 + luck.randf(), 40.0]


func words(_who: Player) -> String:
	return String(step)


func clear_up() -> void:
	cleared = true


func pack() -> Dictionary:
	return {"n": 7}


func unpack(d: Dictionary) -> void:
	set_meta(&"n", int(Saves.number(d, "n", 0, 0, 10)))
