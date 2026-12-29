shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The beam of a head torch as everybody else sees it. v runs from the lamp to where the beam fades out. scripts/head_torch.gd sets it.

#include "colour.gdshaderinc"

instance uniform float strength = 0.0;

void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW)); // soft where you look along it
	float a = pow(smoothstep(0.0, 0.85, side), 1.5) * pow(max(1.0 - UV.y, 0.0), 1.7) * smoothstep(0.0, 0.02, UV.y);
	a *= smoothstep(0.3, 1.8, -VERTEX.z) * strength;
	ALBEDO = paint_out(vec3(1.0, 0.76, 0.44) * a);
}
