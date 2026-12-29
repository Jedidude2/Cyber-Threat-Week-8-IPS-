extends RefCounted
## Builds everything for diving: the ring that shows your air, what the water looks like from inside it, the torch, the
## air pump and its hose, lift bags and the heavy things on the sea bed. Called by build_scenes.gd, which is "b" here.

const Screen := preload("res://workshop/build/screen.gd")


## What a diver sees over the picture.
static func on_screen(b: SceneTree, hud: Control) -> void:
	var dark: ColorRect = Screen.sheet("LastBreath", Color.WHITE)
	dark.set_script(load("res://scripts/last_breath.gd"))
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/last_breath.gdshader")
	dark.material = b.keep(paint, "res://materials/last_breath.tres")
	dark.visible = false
	hud.add_child(dark)
	hud.move_child(dark, hud.get_node("Hurt").get_index())
	var ring := Control.new()
	ring.name = "AirRing"
	ring.set_script(load("res://scripts/air_ring.gd"))
	ring.set_anchors_preset(Control.PRESET_CENTER)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(ring)
	hud.move_child(ring, hud.get_node("Sight").get_index())
