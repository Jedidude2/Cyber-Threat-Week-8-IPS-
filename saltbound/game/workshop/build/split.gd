extends RefCounted
## Builds what two players on one screen need: the card that asks who holds what, the marks over your mate, and the part of
## a player that helps the other one up. Called by build_scenes.gd, which is "b" here.

const Screen := preload("res://workshop/build/screen.gd")
const Craft := preload("res://workshop/build/craft.gd")


static func place(_b: SceneTree, world: Node) -> void:
	var seats := Control.new()
	seats.name = "Seats"
	seats.set_script(load("res://scripts/seats.gd"))
	seats.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := Screen.sheet("Shade", Color(0.02, 0.06, 0.08, 0.62)) as ColorRect
	seats.add_child(shade)
	var box := PanelContainer.new()
	box.name = "Box"
	var look: StyleBoxFlat = Craft.slab()
	look.content_margin_left = 34
	look.content_margin_right = 38
	look.content_margin_top = 18
	look.content_margin_bottom = 22
	box.add_theme_stylebox_override("panel", look)
	seats.add_child(box)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.add_theme_constant_override("separation", 6)
	box.add_child(rows)
	var title: Label = Screen.words("CardTitle", "", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
	title.unique_name_in_owner = true
	rows.add_child(title)
	var lines: Label = Screen.words("CardLines", "", 32)
	lines.unique_name_in_owner = true
	rows.add_child(lines)
	Craft.hush(seats)
	world.get_node("Screen").add_child(seats) # last, so that it hears every button before anyone else does
	seats.set("world", world)


static func on_player(_b: SceneTree, player: Node) -> void:
	var mate := Node.new()
	mate.name = "Mate"
	mate.set_script(load("res://scripts/mate.gd"))
	player.add_child(mate)


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var mark := Control.new()
	mark.name = "MateMark"
	mark.set_script(load("res://scripts/mate_mark.gd"))
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = false
	hud.add_child(mark)
	hud.move_child(mark, hud.get_node("Sight").get_index())
