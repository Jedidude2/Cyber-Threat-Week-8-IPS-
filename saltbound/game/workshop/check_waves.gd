extends SceneTree
## Checks that the sea you see and the sea things float on are the same. It lets the shader work out the waves for many places,
## writes them down as colours, reads those back and asks scripts/sea.gd about the same places.
## Run:  xvfb-run -a godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 --script res://workshop/check_waves.gd

const SIDE := 96
const CODE := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://shaders/waves.gdshaderinc"
uniform vec2 middle;
uniform float across;
uniform int part;
void fragment() {
	vec3 n;
	vec3 m = sea_move(middle + (UV - 0.5) * across, 0.0, n);
	float v = clamp((m[part] + 8.0) / 16.0, 0.0, 1.0) * 255.0;
	COLOR = vec4(floor(v) / 255.0, fract(v), 0.0, 1.0);
}
"""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var sea: Node = root.get_node("Sea")
	root.get_node("Weather").set_process(false)
	var frame := SubViewport.new()
	frame.size = Vector2i(SIDE, SIDE)
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = Vector2(SIDE, SIDE)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = CODE
	sheet.material = paint
	frame.add_child(sheet)
	root.add_child(frame)
	await process_frame
	sea.set_physics_process(false)
	sea.set_process(false)
	var worst_of_all := 0.0
	for swell: float in [0.0, 0.3, 1.0]:
		sea.set("swell", swell)
		var worst := 0.0
		var sum := 0.0
		var count := 0
		var places := load("res://scripts/places.gd") as GDScript
		var spots: Array[Vector2] = [Vector2(500, 300)]
		for id: StringName in places.SHELTERS:
			spots.append(places.ALL[id].at)
		for middle in spots:
			sea.set("time", randf_range(20.0, 500.0))
			sea._physics_process(0.0)
			sea._send_to_shaders(sea.time)
			paint.set_shader_parameter("middle", middle)
			paint.set_shader_parameter("across", 260.0)
			var got: Array[Image] = []
			for part in 3:
				paint.set_shader_parameter("part", part)
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				got.append(frame.get_texture().get_image())
			for i in 900:
				var px := randi() % SIDE
				var py := randi() % SIDE
				var m := Vector3.ZERO
				for part in 3:
					var c := got[part].get_pixel(px, py)
					m[part] = (roundf(c.r * 255.0) + c.g) / 255.0 * 16.0 - 8.0
				var p := middle + (Vector2(px + 0.5, py + 0.5) / SIDE - Vector2(0.5, 0.5)) * 260.0
				var off := absf(sea.height_at(p.x + m.x, p.y + m.z) - m.y)
				worst = maxf(worst, off)
				sum += off
				count += 1
		worst_of_all = maxf(worst_of_all, worst)
		print("swell %.1f: the picture and the physics are %.1f mm apart, %.0f mm at worst, in %d places" % [swell, sum / count * 1000.0, worst * 1000.0, count])
	print("THE SAME SEA" if worst_of_all < 0.10 else "NOT THE SAME SEA")
	quit()
