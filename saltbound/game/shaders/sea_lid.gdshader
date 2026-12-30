shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
// A lid that nobody sees. It is drawn just before the sea and keeps the waves out of an open boat.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
