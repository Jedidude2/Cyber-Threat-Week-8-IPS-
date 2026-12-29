// Everything that is cooked, dried, burnt, melted or hammered. The same paint as solid.gdshaderinc, and on top of that
//   done   0 is raw, 1 is ready to eat, 2 is burnt black
//   heat   0 is cold, 0.5 is red, 1 is white hot
// Coal glows in its cracks, and everything else all over.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hatching : hint_range(0.0, 1.0) = 0.35;
uniform float shine : hint_range(0.0, 1.0) = 0.12;
uniform float done : hint_range(0.0, 2.0) = 0.0;
uniform vec4 ready : source_color = vec4(0.93, 0.55, 0.22, 1.0); // the colour it is when it is done
uniform float bars : hint_range(0.0, 1.0) = 0.0; // the marks a grill leaves
uniform float heat : hint_range(0.0, 1.2) = 0.0;
uniform float cracks : hint_range(0.0, 1.0) = 0.0; // glow in the cracks and not on the skin

varying vec3 spot;
varying vec3 facing;
varying float high;

void vertex() {
	spot = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef HELD
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.33, 1.0); // see solid.gdshaderinc
#endif
}

// Black, dark red, orange, yellow, nearly white.
vec3 glow(float h) {
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.035, 0.005), smoothstep(0.08, 0.34, h));
	c = mix(c, vec3(1.0, 0.20, 0.02), smoothstep(0.34, 0.58, h));
	c = mix(c, vec3(1.0, 0.55, 0.10), smoothstep(0.58, 0.80, h));
	return mix(c, vec3(1.0, 0.90, 0.58), smoothstep(0.80, 1.05, h));
}

void fragment() {
	vec3 drawn = paint_in(texture(picture, UV).rgb);
	vec3 c = drawn * paint_in(tint.rgb) * COLOR.rgb;
	float light = dot(c, vec3(0.30, 0.55, 0.15));
	float ripe = clamp(done, 0.0, 1.0);
	vec3 cooked = ready.rgb * (0.16 + 1.05 * light);
	c = mix(c, cooked, smoothstep(0.0, 1.0, ripe) * step(0.001, done));
	float l = abs(fract(spot.x / 0.036 + 0.25) - 0.5) * 2.0;
	float w = clamp(fwidth(spot.x / 0.036) * 2.0, 0.02, 0.4);
	c = mix(c, vec3(0.030, 0.016, 0.010), bars * (1.0 - smoothstep(0.34 - w, 0.34 + w, l)) * smoothstep(0.55, 1.0, done) * 0.86 * smoothstep(0.35, 0.65, abs(facing.y)));
	float burnt = clamp(done - 1.0, 0.0, 1.0);
	float patchy = sin(spot.x * 70.0) * sin(spot.z * 83.0 + spot.x * 31.0) * 0.5 + 0.5;
	c = mix(c, vec3(0.012, 0.011, 0.014) + light * 0.05, smoothstep(patchy * 0.55, patchy * 0.55 + 0.30, burnt));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(spot, facing, 0.022);
	float dark = 1.0 - smoothstep(0.04, 0.16, dot(drawn, vec3(0.34)));
	float h = heat * mix(1.0, mix(0.42, 1.15, dark), cracks);
	ALBEDO = paint_out(c * (1.0 - 0.85 * smoothstep(0.2, 0.6, h)));
	vec3 g = glow(h) * mix(1.0, 0.72 + 0.5 * dot(drawn, vec3(0.34)), 1.0 - cracks); // the drawing still shows through
	EMISSION = paint_out(g * 1.15);
	ROUGHNESS = 1.0;
}

#ifdef HELD
#include "held_light.gdshaderinc"
#endif

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit += shine * smoothstep(0.965, 0.98, dot(NORMAL, normalize(LIGHT + VIEW)));
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = lit * smoothstep(0.25, 0.6, ATTENUATION);
#ifdef HELD
		DIFFUSE_LIGHT += ink_air(n, high) + light_sun * sun;
#else
		DIFFUSE_LIGHT += ink_day(n, high, LIGHT_COLOR, sun);
#endif
	} else {
#ifdef HELD
		DIFFUSE_LIGHT += held_lamp(n, high, LIGHT_COLOR, lit * ATTENUATION);
#else
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
#endif
	}
}
