class_name Bait
extends Node3D
## A fish that somebody has thrown to a shark. It flies, splashes and sinks slowly, and the nearest shark comes for it.

const LASTS := 60.0
const SINKS := 0.38

var by: Player = null
var food := 1.0 ## 1 is a good meal
var speed := Vector3.ZERO

var _age := 0.0
var _wet := false
var _spin := 0.0


## Takes a fish off your string, or a piece of raw fish out of your pockets, and throws it where you look.
static func throw(who: Player) -> Bait:
	var kind := &"trevally"
	var kilos := 1.0
	if not who.pockets.fish.is_empty():
		var f := who.pockets.take_fish()
		kind = StringName(f.get("kind", kind))
		kilos = float(f.get("kilos", 1.0))
	elif who.pockets.pay({&"raw_fish": 1}):
		kind = &"" # a piece of one
	else:
		return null
	var b := Bait.new()
	b.name = "Bait"
	b.by = who
	b.food = clampf(0.7 + kilos * 0.12, 0.8, 1.5)
	var path := "res://scenes/catch/fish_%s.tscn" % kind
	if kind == &"" or not ResourceLoader.exists(path):
		path = "res://scenes/catch/fish_trevally.tscn"
	var shown := (load(path) as PackedScene).instantiate() as Node3D
	var body := shown.get_node_or_null("Body") as MeshInstance3D
	if body:
		body.set_instance_shader_parameter(&"dials", Vector4(0.4, 0.3, 1.0, 0.0))
		var long := body.mesh.get_aabb().size.z
		shown.scale = Vector3.ONE * clampf(0.42 / maxf(long, 0.05), 0.35, 1.6)
	b.add_child(shown)
	var ahead := -who.camera.global_basis.z
	b.speed = ahead * 7.5 + Vector3.UP * 2.2 + who.velocity * 0.6
	who.get_tree().current_scene.add_child(b)
	b.global_position = who.camera.global_position + ahead * 0.7 - Vector3.UP * 0.15
	b.rotation.y = randf() * TAU
	who.shake(0.1)
	WorldSounds.play_at(&"throw", b.global_position, -10.0)
	return b


func _enter_tree() -> void:
	add_to_group(&"bait")


func _physics_process(delta: float) -> void:
	_age += delta
	var top := Sea.height_at(global_position.x, global_position.z)
	var in_water := global_position.y < top
	if in_water and not _wet:
		_wet = true
		Bits.splash(self, Vector3(global_position.x, top, global_position.z), 0.6)
		WorldSounds.play_at(&"splash", global_position, -10.0)
		Wits.cloud(self, global_position, true, 0.35)
		for s: Node in get_tree().get_nodes_in_group(&"sharks"):
			s.call(&"smell", global_position, 0.5)
	if in_water:
		speed = speed.lerp(Vector3(0, -SINKS, 0), 1.0 - exp(-2.6 * delta))
		_spin = lerpf(_spin, 0.6, delta)
	else:
		speed.y -= 9.8 * delta
		_spin = 7.0
	var step := speed * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.1, 1 | 2 | 16))
	if hit.is_empty():
		global_position += step
		rotate_y(_spin * 0.3 * delta)
		rotate_object_local(Vector3.BACK, _spin * delta)
	else:
		speed = Vector3.ZERO
	if _age > LASTS:
		queue_free()


## Gone in one gulp.
func eaten() -> void:
	remove_from_group(&"bait")
	Wits.cloud(self, global_position, true, 0.6)
	Wits.cloud(self, global_position, false, 0.6)
	WorldSounds.play_at(&"bite_snap", global_position, -5.0)
	queue_free()


## The nearest fish that is to be had for nothing: one that was thrown, or a dead one that came off somebody's string.
static func nearest(node: Node3D, far: float) -> Node3D:
	var best: Node3D = null
	for b: Bait in node.get_tree().get_nodes_in_group(&"bait"):
		var d := b.global_position.distance_to(node.global_position)
		if b._wet and d < far:
			far = d
			best = b
	for f: Node in node.get_tree().get_nodes_in_group(&"hunted"):
		if f is WildFish and (f as WildFish).is_dead() and (f as WildFish).lives_at == &"dropped" and not (f as WildFish).is_on():
			var d := (f as WildFish).global_position.distance_to(node.global_position)
			if d < far:
				far = d
				best = f
	return best


## A shark swallows it. Gives back whose fish it was, or null, and how good a meal, where 1 is a good one.
static func swallow(what: Node3D, eater: Node3D) -> Array:
	if what is Bait:
		var from := (what as Bait).by if is_instance_valid((what as Bait).by) else null
		(what as Bait).eaten()
		return [from, (what as Bait).food]
	var giver: Player = null
	var far := 40.0
	for p: Player in what.get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(what.global_position) < far:
			far = p.global_position.distance_to(what.global_position)
			giver = p
	WorldSounds.play_at(&"bite_snap", what.global_position, -5.0)
	(what as WildFish).taken(eater)
	return [giver, clampf(0.7 + (what as WildFish).kilos * 0.12, 0.8, 1.5)]
