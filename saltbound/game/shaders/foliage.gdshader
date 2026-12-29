shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
stencil_mode write, 1; // tells the browser version's pen this is a leaf
// Leaves, grass and cloth. Vertex colour: red is brightness, green is how dry it is, blue is how much it moves.

#include "ink.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool drawn_leaf = true; // true: the texture holds tone and ink, and the colours below fill it in
uniform vec3 fresh : source_color = vec3(0.36, 0.50, 0.17);
uniform vec3 dry : source_color = vec3(0.70, 0.55, 0.25);
uniform float cut = 0.5;
uniform float sway = 0.16;
uniform float sway_speed = 1.1;
uniform float glow_through : hint_range(0.0, 1.0) = 0.45;
uniform bool sway_from_height = false; // for scanned plants with no vertex colours

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float loose = sway_from_height ? clamp(VERTEX.y * 0.9, 0.0, 1.0) : COLOR.b;
	float t = TIME * sway_speed + home.x * 0.35 + home.z * 0.27;
	vec2 blow = wind.xy * (0.5 + 0.9 * gust(home.xz)) / 5.5; // about 1 long in a fair breeze
	vec2 across = vec2(-blow.y, blow.x);
	float swell = 0.75 + 0.7 * sin(t) + 0.35 * sin(t * 2.7 + VERTEX.z * 2.0); // leans with the wind, further in each puff
	float shiver = 0.40 * cos(t * 0.8) + 0.30 * sin(t * 3.1 + VERTEX.x * 3.0) + 0.12 * length(blow) * sin(t * 9.0 + VERTEX.x * 5.0 + VERTEX.y * 4.0);
	vec2 flat_push = blow * swell + across * shiver;
	vec3 push = vec3(flat_push.x, 0.35 * sin(t * 1.6 + VERTEX.x * 2.0) - 0.22 * dot(blow, blow), flat_push.y);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push) * sway * loose * loose;
}

void fragment() {
	vec4 t = texture(picture, UV);
	if (drawn_leaf) {
		vec3 c = mix(paint_in(fresh), paint_in(dry), COLOR.g) * COLOR.r * (t.r * 1.25);
		ALBEDO = paint_out(mix(c, vec3(0.03, 0.045, 0.03), t.g * 0.85));
	} else {
		ALBEDO = paint_out(paint_in(t.rgb) * paint_in(fresh));
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = cut;
	}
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
