shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// The curtain of rain under a squall, seen from outside. Inside it you see rain.gdshader and a thick haze instead.
// The mesh is an upright tube 1 across and 1 high. scripts/weather.gd says where it is through the "squall" global.

#include "colour.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
const float HIGH = 230.0;

varying vec3 spot;
varying float round_it;

void vertex() {
	float lean = 0.30 * VERTEX.y * VERTEX.y;
	vec3 w = vec3(squall.x + VERTEX.x * squall.z * (1.0 + 0.10 * VERTEX.y), VERTEX.y * HIGH - 3.0, squall.y + VERTEX.z * squall.z * (1.0 + 0.10 * VERTEX.y));
	w.xz -= wind.xy * lean * 14.0; // the foot is dragged along behind the cloud
	w.xz += wind.xy * 0.30 * 14.0 * 0.35;
	spot = w;
	round_it = UV.x;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * NORMAL;
	POSITION = squall.w > 0.004 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float high = clamp((spot.y + 3.0) / HIGH, 0.0, 1.0);
	float deep = clamp(dot(NORMAL, VIEW), 0.0, 1.0); // how much rain you look through: most in the middle
	float lean = high * 0.42; // it slants
	float broad = textureLod(strokes, vec2(round_it * 6.0 + lean, high * 0.10 + TIME * 0.012), 3.0).b;
	float fine = textureLod(strokes, vec2(round_it * 21.0 + lean * 3.5, high * 0.13 + TIME * 0.040), 1.5).b;
	float shade = clamp(0.5 + (broad - 0.5) * 1.4 + (fine - 0.5) * 0.7, 0.0, 1.0);
	shade = mix(shade, floor(shade * 4.0) / 3.0, 0.5);
	vec3 dull = vec3(dot(mix(cloud_dark, sky_middle, 0.4), vec3(0.30, 0.55, 0.15)));
	vec3 c = dull * mix(vec3(0.34, 0.41, 0.46), vec3(0.72, 0.82, 0.87), shade);
	c = mix(c, dull * vec3(0.26, 0.31, 0.36), smoothstep(0.10, 0.42, high)); // up into the dark of the cloud
	c = mix(c, sky_haze, 0.30);
	c = mix(c, dull * 1.1 + sky_haze * 0.3, (1.0 - smoothstep(0.0, 0.035, high)) * 0.7); // spray where it hits the sea
	c += vec3(0.30, 0.35, 0.44) * bolt.y * shade;
	float cover = smoothstep(0.0, 0.62, deep * 1.15 - (1.0 - shade) * 0.34 * (1.0 - deep)) * mix(0.62, 0.92, shade);
	cover *= 1.0 - smoothstep(0.22, 0.60, high + (broad - 0.5) * 0.2);
	float to_it = length(spot - CAMERA_POSITION_WORLD);
	cover *= smoothstep(12.0, 90.0, to_it);
	ALBEDO = paint_out(c);
	ALPHA = clamp(cover * squall.w, 0.0, 0.96);
}
