extends RefCounted
## Builds the list of things to make, and the panel you see while you build. Called by build_scenes.gd, which is "b" here.

const Screen := preload("res://workshop/build/screen.gd")
const INK := Color(0.04, 0.05, 0.07)
const LINE := Vector2(760, 92)


static func make(b: SceneTree) -> void:
	line(b)
	list(b)


## The slanted dark box with an ink edge that everything here sits in.
static func slab() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.16, 0.19, 0.93)
	box.border_color = INK
	box.set_border_width_all(4)
	box.skew = Vector2(0.06, 0.0)
	box.content_margin_left = 16
	box.content_margin_right = 22
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


static func line(b: SceneTree) -> void:
	var l := Control.new()
	l.name = "CraftLine"
	l.set_script(load("res://scripts/craft_line.gd"))
	l.custom_minimum_size = LINE
	var box := PanelContainer.new()
	box.name = "Box"
	box.add_theme_stylebox_override("panel", slab())
	box.size = LINE
	l.add_child(box)
	var inside := Screen.row("Inside", 16)
	box.add_child(inside)
	inside.add_child(unique(Screen.picture("Picture", Screen.icon("floor"), 74)))
	inside.add_child(two_rows(32, 24, 38, 28))
	hush(l)
	b.pack(l, "res://scenes/craft_line.tscn")


## Name and cost on top, a few words below.
static func two_rows(big: int, small: int, picture: float, numbers: int) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", -4)
	var top := Screen.row("Top", 18)
	var title := unique(Screen.words("Title", "Floor piece", big)) as Label
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var note := unique(Screen.words("Note", "", small)) as Label
	note.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
	top.add_child(note)
	var cost := unique(Screen.row("Cost", 20))
	cost.set_script(load("res://scripts/cost_row.gd"))
	cost.set("picture_size", picture)
	cost.set("letters", numbers)
	top.add_child(cost)
	rows.add_child(top)
	var says := unique(Screen.words("Says", "Makes the raft bigger", small)) as Label
	says.clip_text = true
	rows.add_child(says)
	return rows


static func list(b: SceneTree) -> void:
	var c := Control.new()
	c.name = "CraftList"
	c.set_script(load("res://scripts/craft_list.gd"))
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var home := Control.new()
	home.name = "List"
	c.add_child(home)
	var title := Screen.words("Title", "Make", 52)
	title.add_theme_font_override("font", load("res://assets/fonts/marker.woff2"))
	title.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
	title.add_theme_constant_override("outline_size", 16)
	title.position = Vector2(50, 126) # under the line that says what to do next
	home.add_child(title)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.position = Vector2(44, 200)
	lines.size = Vector2(LINE.x, 0)
	lines.add_theme_constant_override("separation", 5)
	home.add_child(lines)
	var help := Screen.words("Help", "", 30)
	help.position = Vector2(54, 882)
	home.add_child(help)
	c.add_child(panel())
	var ring := unique(Control.new()) # fills up round the dot while you hold the button to take something apart
	ring.name = "Ring"
	ring.set_script(load("res://scripts/sight.gd"))
	ring.set_anchors_preset(Control.PRESET_CENTER)
	c.add_child(ring)
	hush(c)
	b.pack(c, "res://scenes/craft_list.tscn")


static func panel() -> Control:
	var p := Control.new()
	p.name = "Panel"
	p.set_script(load("res://scripts/build_panel.gd"))
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var box := PanelContainer.new()
	box.name = "Box"
	box.add_theme_stylebox_override("panel", slab())
	box.position = Vector2(-390, -150)
	box.size = Vector2(780, 112)
	p.add_child(box)
	var inside := Screen.row("Inside", 18)
	box.add_child(inside)
	inside.add_child(unique(Screen.picture("Picture", Screen.icon("floor"), 92)))
	inside.add_child(two_rows(38, 27, 42, 32))
	var buttons := unique(Screen.words("Buttons", "", 28)) as Label
	buttons.position = Vector2(-640, -196)
	buttons.size = Vector2(1280, 40)
	buttons.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(buttons)
	return p


static func unique(c: Control) -> Control:
	c.unique_name_in_owner = true
	return c


## Nothing here is for the mouse, so it must never swallow a click.
static func hush(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in c.get_children():
		if n is Control:
			hush(n as Control)
