// Everything solid: timber, steel, rope, rock. The ink lines and paint are already in the texture.
// surface.gdshader is for things in the world and held.gdshader for what is in your hands.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 1.0;
uniform float hatching : hint_range(0.0, 1.0) = 0.5;
uniform float hatch_gap = 0.035;
uniform float shine : hint_range(0.0, 1.0) = 0.0;

varying vec3 spot;
varying vec3 facing;
varying float high;

void vertex() {
	spot = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef HELD
	// Drawn at a third of the distance and a third of the size, which looks the same but never pokes through a wall.
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.33, 1.0);
#endif
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV * texture_scale).rgb) * paint_in(tint.rgb) * COLOR.rgb;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(spot, facing, hatch_gap);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

#ifdef HELD
// Hands fill a good part of the screen, so their light is added up to come out the same in both versions.
// The browser version takes plain amounts of light here. scripts/world.gd turns its sun down, and 1.178 puts that back.
vec3 held_day(vec3 n, float y, vec3 light_colour, float sun) {
#ifdef SCREEN_COLOURS
	light_colour *= 1.178;
#endif
	return ink_air(n, y) + light_colour / PI * sun;
}

// It also draws each lamp by itself and lays it over the daylight in screen colours, where the same lamp would count for
// far too much. So work out how much brighter the lamp makes the daylight, and add only that.
vec3 held_lamp(vec3 n, float y, vec3 light_colour, float amount) {
	vec3 lamp = light_colour / PI * amount * 0.45; // you are often right beside a lantern, and would see nothing but glare
#ifdef SCREEN_COLOURS
	vec3 day = ink_air(n, y) + vec3(1.35, 0.97, 0.53) * ink_light(dot(n, sun_direction));
	return paint_in(paint_out(day + lamp) - paint_out(day));
#else
	return lamp;
#endif
}
#endif

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (shine > 0.0) {
		lit += shine * smoothstep(0.975, 0.985, dot(NORMAL, normalize(LIGHT + VIEW)));
	}
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = lit * smoothstep(0.25, 0.6, ATTENUATION);
#ifdef HELD
		DIFFUSE_LIGHT += held_day(n, high, LIGHT_COLOR, sun);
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
