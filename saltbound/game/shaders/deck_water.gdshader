shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Water on the boards of a raft. A thin sheet of it runs from side to side with the roll, and where the drops land they throw up
// rings and little splashes. The mesh is one flat square for each floor piece, and its red says whether the sky is open over it.
// scripts/deck_water.gd turns the dials.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable; // the pen strokes of the sea
uniform vec4 run = vec4(0.0); // how far the water has run over the boards, how much of it there is, and how white it is
uniform float pour = 0.0; // how hard the rain comes down on it
uniform sampler2D roofs : filter_nearest, repeat_enable, hint_default_black; // how high the topmost solid thing is. The same picture as in rain.gdshader

varying vec2 board; // metres on the deck
varying vec3 spot;
varying float bare; // 1 where the sky is open over it

void vertex() {
	board = VERTEX.xz;
	bare = COLOR.r;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

vec3 dice(vec3 p) { // three numbers with no pattern to them
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// x is the light side of the rings, y their dark side, and z the splash in the middle of a new one.
vec3 drops(vec2 p, float px) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float per = i == 0 ? 3.7 : 6.1; // cells to a metre
		vec2 at = p * per + vec2(float(i) * 17.3, float(i) * 5.1);
		vec2 cell = floor(at);
		float beat = TIME * 3.1 + dice(vec3(cell, 1.0)).x * 9.0;
		vec3 pick = dice(vec3(cell, floor(beat)));
		float age = fract(beat);
		vec2 to = fract(at) - 0.5 - (pick.xy - 0.5) * 0.5;
		float r = length(to);
		float w = 0.020 + px * per * 0.8;
		float size = 0.03 + age * (0.13 + 0.12 * pick.x);
		float on = step(pick.z, pour * 0.55) * bare * 0.020 / w; // thin lines get fainter with distance, not wider
		sum.x += on * (1.0 - age) * (1.0 - smoothstep(0.0, w, abs(r - size)));
		sum.y += on * (1.0 - age) * (1.0 - smoothstep(0.0, w, abs(r - size + w * 1.6)));
		float arms = 0.5 + 0.5 * sin(atan(to.y, to.x) * 5.0 + pick.y * 20.0);
		sum.z += step(pick.z, pour * 0.55) * bare * step(age, 0.30) * (1.0 - smoothstep(0.75, 1.0, r / (0.035 + 0.075 * arms)));
	}
	return min(sum, vec3(1.0));
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - spot);
	float far = distance(CAMERA_POSITION_WORLD, spot);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(n, to_eye), 0.0, 1.0);
	// where the water stands, and where it is only wet. It runs, so two patterns slide over each other
	float a = texture(strokes, (board + run.xy) * vec2(0.150, 0.170)).b;
	float b = texture(strokes, (board * 1.9 + run.xy * 2.7) * vec2(0.110, 0.130) + vec2(0.37, 0.71)).b;
	float deep = a * 0.62 + b * 0.38 - (0.72 - 0.42 * run.z);
	float w = max(fwidth(deep), 0.004);
	float pool = smoothstep(-w, w, deep) * step(0.02, run.z);
	float lip = (1.0 - smoothstep(0.010, 0.022 + w, abs(deep - 0.012))) * pool;
	float froth = smoothstep(0.60, 0.66, b + (a - 0.5) * 0.5 + 0.26 * run.w) * run.w * pool;

	// a dull shine: the sky low down when you look along the boards, and the black of the cloud when you look down on them
	vec3 r = reflect(-to_eye, n);
	vec3 sky = mix(sky_low * 0.75, mix(sky_middle, light_above, 0.4), smoothstep(0.02, 0.45, r.y + (b - 0.5) * 0.35));
	float edge = pow(1.0 - facing, 3.0);
	float shine = floor(clamp(edge * 1.25 + (a - 0.5) * 0.25, 0.0, 0.999) * 5.0) / 5.0;
	vec3 c = mix(sky * 0.8, light_above * vec3(0.10, 0.16, 0.18), 0.25 * pool * (1.0 - shine));
	float cover = mix(0.05 + 0.42 * shine, 0.26 + 0.55 * shine, pool) * smoothstep(0.0, 0.25, max(run.z, pour));

	vec3 white = clamp(light_above * 2.6 + light_sun * 0.5 + vec3(0.02, 0.03, 0.035) + vec3(night.w), vec3(0.0), vec3(1.0));
	float px = max(length(dFdx(board)), length(dFdy(board)));
	vec3 rings = drops(board, min(px, 0.2)) * (1.0 - smoothstep(6.0, 13.0, far)) * step(textureLod(roofs, spot.xz / 48.0, 0.0).r * 25.5, spot.y + 0.7);
	c = mix(c, light_above * 0.04, rings.y * 0.6);
	cover = max(cover, rings.y * 0.40);
	float light = max(max(rings.x * 0.62, rings.z * 0.95), max(lip * 0.55, froth * 0.9));
	c = mix(c, white, light / max(max(light, cover), 0.001));
	cover = max(cover, light);
	ALBEDO = paint_out(c);
	ALPHA = clamp(cover, 0.0, 0.96);
}
