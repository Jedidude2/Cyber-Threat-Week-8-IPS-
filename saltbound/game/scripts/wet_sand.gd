class_name WetSand
extends StaticBody3D
## The land of an island. Look down at the wet sand by the water and you can dig some up, one handful after another. It
## takes a while with your hands and goes quicker with a spade. The beach never runs out of it.

const BY_HAND := 1.7 ## seconds for one
const WITH_SPADE := 0.55
const LOW := -0.45 ## where it is wet: from this far under the sea
const HIGH := 0.50 ## to this far above it


## The hands that dig. They need a bench to work at, see bench_work.gd.
class Scoop extends Bench:
	var gone := 0.0 # 0 to 1, how far this handful is

	func hands_at(who: Player) -> Array[Transform3D]:
		var side := who.camera.global_basis.x
		var ahead := -who.camera.global_basis.z
		ahead.y = 0.0
		ahead = ahead.normalized()
		var down := 0.5 - 0.5 * cos(gone * TAU)
		var at := global_position + Vector3.UP * lerpf(0.42, 0.03, down) - ahead * lerpf(0.10, 0.22, gone)
		var out: Array[Transform3D] = []
		for s: float in [1.0, -1.0]:
			out.append(reach_to(who, at + side * s * 0.09, (ahead * 0.7 + Vector3.DOWN * lerpf(0.1, 0.8, down) - side * s * 0.25).normalized()))
		return out

	func grips_at(_who: Player) -> Array[StringName]:
		return [&"cradle", &"cradle"]


var _digs: Dictionary[int, float] = {} # person -> how far this one is, 0 to 1
var _scoops: Dictionary[int, Scoop] = {}


func usable(who: Player) -> bool:
	if who.mode != Player.Mode.WALK or who.ship != null or who.carrying != null or who.pitch > -0.55 or not who.use_ray.is_colliding():
		return false
	var at := who.use_ray.get_collision_point()
	var over := at.y - Sea.height_at(at.x, at.z)
	return over > LOW and over < HIGH


func prompt(who: Player) -> String:
	return "Hold %s to dig up sand%s" % [who.controls.button_name(&"interact"), "" if who.hands.has(&"spade") else "   (quicker with a spade)"]


func use(who: Player) -> void:
	if _digs.has(who.number):
		return
	_digs[who.number] = 0.0
	if not _scoops.has(who.number):
		_scoops[who.number] = Scoop.new()
		add_child(_scoops[who.number])
	_scoops[who.number].global_position = who.use_ray.get_collision_point()
	WorldSounds.play_at(&"dig", _scoops[who.number].global_position, -17.0)
	var work := BenchWork.of(who)
	if work and not who.hands.has(&"spade") and not work.has_bar():
		work.begin(_scoops[who.number])


func _physics_process(delta: float) -> void:
	if _digs.is_empty():
		return
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if not _digs.has(who.number):
			continue
		var scoop := _scoops[who.number]
		if who.mode != Player.Mode.WALK or who.global_position.distance_to(scoop.global_position) > 3.0:
			_stop(who)
			continue
		_digs[who.number] += delta / (WITH_SPADE if who.hands.has(&"spade") else BY_HAND)
		scoop.gone = _digs[who.number]
		if _digs[who.number] >= 1.0:
			var full := who.pockets.add(&"sand", 1) > 0
			who.controls.rumble(0.15, 0.05, 0.08)
			if full or not who.controls.held(&"interact") or not usable(who):
				_stop(who)
				if full:
					who.say("You have no room for more sand", 2.5)
			else:
				_digs[who.number] = 0.0
				scoop.global_position = who.use_ray.get_collision_point()
				WorldSounds.play_at(&"dig", scoop.global_position, -17.0)


func _stop(who: Player) -> void:
	_digs.erase(who.number)
	var work := BenchWork.of(who)
	if work and work.bench == _scoops[who.number]:
		work.finish()
