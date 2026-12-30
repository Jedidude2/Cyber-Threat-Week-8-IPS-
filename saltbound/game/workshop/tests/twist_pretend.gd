extends Twist
## A twist that only listens, for test_jobs.gd.

const READY := true

var heard: Array[String] = []


func begin() -> void:
	job.arrived.connect(func() -> void: heard.append("arrived"))
	job.got.connect(func() -> void: heard.append("got"))


func mark(at: Vector3) -> Vector3:
	return at + Vector3(100, 0, 0)


func words(line: String, _who: Player) -> String:
	return line + "!"
