shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Rain: streaks that fall past whoever is looking, and the small white crowns they throw up where they land.
// The mesh is a handful of loose strips, made in workshop/build/sky.gd. Each one is thrown to a new place round the eye,
// so it costs the same however big the world is, and it works for two people looking at two places.
// In the mesh: VERTEX is a place in a box 1 across, UV the corner of the strip, red its turn to show as the rain gets
// heavier, green 0 for a streak close by, 0.5 for one further off and 1 for a crown, blue a number of its own.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D roofs : filter_nearest, repeat_enable, hint_default_black; // how high the topmost solid thing is, all round the players. scripts/rain.gd draws it
const float ROOFS = 48.0; // metres across that picture
const float TALL = 25.5; // how high white is

varying float seen;
varying flat float kind;

float roof_at(vec2 p) {
	return textureLod(roofs, p / ROOFS, 0.0).r * TALL;
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float wet = rain_at(eye.xz);
	kind = COLOR.g;
	seen = 0.0;
	vec3 w = vec3(0.0);
	if (wet * (0.55 + 0.45 * foul.x) > COLOR.r * 0.97 + 0.01 && eye.y > -0.4) { // a squall leaves almost half of them out
		if (kind < 0.75) {
			bool close = kind < 0.25;
			vec3 box = close ? vec3(13.0, 11.0, 13.0) : vec3(46.0, 26.0, 46.0);
			vec3 at = VERTEX * box + vec3(wind.z * 0.55, -TIME * (9.0 + 2.5 * COLOR.b), wind.w * 0.55);
			w = eye + mod(at - eye, box) - box * vec3(0.5, 0.42, 0.5);
			vec3 along = normalize(vec3(wind.x * 0.55, -10.0, wind.y * 0.55));
			float long = (close ? 0.42 : 1.35) * (0.6 + 0.8 * COLOR.b);
			float from = distance(w, eye);
			float px = 1.35 * from / VIEWPORT_SIZE.y; // the size of a pixel out there
			vec3 side = normalize(cross(along, w - eye) + vec3(0.00001)) * max(close ? 0.0040 : 0.010, px * 0.85);
			seen = step(max(roof_at(w.xz), 0.0) + long * 0.5, w.y) * smoothstep(0.5, 1.6, from) * (close ? 0.60 : 0.40 + 0.12 * foul.x) * (1.0 - smoothstep(box.x * 0.40, box.x * 0.5, length(w.xz - eye.xz)));
			w += along * (UV.y - 0.5) * long + side * (UV.x - 0.5) * 2.0;
		} else {
			float beat = TIME * 4.2 + COLOR.b * 7.0;
			float age = fract(beat);
			vec2 pick = fract(sin(vec2(dot(VERTEX.xz, vec2(127.1, 311.7)), dot(VERTEX.xz, vec2(269.5, 183.3))) * 51.0 + floor(beat) * vec2(1.7, 2.3)) * 43758.5453);
			vec2 p = eye.xz + mod(pick * 15.0 - eye.xz, 15.0) - 7.5;
			float roof = roof_at(p);
			vec3 up;
			vec3 move = sea_move(p, 5.0, up);
			bool on_land = roof > move.y + 0.12;
			w = on_land ? vec3(p.x, roof + 0.02, p.y) : vec3(p.x + move.x, move.y + 0.01, p.y + move.z);
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), eye - w) + vec3(0.00001));
			float size = (0.022 + 0.030 * COLOR.b) * (0.6 + age);
			seen = 0.75 * (1.0 - age) * step(roof - 0.1, eye.y); // not up on the roof over your head
			w += right * (UV.x - 0.5) * 2.2 * size + vec3(0.0, UV.y * size * (1.0 - age * age), 0.0);
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = seen > 0.001 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float shape = 1.0;
	if (kind > 0.75) { // two strokes leaning apart
		float x = abs(UV.x - 0.5) * 2.0;
		shape = 1.0 - smoothstep(0.16, 0.30, abs(x - 0.25 - 0.6 * UV.y));
	} else {
		shape = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	}
	ALBEDO = paint_out(clamp(light_above * 1.7 + light_sun * 0.25 + vec3(0.03, 0.05, 0.06) + night.w, vec3(0.0), vec3(1.0)));
	ALPHA = seen * shape;
}
