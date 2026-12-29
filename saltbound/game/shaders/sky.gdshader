shader_type sky;
// The painted sky. See sky_paint.gdshaderinc.

#include "sky_paint.gdshaderinc"

uniform vec3 below : source_color = vec3(0.10, 0.25, 0.29);
uniform float stamp = 0.0; // changing it makes the full version take a new look at the sky, for its haze

void sky() {
	vec3 d = normalize(EYEDIR);
	float soft = AT_CUBEMAP_PASS ? 3.0 : 0.0;
	float px = AT_CUBEMAP_PASS ? 0.02 : length(fwidth(d)) * 0.6;
	vec3 c = vec3(0.0);
	if (cloud_grow.w < 0.995) {
		c = sky_now(d, soft, px);
	}
	if (cloud_grow.w > 0.0) {
		c = mix(c, sky_first_strong(sky_first(d, soft)), cloud_grow.w);
	}
	vec3 sea = paint_in(below) * (light_above + light_sun * 0.3) / vec3(0.69, 0.64, 0.54);
	COLOR = paint_out(mix(c, sea, 1.0 - smoothstep(-0.25, 0.0, d.y)) + stamp * 0.0);
}
