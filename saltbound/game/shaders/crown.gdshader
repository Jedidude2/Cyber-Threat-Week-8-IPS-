shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
stencil_mode write, 1; // tells the browser version's pen this is a leaf
// The leaves at the top of a palm that can be felled. The same as foliage.gdshader, and they also bend back against the air
// as the tree goes over, shake when it is hit, and lie down on the ground. Vertex colour as there. The five coconuts are
// part of the mesh, and "nuts" says how many are still up there.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 fresh : source_color = vec3(0.40, 0.56, 0.18);
uniform vec3 dry : source_color = vec3(0.72, 0.55, 0.26);
uniform float sway = 0.20;
uniform float sway_speed = 1.1;
uniform float glow_through : hint_range(0.0, 1.0) = 0.45;
uniform vec3 blown = vec3(0.0); // metres in the world that the tip of a leaf is pushed
uniform float shiver = 0.0; // how hard it shakes
uniform float nuts = 5.0;
uniform vec4 floor_at = vec4(0.0, 1.0, 0.0, -1000.0); // the ground under it: which way is up from there, and how far from the middle of the world

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	bool nut = COLOR.b < 0.001 && abs(COLOR.r - 0.62) < 0.004 && abs(COLOR.g - 0.80) < 0.004;
	if (nut) {
		float which = mod(floor((degrees(atan(VERTEX.z, VERTEX.x)) - 20.0) / 72.0 + 0.5), 5.0);
		if (which >= nuts) {
			VERTEX = vec3(0.0, -0.1, 0.0);
		}
	}
	float loose = COLOR.b;
	float t = TIME * sway_speed + home.x * 0.35 + home.z * 0.27;
	vec3 push = vec3(sin(t) + 0.4 * sin(t * 2.7 + VERTEX.z * 2.0), 0.35 * sin(t * 1.6 + VERTEX.x * 2.0), 0.6 * cos(t * 0.8) + 0.3 * sin(t * 3.1 + VERTEX.x * 3.0));
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at += push * sway * loose * loose;
	at += vec3(sin(TIME * 31.0 + VERTEX.x * 5.0), 0.8 * sin(TIME * 37.0 + VERTEX.z * 6.0), cos(TIME * 29.0 + VERTEX.y * 5.0)) * shiver * loose;
	vec3 bent = blown * loose * loose;
	bent += vec3(sin(TIME * 23.0 + VERTEX.x * 7.0), cos(TIME * 19.0 + VERTEX.z * 6.0), sin(TIME * 27.0 + VERTEX.y * 5.0)) * length(blown) * 0.05 * loose;
	at += bent;
	at -= normalize(at - home + vec3(0.0001)) * dot(bent, bent) * 0.16; // a leaf bends, it doesn't stretch
	float over = dot(at, floor_at.xyz) - floor_at.w;
	float rest = 0.03 + 0.07 * fract(VERTEX.x * 7.3 + VERTEX.z * 3.1); // they lie on top of each other
	if (over < rest) {
		at += floor_at.xyz * (rest - over);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(picture, UV);
	vec3 c = mix(paint_in(fresh), paint_in(dry), COLOR.g) * COLOR.r * (t.r * 1.25);
	ALBEDO = paint_out(mix(c, vec3(0.03, 0.045, 0.03), t.g * 0.85));
	ROUGHNESS = 0.5; // tells the full version's pen this is a leaf
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float through = glow_through * smoothstep(0.1, 0.9, dot(-VIEW, LIGHT) * 0.5 + 0.5);
	float lit = max(ink_light(dot(NORMAL, LIGHT) * 0.7 + 0.25), through);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, lit * smoothstep(0.2, 0.7, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
