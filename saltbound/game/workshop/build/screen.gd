extends RefCounted
## Builds the look of buttons and words, what a player sees over the picture, and the menu. Called by build_scenes.gd, which is "b" here.

const INK := Color(0.04, 0.05, 0.07)


static func make(b: SceneTree) -> void:
	theme(b)
	hud(b)
	menu(b)


static func theme(b: SceneTree) -> void:
	var t := Theme.new()
	var label: Font = load("res://assets/fonts/label.woff2")
	t.default_font = label
	t.default_font_size = 30
	var ink := Color(0.04, 0.05, 0.07)
	var paper := Color(0.95, 0.93, 0.86)
	var gold := Color(0.98, 0.72, 0.26)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": Color(0.10, 0.20, 0.23, 0.92), "hover": Color(0.16, 0.31, 0.34, 0.95), "pressed": gold, "focus": Color(0, 0, 0, 0)}[state]
		box.border_color = gold if state == "focus" else ink
		box.set_border_width_all(4)
		box.skew = Vector2(0.06, 0.0)
		box.set_content_margin_all(12)
		box.content_margin_left = 26
		box.content_margin_right = 26
		if state == "focus":
			box.set_expand_margin_all(4)
			box.draw_center = false
		t.set_stylebox(state, "Button", box)
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(state, "Button", paper)
	t.set_color("font_pressed_color", "Button", ink)
	t.set_color("font_color", "Label", paper)
	t.set_color("font_outline_color", "Label", ink)
	t.set_constant("outline_size", "Label", 10)
	var track := StyleBoxFlat.new()
	track.bg_color = ink
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	t.set_stylebox("slider", "HSlider", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(0.30, 0.58, 0.58)
	t.set_stylebox("grabber_area", "HSlider", fill)
	var fill_on := track.duplicate() as StyleBoxFlat
	fill_on.bg_color = gold
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_on)
	b.keep(t, "res://assets/theme.tres")


static func words(title: String, text: String, size: int) -> Label:
	var l := Label.new()
	l.name = title
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


static func hud(b: SceneTree) -> void:
	var h := Control.new()
	h.name = "Hud"
	h.set_script(load("res://scripts/hud.gd"))
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair: Array in [["Under", Color(0.01, 0.10, 0.13, 0.75)], ["Hurt", Color(0.55, 0.05, 0.03, 0.9)]]:
		var tint := sheet(pair[0], Color.WHITE)
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/under.gdshader")
		paint.set_shader_parameter("colour", pair[1])
		tint.material = paint
		tint.visible = false
		h.add_child(tint)
	var sight := Control.new()
	sight.name = "Sight"
	sight.set_script(load("res://scripts/sight.gd"))
	sight.set_anchors_preset(Control.PRESET_CENTER)
	sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sight)
	pin(h, words("Use", "", 34), Control.PRESET_CENTER, Rect2(-500, 46, 1000, 50), HORIZONTAL_ALIGNMENT_CENTER)
	h.get_node("Use").hide()
	pin(h, words("Hints", "", 28), Control.PRESET_BOTTOM_LEFT, Rect2(44, -534, 560, 330))
	(h.get_node("Hints") as Label).vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pin(h, words("Message", "", 40), Control.PRESET_CENTER_TOP, Rect2(-700, 150, 1400, 60), HORIZONTAL_ALIGNMENT_CENTER)
	(h.get_node("Message") as Label).modulate.a = 0.0

	var goal := row("Goal", 14)
	pin(h, goal, Control.PRESET_TOP_LEFT, Rect2(44, 36, 900, 56))
	var tick := Control.new()
	tick.name = "Tick"
	tick.set_script(load("res://scripts/tick_box.gd"))
	tick.custom_minimum_size = Vector2(38, 44)
	goal.add_child(tick)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.add_theme_constant_override("separation", 0)
	lines.add_child(words("Words", "", 34))
	lines.add_child(words("How", "", 29))
	goal.add_child(lines)

	var meters := VBoxContainer.new()
	meters.name = "Meters"
	meters.add_theme_constant_override("separation", 10)
	pin(h, meters, Control.PRESET_BOTTOM_LEFT, Rect2(44, -186, 320, 154))
	for m: Array in [["Health", "health", Color(0.86, 0.30, 0.22)], ["Water", "water", Color(0.22, 0.68, 0.86)], ["Food", "food", Color(0.90, 0.60, 0.20)]]:
		var bar := Control.new()
		bar.name = m[0]
		bar.set_script(load("res://scripts/meter.gd"))
		bar.set("picture", icon(m[1]))
		bar.set("colour", m[2])
		bar.custom_minimum_size = Vector2(320, 44)
		meters.add_child(bar)

	var goods := row("Goods", 26)
	goods.alignment = BoxContainer.ALIGNMENT_END
	pin(h, goods, Control.PRESET_TOP_RIGHT, Rect2(-804, 34, 760, 64)) # the right hand is at the bottom
	for kind: StringName in Catalogue.GOODS:
		if Catalogue.sort_of(kind) == &"wear":
			continue
		var one := row(String(kind).to_pascal_case(), 8)
		one.add_child(picture("Picture", icon(kind), 54))
		one.add_child(words("Mine", "0", 36))
		one.add_child(words("Stored", "", 26))
		(one.get_node("Stored") as Label).modulate = Color(1, 1, 1, 0.75)
		goods.add_child(one)

	var tools := row("Tools", 12)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	pin(h, tools, Control.PRESET_CENTER_BOTTOM, Rect2(-300, -116, 600, 80))
	for tool: String in Hands.ORDER:
		var slot := PanelContainer.new()
		slot.name = tool.to_pascal_case()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.10, 0.20, 0.23, 0.80)
		box.border_color = INK
		box.set_border_width_all(4)
		box.set_content_margin_all(8)
		slot.add_theme_stylebox_override("panel", box)
		slot.add_child(picture("Picture", icon(tool), 60))
		tools.add_child(slot)

	var pops := VBoxContainer.new()
	pops.name = "Pops"
	pops.add_theme_constant_override("separation", 4)
	pops.alignment = BoxContainer.ALIGNMENT_END
	pin(h, pops, Control.PRESET_CENTER, Rect2(130, -330, 500, 300))
	var marks := Control.new()
	marks.name = "BagMarks"
	marks.set_script(load("res://scripts/bag_marks.gd"))
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(marks)
	h.move_child(marks, sight.get_index())
	h.add_child((load("res://scenes/craft_list.tscn") as PackedScene).instantiate())
	b.ask(&"on_screen", [b, h])
	var fade := sheet("Fade", INK)
	fade.modulate.a = 0.0
	h.add_child(fade)
	b.pack(h, "res://scenes/hud.tscn")


static func icon(title: String) -> Texture2D:
	return Catalogue.icon(title)


static func sheet(title: String, colour: Color) -> ColorRect:
	var c := ColorRect.new()
	c.name = title
	c.color = colour
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func row(title: String, gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.name = title
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func picture(title: String, what: Texture2D, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.name = title
	t.texture = what
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(size, size)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Puts something at a place measured from a corner, an edge or the middle of the screen.
static func pin(home: Control, what: Control, from: Control.LayoutPreset, where: Rect2, line_up := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	home.add_child(what)
	what.set_anchors_preset(from)
	what.offset_left = where.position.x
	what.offset_top = where.position.y
	what.offset_right = where.end.x
	what.offset_bottom = where.end.y
	what.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if what is Label:
		(what as Label).horizontal_alignment = line_up


static func menu(b: SceneTree) -> void:
	var m := Control.new()
	m.name = "PauseMenu"
	m.set_script(load("res://scripts/pause_menu.gd"))
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.02, 0.06, 0.08, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(shade)
	var list := VBoxContainer.new()
	list.name = "List"
	list.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	list.offset_left = 130
	list.offset_right = 760
	list.offset_top = -500
	list.offset_bottom = 500
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 14)
	m.add_child(list)
	var title := words("Title", "Saltbound", 104)
	title.add_theme_font_override("font", load("res://assets/fonts/marker.woff2"))
	title.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
	title.add_theme_constant_override("outline_size", 22)
	list.add_child(title)
	list.add_child(button("Resume", "Resume"))
	for s: Array in [["MouseSpeed", "Mouse speed", 0.2, 3.0], ["StickSpeed", "Stick speed", 0.2, 3.0], ["Volume", "Sound", 0.0, 1.0]]:
		var row := HBoxContainer.new()
		row.name = s[0] + "Row"
		row.add_theme_constant_override("separation", 24)
		var l := words(s[0] + "Label", s[1], 30)
		l.custom_minimum_size.x = 190
		row.add_child(l)
		var slider := HSlider.new()
		slider.name = s[0]
		slider.unique_name_in_owner = true
		slider.min_value = s[2]
		slider.max_value = s[3]
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size = Vector2(0, 40)
		row.add_child(slider)
		list.add_child(row)
	list.add_child(button("Invert", "Invert look:  Off"))
	list.add_child(button("Rumble", "Rumble:  Full"))
	list.add_child(button("Fullscreen", "Full screen:  Off"))
	list.add_child(button("Graphics", "Graphics:  Automatic"))
	list.add_child(button("Again", "Start again"))
	list.add_child(button("Home", "Back to the raft"))
	list.add_child(button("Quit", "Save and quit"))
	var help := words("Help", "", 28)
	help.unique_name_in_owner = true
	list.add_child(help)
	var pad := MenuPad.new()
	pad.name = "MenuPad"
	m.add_child(pad)
	pad.first = list.get_node("Resume")
	b.pack(m, "res://scenes/pause_menu.tscn")


static func button(title: String, text: String) -> Button:
	var b := Button.new()
	b.name = title
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.unique_name_in_owner = true
	return b
