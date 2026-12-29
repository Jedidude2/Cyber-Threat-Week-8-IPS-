extends RefCounted
## Builds the benches: what they are painted with, their scenes, and the icons of everything they use and make.
## Called by build_scenes.gd, which is "b" here.


## name: [shader, what is special about it]. "_held" is added for the ones that can be in your hands.
static func paint(b: SceneTree) -> void:
	var sheet: Texture2D = b.tex("goods")
	b.special("goods", "bench", {"picture": sheet})
	b.special("goods_held", "bench_held", {"picture": sheet})
	b.special("fish_raw", "bench", {"picture": sheet, "bars": 1.0})
	b.special("fish_grilled", "bench", {"picture": sheet, "bars": 1.0, "done": 1.0})
	b.special("fish_smoked", "bench", {"picture": sheet, "done": 1.0, "ready": Color(0.60, 0.25, 0.07), "shine": 0.4})
	b.special("fish_dried", "bench", {"picture": sheet, "done": 1.0, "ready": Color(0.86, 0.68, 0.42)})
	b.special("crab_raw", "bench", {"picture": sheet, "ready": Color(1.0, 0.30, 0.09), "shine": 0.3})
	b.special("crab_grilled", "bench", {"picture": sheet, "ready": Color(1.0, 0.30, 0.09), "shine": 0.3, "done": 1.0})
	b.special("coals", "bench", {"picture": sheet, "cracks": 1.0, "hatching": 0.0, "shine": 0.0})
	b.special("bar", "bench", {"picture": sheet, "tint": Color(0.66, 0.74, 0.84), "shine": 0.5})
	b.special("clay", "surface", {"picture": b.tex("clay")})
	for scan: String in ["hearth", "pot", "vice", "bench_hammer", "bench_saw", "bench_knife", "board", "barrel_open"]:
		b.special(scan, "surface", {"picture": b.tex(scan), "shine": 0.0 if scan in ["hearth", "board"] else 0.2})
	for scan: String in ["bench_hammer", "bench_knife", "pot"]:
		b.special(scan + "_held", "held", {"picture": b.tex(scan), "shine": 0.2})


## What make_icons.gd should draw: the thing, turn, tilt, roll, how thick the pen is, and how much bigger to make it.
## The thing is a list of [model, paint, where, turned in degrees, size], or a scene.
static func icons() -> Dictionary:
	var bowl := [["bowl", "goods"], ["stew_top", "goods"]]
	return {
		"stone": [[["boulder_c", "boulder_c", Vector3(-0.42, 0.0, 0.10), Vector3(0, 30, 0), 0.92], ["boulder_d", "boulder_d", Vector3(0.52, 0.0, 0.22), Vector3(0, 200, 0), 0.80], ["boulder_a", "boulder_a", Vector3(0.12, 0.0, -0.62), Vector3(0, 80, 0), 0.42]], 10.0, 26.0, 0.0, 4.0],
		"twine": [[["icon_twine", "rope"]], 26.0, 22.0, 0.0, 3.0],
		"palm_leaf": [[["icon_leaf", "palm"]], 20.0, 68.0, 30.0, 2.0],
		"sand": [[["heap_of_sand", "goods"], ["boulder_d", "boulder_d", Vector3(0.075, 0.045, 0.085), Vector3(0, 60, 0), 0.045], ["boulder_c", "boulder_c", Vector3(-0.085, 0.030, 0.080), Vector3(0, 10, 0), 0.035]], 0.0, 26.0, 0.0, 4.0],
		"charcoal": [[["icon_charcoal", "goods"]], 24.0, 24.0, 0.0, 4.0],
		"metal": [[["icon_metal", "bar"]], 32.0, 32.0, 0.0, 4.0],
		"rubber": [[["icon_rubber", "goods"]], 24.0, 26.0, 0.0, 4.0],
		"cloth": [[["icon_cloth", "goods"]], 30.0, 24.0, 0.0, 3.0],
		"glass": [[["icon_glass", "goods"]], 16.0, 8.0, 0.0, 4.0],
		"wires": [[["icon_wires", "goods"]], 20.0, 46.0, 0.0, 4.0],
		"coconut": [[["coconut", "goods", Vector3(-0.045, 0.062, -0.030), Vector3(62, 0, -24)], ["coconut_half", "goods", Vector3(0.052, 0.052, 0.062), Vector3(40, 0, -16)]], 0.0, 26.0, 0.0, 4.0],
		"raw_fish": [[["fillet", "fish_raw"]], 28.0, 58.0, 0.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"grilled_fish": [[["fillet", "fish_grilled"]], 28.0, 58.0, 0.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"smoked_fish": [[["fillet", "fish_smoked"]], 28.0, 58.0, 34.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"dried_fish": [[["fillet", "fish_dried"]], 28.0, 58.0, -80.0, 3.0, Vector3(1.0, 1.0, 1.05)],
		"crab_meat": [[["claw", "crab_raw"]], 12.0, 62.0, 14.0, 4.0],
		"grilled_crab": [[["claw", "crab_grilled"]], 12.0, 62.0, 14.0, 4.0],
		"seaweed": [[["weed", "goods"]], 30.0, 6.0, 26.0, 3.0, Vector3(1.5, 1.0, 1.5)],
		"dried_seaweed": [[["weed_dry", "goods", Vector3(-0.03, 0, 0), Vector3(0, 0, -16)], ["weed_dry", "goods", Vector3(0.05, 0.01, 0.02), Vector3(0, 90, 14)]], 30.0, 6.0, 0.0, 3.0],
		"stew": [bowl, 24.0, 38.0, 0.0, 4.0],
		"bandage": [[["icon_bandage", "goods"], ["icon_heart", "scuffed", Vector3(0.0, -0.063, 0.150), Vector3(-78, 0, 0), 0.055]], 34.0, 26.0, 0.0, 4.0],
		"lift_bag": [[["icon_lift_bag", "goods"]], 30.0, 4.0, 0.0, 4.0],
		"food": [[["icon_food", "fish_grilled"], ["icon_stick", "wood"]], 14.0, 6.0, -38.0, 4.0],
	}
