class_name Looks
extends RefCounted
## The colours of a person: skin, hair, shirt, leather. The two players come first, and traders can use any of them or their own.
## "body" is which of the two builds they have, a or b.

const PLAYERS: Array[Dictionary] = [
	{"body": &"a", "skin": Color(0.86, 0.60, 0.44), "hair": Color(0.26, 0.17, 0.11), "shirt": Color(0.30, 0.45, 0.60), "leather": Color(0.62, 0.42, 0.25), "trousers": Color(0.44, 0.40, 0.31)},
	{"body": &"b", "skin": Color(0.56, 0.36, 0.25), "hair": Color(0.10, 0.08, 0.08), "shirt": Color(0.78, 0.42, 0.20), "leather": Color(0.36, 0.34, 0.35), "trousers": Color(0.27, 0.33, 0.38)},
]


## Gives everything in here its own copy of its paint, in this person's colours.
static func colour(what: Node, look: Dictionary) -> void:
	var own := {}
	for m: MeshInstance3D in what.find_children("*", "MeshInstance3D", true, false):
		var paint := m.material_override as ShaderMaterial
		if paint == null or not paint.shader.resource_path.contains("people"):
			continue
		if not own.has(paint):
			var copy := paint.duplicate() as ShaderMaterial
			copy.set_shader_parameter(&"skin", look.skin)
			var what_cloth: String = paint.get_meta(&"from", paint.resource_path.get_file()) # a copy has no file of its own
			copy.set_meta(&"from", what_cloth)
			copy.set_shader_parameter(&"cloth", look.hair if what_cloth.contains("hair") else (look.trousers if what_cloth.contains("legs") else look.shirt))
			copy.set_shader_parameter(&"leather", look.leather)
			own[paint] = copy
		m.material_override = own[paint]
