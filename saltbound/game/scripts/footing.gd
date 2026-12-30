class_name Footing
extends RefCounted
## What somebody is standing on, for the sound of their steps.
##
## Anything solid can say it itself, on its shape, its body or whatever holds it:   body.set_meta(&"ground", &"roof")
## The words are those of PlayerSounds.STEP. The shapes of Container Town are told apart by their size and by the part of
## town they belong to, and the places out at sea by their name.

const LAYERS := 1 | 2 ## the world, and ships
const LONG := 6.0 ## metres. A box longer than this in the town is a container, or a floor in one
const SITES: Dictionary[StringName, StringName] = {
	&"light": &"stone", &"arch": &"stone", &"plane": &"metal", &"pump": &"metal", &"buoy": &"metal", &"skiff": &"wood", &"container": &"roof", &"ribs": &"wood",
}


## One of those words, or nothing at all if it is only land.
static func under(who: Player) -> StringName:
	var from := who.global_position + Vector3.UP * 0.3
	var hit := who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN, LAYERS, [who.get_rid()]))
	if hit.is_empty():
		return &""
	var body := hit.collider as CollisionObject3D
	if body == null or body.collision_layer & Player.GROUND:
		return &""
	var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	var n: Node = shape if shape else body
	for i in 7:
		if n == null:
			break
		if n.has_meta(&"ground"):
			return StringName(str(n.get_meta(&"ground")))
		if n.has_meta(&"site"):
			return SITES.get(StringName(str(n.get_meta(&"site"))), &"metal")
		if n is TownPlace:
			return _in_town(body.get_parent().name, shape)
		n = n.get_parent()
	return &"wood" if body is AnimatableBody3D else &"" # what moves and carries you is a boat


## The pontoons are planks, a container rings under you and has a plywood floor, and the rest of it is a steel ship.
static func _in_town(part: String, shape: CollisionShape3D) -> StringName:
	if part == "Market":
		return &"wood"
	var box := shape.shape as BoxShape3D if shape else null
	if box and maxf(box.size.x, box.size.z) > LONG and part != "Bridge" and part != "Hull":
		if part == "Garden" and box.size.y < 1.5:
			return &"grass"
		if box.size.y < 0.07: # the floor of a home
			return &"wood"
		if box.size.y < 0.1 or box.size.y > 2.0: # its roof, or a whole container
			return &"roof"
	return &"metal"
