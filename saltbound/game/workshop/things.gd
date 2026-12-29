extends RefCounted
## Puts the parts of one thing together with its paint, for looking at new art and for drawing the icons.
## The game builds its own scenes in workshop/build. This only has to look the same.

## name: a list of [model, paint, where, turned in degrees, size]
const PARTS := {
	"hook": [["hook_iron", "iron"], ["hook_rope", "rope"]],
	"spear": [["spear_wood", "wood"], ["spear_iron", "iron"], ["spear_rope", "rope"]],
	"hammer": [["hammer_wood", "wood"], ["hammer_iron", "iron"]],
	"glove_right": [["glove_right", "scuffed"], ["sleeve_right", "fabric"]],
	"glove_left": [["glove_left", "scuffed"], ["sleeve_left", "fabric"]],
	"plank": [["adrift_plank", "wood"]],
	"pallet": [["adrift_pallet", "wood"]],
	"rope": [["adrift_rope", "rope"]],
	"bag": [["bag_cloth", "fabric"], ["bag_strap", "scuffed"], ["flag", "cloth", Vector3(0.055, 1.08, -0.06), Vector3(0, -24, 0), 0.42]],
	"floor": [["deck_a", "wood"], ["deck_rope", "rope"], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, -0.4), Vector3(0, 0, 90)], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, 0.4), Vector3(0, 0, 90)]],
	"bitten_1": [["deck_bitten_1", "wood"], ["deck_rope", "rope"], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, -0.4), Vector3(0, 0, 90)], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, 0.4), Vector3(0, 0, 90)]],
	"bitten_2": [["deck_bitten_2", "wood"], ["deck_rope", "rope"], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, -0.4), Vector3(0, 0, 90)], ["barrel_blue", "barrel_blue", Vector3(0, -0.395, 0.4), Vector3(0, 0, 90)]],
	"still": [["still_wood", "wood"], ["still_rope", "rope"], ["still_basin", "scuffed"], ["still_ribs", "scuffed"], ["still_cover", "clear"],
		["bottle", "bottle", Vector3(-0.24, 0.15, 0.055)], ["bottle", "bottle", Vector3(0.0, 0.15, 0.055)], ["bottle", "bottle", Vector3(0.24, 0.15, 0.055)],
		["bottle_cap", "scuffed", Vector3(-0.24, 0.15, 0.055)], ["bottle_cap", "scuffed", Vector3(0.0, 0.15, 0.055)], ["bottle_cap", "scuffed", Vector3(0.24, 0.15, 0.055)],
		["bottle_water", "water", Vector3(-0.24, 0.15, 0.055)], ["bottle_water", "water", Vector3(0.0, 0.15, 0.055)]],
	"net": [["net_wood", "wood"], ["net_rope", "rope"]],
	"guard": [["guard_rope", "rope"], ["tyre", "tyre", Vector3(0, -0.40, 0.175)]],
	"locker": [["crate_wood", "crate_wood", Vector3.ZERO, Vector3(0, 90, 0)]],
	"bunk": [["bunk_wood", "wood"], ["bunk_cloth", "fabric"]],
	"mast": [["mast", "wood"], ["mast_rope", "rope"], ["lantern", "lantern", Vector3(0.5, 1.975, 0.05)]],
	"bottle": [["bottle", "bottle"], ["bottle_cap", "scuffed"], ["bottle_water", "water"]],
	"shark": [["shark", "shark"]],
	"icon_timber": [["icon_timber", "wood"]],
	"icon_plastic": [["crate_yellow", "crate_yellow"], ["bottle", "bottle", Vector3(0.10, 0.0, 0.30), Vector3.ZERO, 1.75], ["bottle_cap", "scuffed", Vector3(0.10, 0.0, 0.30), Vector3.ZERO, 1.75],
		["bottle_water", "water", Vector3(0.10, 0.0, 0.30), Vector3.ZERO, 1.75]],
	"icon_rope": [["rope_coil", "rope"]],
	"icon_scrap": [["icon_scrap", "iron"]],
	"icon_drop": [["icon_drop", "water"], ["icon_drop_shine", "scuffed"]],
	"icon_heart": [["icon_heart", "scuffed"], ["icon_heart_shine", "scuffed"]],
}

## Where a tool sits in the glove, so the hand closes on its grip. workshop/build/people.gd has the same numbers.
const IN_HAND := {
	"hook": Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.085)),
	"spear": Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.10)),
	"hammer": Transform3D(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -0.03)), # face down
}
## The spare rope, looped over the left hand.
const COIL := Transform3D(Vector3(0, -0.62, 0), Vector3(0.62, 0, 0), Vector3(0, 0, 0.62), Vector3(0.0, -0.105, 0.0))


## held: use the paint made for things in your hands.
static func make(b: SceneTree, title: String, held := false) -> Node3D:
	var whole := Node3D.new()
	whole.name = title.to_pascal_case()
	for p: Array in PARTS[title]:
		var m := MeshInstance3D.new()
		m.name = (p[0] as String).to_pascal_case()
		m.mesh = load(("res://workshop/models/%s.obj" if (p[0] as String).begins_with("icon_") else "res://assets/models/%s.obj") % p[0])
		m.material_override = (b.get(&"paint") as Dictionary)[(p[1] as String) + ("_held" if held else "")]
		if p.size() > 2:
			m.position = p[2]
		if p.size() > 3:
			m.rotation_degrees = p[3]
		if p.size() > 4:
			m.scale = Vector3.ONE * (p[4] as float)
		if p[1] in ["clear", "bottle"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		whole.add_child(m)
	return whole
