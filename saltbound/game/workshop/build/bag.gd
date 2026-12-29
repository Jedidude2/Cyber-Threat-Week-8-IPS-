extends RefCounted
## Builds the bag screen and everything that belongs to it: the grid of slots, its pages, the lines about what has just
## changed, the sack that dropped goods lie in, and the bandage. Called by build_scenes.gd, which is "b" here.

const Loose := preload("res://workshop/build/loose.gd")
const People := preload("res://workshop/build/people.gd")


static func make(b: SceneTree) -> void:
	b.pack(part("SlotGrid", "slot_grid"), "res://scenes/slot_grid.tscn")
	b.pack(part("BagCard", "bag_card"), "res://scenes/bag_card.tscn")
	var store := page("StorePage", "store_page", ["Mine", "Theirs"])
	b.pack(store, "res://scenes/store_page.tscn")
	screen(b)
	sack(b)


## A Control that nothing can click on. The mouse is held by the game, and the bag has a pointer of its own.
static func part(title: String, script := "", scene := "") -> Control:
	var c: Control = (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate() if scene != "" else Control.new()
	c.name = title
	if script != "":
		c.set_script(load("res://scripts/%s.gd" % script))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A page with these grids, and a card.
static func page(title: String, script: String, grids: Array[String]) -> Control:
	var p := part(title, script)
	for g in grids:
		p.add_child(part(g, "", "slot_grid"))
	p.add_child(part("Card", "", "bag_card"))
	return p


static func screen(b: SceneTree) -> void:
	var s := part("BagScreen", "bag_screen")
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sheet := part("Sheet")
	s.add_child(sheet)
	var pouch := page("Pouch", "pouch_page", ["Goods", "Tools", "Fish"])
	pouch.add_child(part("Fingers"))
	sheet.add_child(pouch)
	var wear := page("Wear", "wear_page", ["Left", "Right", "Choices"])
	wear.add_child(part("Bars", "", "bag_card"))
	wear.add_child(part("Body", "body_view"))
	sheet.add_child(wear)
	sheet.add_child(part("Tabs"))
	var help := Label.new()
	help.name = "Help"
	help.add_theme_font_size_override("font_size", 27)
	help.add_theme_constant_override("outline_size", 9)
	help.clip_text = true
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(help)
	var pointer := part("Pointer")
	pointer.z_index = 2 # over the make page, which is beside this and not in it
	s.add_child(pointer)
	b.pack(s, "res://scenes/bag_screen.tscn")


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var visor := part("Visor", "visor")
	visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(visor)
	hud.move_child(visor, hud.get_node("Sight").get_index()) # under the words
	var news := part("GoodsNews", "goods_news")
	news.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(news)
	var bag: Control = (load("res://scenes/bag_screen.tscn") as PackedScene).instantiate()
	hud.add_child(bag)
	var list := hud.get_node("CraftList")
	hud.move_child(list, -1) # its page lies on the bag


static func on_player(_b: SceneTree, player: Node) -> void:
	var aid := Node.new()
	aid.name = "FirstAid"
	aid.set_script(load("res://scripts/first_aid.gd"))
	player.add_child(aid)


static func in_hands(b: SceneTree, hands: Node3D) -> void:
	hands.add_child(People.node("Bandage", "bandage_tool"))
	var roll := People.node("BandageInHand", "", Vector3(0.0, 0.0, -0.03))
	roll.add_child(People.held(b, "bandage_roll", "fabric", "Roll"))
	hands.get_node("Right").add_child(roll)
	var wrapped := People.node("BandageInHand", "", Vector3.ZERO) # the turns that are round the hand already, see tools/make_wraps.py
	for i: int in [1, 2, 3]:
		var once: MeshInstance3D = People.held(b, "bandage_wrap_%d" % i, "fabric", "Turn%d" % i)
		once.hide()
		wrapped.add_child(once)
	hands.get_node("Left").add_child(wrapped)


static func sack(b: SceneTree) -> void:
	var s := Loose.thing(b, "Sack", "sack", Vector3(0.36, 0.40, 0.36), 0.45)
	s.set("title", "sack")
	s.set("slows", 0.1)
	s.add_child(b.shown("sack_cloth", "fabric", "Cloth"))
	s.add_child(b.shown("sack_rope", "rope", "Cord"))
	var can := CylinderShape3D.new()
	can.radius = 0.17
	can.height = 0.36
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = can
	s.add_child(shape)
	b.pack(s, "res://scenes/loose/sack.tscn")


## Clothes, for make_icons.gd: taken off the body in scenes/body.tscn. How it is turned: 180 is from the front.
static func icons() -> Dictionary:
	return {
		"palm_hat": ["worn:palm_hat", 205.0, 24.0, 0.0, 3.0],
		"cap": ["worn:cap", 218.0, 16.0, 0.0, 3.0],
		"welding_helmet": ["worn:welding_helmet", 212.0, 8.0, 0.0, 3.0],
		"dive_mask": ["worn:dive_mask", 204.0, 12.0, 0.0, 3.0],
		"work_shirt": ["worn:work_shirt", 192.0, 6.0, 0.0, 3.0],
		"wetsuit": ["worn:wetsuit", 192.0, 4.0, 0.0, 3.0],
		"life_jacket": ["worn:life_jacket", 200.0, 8.0, 0.0, 3.0],
		"tyre_vest": ["worn:tyre_vest", 200.0, 8.0, 0.0, 3.0],
		"shark_suit": ["worn:shark_suit", 192.0, 4.0, 0.0, 3.0],
		"shorts": ["worn:shorts", 200.0, 10.0, 0.0, 3.0],
		"work_trousers": ["worn:work_trousers", 196.0, 6.0, 0.0, 3.0],
		"tyre_guards": ["worn:tyre_guards", 204.0, 8.0, 0.0, 3.0],
		"boots": ["worn:boots", 222.0, 18.0, 0.0, 3.0],
		"flippers": ["worn:flippers", 214.0, 46.0, 0.0, 3.0],
		"work_gloves": ["worn:work_gloves", 190.0, 8.0, 0.0, 3.0],
		"mesh_gloves": ["worn:mesh_gloves", 190.0, 8.0, 0.0, 3.0],
		"backpack": ["worn:backpack", 24.0, 10.0, 0.0, 3.0],
	}
