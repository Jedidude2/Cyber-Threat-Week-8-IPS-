shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Spray that a storm tears off the tops of the waves. A handful of loose cards, each thrown to a new place round the eye again and
// again, like the drops in rain.gdshader. A card shows only while a high crest runs under it, and the wind carries it off.
// In the mesh: VERTEX is a number for the place, UV the corner of the card, and blue a number of its own.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
const float BOX = 84.0; // metres across the patch of sea they are thrown over

varying float seen;
varying flat vec2 look;
varying float gone;

void vertex() {
	seen = 0.0;
	gone = 0.0;
	look = VERTEX.xz * 7.0;
	vec3 w = vec3(0.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	if (foul.x > 0.05 && eye.y > -0.4) {
		float beat = TIME * (0.75 + 0.35 * COLOR.b) + COLOR.b * 13.0;
		float age = fract(beat);
		vec2 pick = fract(sin(vec2(dot(VERTEX.xz, vec2(127.1, 311.7)), dot(VERTEX.xz, vec2(269.5, 183.3))) * 51.0 + mod(floor(beat), 97.0) * vec2(1.7, 2.3)) * 43758.5453);
		vec2 p = eye.xz + mod(pick * BOX - eye.xz, BOX) - BOX * 0.5;
		vec3 up;
		vec3 m = sea_move(p, 5.0, up);
		float crest = smoothstep(0.55, 1.5, m.y);
		vec2 along = normalize(wind.xy + vec2(0.0001));
		float from = distance(p, eye.xz);
		seen = crest * foul.x * smoothstep(0.0, 0.10, age) * (1.0 - age) * smoothstep(2.5, 7.0, from) * (1.0 - smoothstep(BOX * 0.36, BOX * 0.5, from));
		gone = age;
		w = vec3(p.x + m.x, m.y, p.y + m.z) + vec3(along.x, 0.0, along.y) * (age * 6.5 - 0.5);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), eye - w) + vec3(0.00001));
		float slant = dot(side.xz, along);
		float long = mix(0.9, 2.2 + 3.4 * age, abs(slant)) * (0.7 + 0.6 * COLOR.b);
		float tall = (0.55 + 1.0 * age) * (0.7 + 0.6 * COLOR.b);
		w += side * (UV.x - 0.5) * long + vec3(0.0, (UV.y - 0.12) * tall + UV.x * slant * 0.35 * tall, 0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = seen > 0.01 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec3 t = texture(strokes, UV * vec2(0.13, 0.055) + look).rgb;
	vec3 fine = texture(strokes, UV * vec2(0.31, 0.21) + look.yx).rgb;
	vec2 q = UV * 2.0 - 1.0;
	float middle = 1.0 - dot(q * vec2(1.0, 1.15), q * vec2(1.0, 1.15));
	float shape = middle * 0.85 + (t.b - 0.5) * 1.3 + (fine.b - 0.5) * 0.9 - 0.30 - gone * 0.35;
	float w = max(fwidth(shape), 0.02);
	float torn = smoothstep(-w, w, shape) * smoothstep(0.0, 0.2, middle);
	vec3 white = clamp(light_above * 3.0 + light_sun * 0.4 + sky_low * 0.10 + vec3(0.02, 0.03, 0.04) + vec3(night.w), vec3(0.0), vec3(1.0));
	ALBEDO = paint_out(white * mix(0.72, 1.0, step(0.16, shape)));
	ALPHA = torn * clamp(seen * 1.5, 0.0, 1.0) * mix(0.55, 0.9, step(0.16, shape));
}
