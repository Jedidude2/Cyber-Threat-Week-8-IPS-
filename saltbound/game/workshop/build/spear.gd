extends RefCounted
## Builds what spearfishing needs: what each person feels, the spear and its band, the spear gun, the line and the wild fish.
## Called by build_scenes.gd, which is "b" here.


static func on_player(_b: SceneTree, player: Node) -> void:
	var feel := Node.new()
	feel.name = "Feel"
	feel.set_script(load("res://scripts/feel.gd"))
	player.add_child(feel)


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var edge := ColorRect.new()
	edge.name = "FeelEdge"
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/feel.gdshader")
	edge.material = paint
	hud.add_child(edge)
	hud.move_child(edge, hud.get_node("Sight").get_index()) # under the words
