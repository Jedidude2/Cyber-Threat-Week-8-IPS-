shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// A trunk you can cut. For every point of the picture this follows the eye in to where the wood still stands, so one plain
// trunk can have any cuts in it, and can end anywhere, without a new mesh. See scripts/cut_wood.gd, which fills in the cuts.
//
// The green of the mesh says what a face is: 1 is bark, 0 is fresh wood (the ends of a log, splinters).

#include "ink.gdshaderinc"

const int MOST = 16;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform vec3 fresh : source_color = vec3(0.98, 0.80, 0.50);
uniform vec3 rind : source_color = vec3(0.45, 0.28, 0.15);
uniform float hatching : hint_range(0.0, 1.0) = 0.5;
uniform float hatch_gap = 0.035;

// Each cut is what lies above two planes at once. Wood is gone where dot(point, plane.xyz) is more than plane.w for both.
uniform int many = 0;
uniform vec4 cut_a[MOST];
uniform vec4 cut_b[MOST];
uniform vec4 cut_mid[MOST]; // the middle of the trunk there, and how thick it is
uniform vec4 cut_up[MOST]; // which way the trunk runs

uniform vec4 lid = vec4(0.0, 1000.0, 0.0, 0.0); // the mesh is drawn in to this point above that height, where nothing is left of the trunk anyway
uniform vec4 base = vec4(0.0, -1000.0, 0.0, 0.0); // and to this one below that height

uniform vec3 core = vec3(0.0); // for faces that are wood in the mesh: a point in the middle of the trunk
uniform vec3 grain = vec3(0.0, 1.0, 0.0); // which way it runs
uniform float thick = 1.0; // and how wide it is, or 1 if there is no bark to show

varying vec3 spot;
varying vec3 facing;
varying float high;
varying vec3 eye;
varying float is_bark;

void vertex() {
	if (VERTEX.y > lid.y) {
		VERTEX = lid.xyz;
	} else if (VERTEX.y < base.y) {
		VERTEX = base.xyz;
	}
	spot = VERTEX;
	facing = NORMAL;
	is_bark = COLOR.g;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	mat4 back = inverse(MODELVIEW_MATRIX);
	// what stands in the light's own picture is seen along the light, not from a point
	eye = PROJECTION_MATRIX[3][3] > 0.5 ? spot + (back * vec4(0.0, 0.0, 1.0, 0.0)).xyz : back[3].xyz;
}

float pen(float far, float wide, float px) { // 1 on a line this wide, at this distance from its middle
	return 1.0 - smoothstep(wide - px * 0.5, wide + px, far);
}

void fragment() {
	vec3 p = spot;
	vec3 n = vec3(0.0);
	float px = length(fwidth(spot)) * 0.6;
	float line = max(px * 1.1, 0.0016);
	bool wood = is_bark < 0.5;
	float ink_here = 0.0;
	vec3 mid = core;
	vec3 up = grain;
	float wide = thick;

	if (many > 0 && !wood) {
		vec3 way = normalize(spot - eye);
		float torn = (texture(strokes, vec2(spot.x + spot.z, spot.y * 0.4) * 2.3).b - 0.35) * 0.030; // the bark tears, so it hangs over the edge here and there
		int face = -1;
		for (int go = 0; go < 7; go++) {
			int here = -1;
			float over = go == 0 ? max(torn, 0.0003) : 0.0003;
			float rim = -1.0;
			for (int i = 0; i < many; i++) {
				float in_a = dot(p, cut_a[i].xyz) - cut_a[i].w;
				float in_b = dot(p, cut_b[i].xyz) - cut_b[i].w;
				float in_both = min(in_a, in_b);
				if (in_both > over) {
					here = i;
					break;
				}
				if (i != face) { // you are standing on that one
					rim = max(rim, in_both - over);
				}
			}
			if (here < 0) {
				ink_here = max(ink_here, pen(-rim, line * (face < 0 ? 1.5 : 0.6), px)); // the edge of a cut, or a ridge between two of them
				break;
			}
			float down_a = dot(way, cut_a[here].xyz);
			float down_b = dot(way, cut_b[here].xyz);
			float far_a = down_a < -0.0001 ? (cut_a[here].w - dot(p, cut_a[here].xyz)) / down_a : 1000.0;
			float far_b = down_b < -0.0001 ? (cut_b[here].w - dot(p, cut_b[here].xyz)) / down_b : 1000.0;
			float far = min(far_a, far_b);
			if (far > 100.0) {
				discard; // you see right past it
			}
			p += way * far;
			n = far_a < far_b ? cut_a[here].xyz : cut_b[here].xyz;
			vec3 out_from = p - cut_mid[here].xyz;
			out_from -= cut_up[here].xyz * dot(out_from, cut_up[here].xyz);
			if (length(out_from) > cut_mid[here].w * 1.03) {
				discard; // and out through the other side
			}
			face = here;
			mid = cut_mid[here].xyz;
			up = cut_up[here].xyz;
			wide = cut_mid[here].w;
			// the crease at the back, where the two sides of this cut meet
			float other = far_a < far_b ? dot(p, cut_b[here].xyz) - cut_b[here].w : dot(p, cut_a[here].xyz) - cut_a[here].w;
			ink_here = cut_a[here] == cut_b[here] ? 0.0 : pen(abs(other), line * 0.9, px);
		}
		if (face >= 0) {
			wood = true;
			mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
			NORMAL = normalize(to_view * n);
		}
	}

	vec3 c;
	if (wood) {
		// Wood all the way through: rings round the middle, and fibres that run along it. Whichever way it is cut, they come out right.
		vec3 q = p - mid;
		float along = dot(q, up);
		q -= up * along;
		vec3 side = normalize(abs(up.y) > 0.7 ? cross(up, vec3(1.0, 0.0, 0.0)) : cross(up, vec3(0.0, 1.0, 0.0)));
		vec2 s = vec2(dot(q, side), dot(q, cross(side, up)));
		float rho = length(q);
		vec4 rough = texture(strokes, s * 4.1 + vec2(0.0, along * 0.12));
		vec4 fine = texture(strokes, s * 11.0 + vec2(along * 0.35, along * 0.2));
		c = paint_in(fresh) * mix(0.80, 1.12, smoothstep(0.15, 0.55, rough.b));
		c *= mix(1.0, 0.70, smoothstep(0.35, 0.75, fine.r) * (1.0 - smoothstep(0.004, 0.012, px)));
		if (thick < 0.9 || many > 0) {
			float r = rho / 0.0165 + rough.b * 1.4;
			float w = max(fwidth(r), 0.02);
			float ring = 1.0 - smoothstep(0.16 + w * 0.5, 0.16 + w * 1.5, abs(fract(r) - 0.5) * 2.0);
			c *= 1.0 - 0.50 * ring * (1.0 - smoothstep(0.5, 1.2, w)) * step(rho, wide - 0.02);
			float skin = wide - rho; // the bark as you see it cut through
			c = mix(c, paint_in(rind), 1.0 - smoothstep(0.010, 0.012, skin));
			ink_here = max(ink_here, 0.85 * pen(abs(skin - 0.012), line * 0.6, px));
		}
	} else {
		c = paint_in(texture(picture, UV).rgb) * vec3(COLOR.r);
	}
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(out_way, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(p, wood && n != vec3(0.0) ? n : facing, hatch_gap);
	c = mix(c, vec3(0.012, 0.011, 0.012), ink_here);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
	vec4 place = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	DEPTH = place.z / place.w * 0.5 + 0.5;
#else
	DEPTH = place.z / place.w;
#endif
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(n, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
