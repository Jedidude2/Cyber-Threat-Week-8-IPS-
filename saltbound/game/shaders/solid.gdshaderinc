// Everything solid: timber, steel, rope, rock. The ink lines and paint are already in the texture.
// surface.gdshader is for things in the world, held.gdshader for what is in your hands and wet.gdshader for a spear in the water.

#include "ink.gdshaderinc"
#ifdef WET
#include "bend.gdshaderinc"
#endif

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 1.0;
uniform float hatching : hint_range(0.0, 1.0) = 0.5;
uniform float hatch_gap = 0.035;
uniform float shine : hint_range(0.0, 1.0) = 0.0;
#ifdef PEOPLE // the colour of the mesh says which of a person's own colours goes over the picture: red is skin, green cloth, blue leather
uniform vec4 skin : source_color = vec4(1.0);
uniform vec4 cloth : source_color = vec4(1.0);
uniform vec4 leather : source_color = vec4(1.0);
uniform float picture_size = 0.42; // how many metres the picture covers, so pen strokes stay where they are as the skin bends
#endif

#ifdef FOLK // the people of the town have every colour in the mesh and three pictures under them
#include "folk.gdshaderinc"
#endif

#ifdef STOPS_AT_WOOD
uniform vec4 wood_at = vec4(0.0, 0.0, 1.0, 1000.0); // for the axe, see axe_held.gdshader
#endif

varying vec3 spot;
varying vec3 facing;
varying float high;

void vertex() {
	spot = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
#ifdef BENDS
	bend_it(VERTEX, NORMAL); // a fishing rod, see rod_bend.gdshaderinc
#endif
#ifdef PEOPLE
	spot = vec3(UV * picture_size, 0.0);
	facing = vec3(0.0, 0.0, 1.0);
#endif
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef HELD
	// Drawn at a third of the distance and a third of the size, which looks the same but never pokes through a wall.
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.33, 1.0);
#endif
#ifdef WET
	if (PROJECTION_MATRIX[3][3] < 0.5) { // not for the sun's shadows
		VERTEX = bend_light(VERTEX, MODEL_MATRIX, CAMERA_POSITION_WORLD);
	}
#endif
}

void fragment() {
#ifdef STOPS_AT_WOOD
	if (dot(VERTEX, wood_at.xyz) > wood_at.w) {
		discard;
	}
#endif
#ifdef FOLK
	float folk_glow;
	vec3 c = folk_paint(UV, UV2, COLOR, folk_glow);
#else
	vec3 c = paint_in(texture(picture, UV * texture_scale).rgb) * paint_in(tint.rgb);
#endif
#ifdef PEOPLE
#ifndef FOLK
	c *= COLOR.r * paint_in(skin.rgb) + COLOR.g * paint_in(cloth.rgb) + COLOR.b * paint_in(leather.rgb) + max(1.0 - COLOR.r - COLOR.g - COLOR.b, 0.0);
#endif
	// the pen that draws round everything can't see where one finger lies on another, so ink the edge where the skin turns away
	float turned = max(dot(NORMAL, VIEW), 0.0);
	c *= smoothstep(0.7, 1.9, turned / max(fwidth(turned), 0.0001)) * 0.92 + 0.08;
#ifndef HELD // your own left arm is the right one in a mirror, where front and back change places
	c *= FRONT_FACING ? 1.0 : 0.10; // it is dark inside clothes
#endif
#else
	c *= COLOR.rgb;
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(spot, facing, hatch_gap);
	ALBEDO = paint_out(ink_wet(c, n));
	ROUGHNESS = 1.0;
#ifdef FOLK
	EMISSION = paint_out(vec3(1.0, 0.62, 0.24) * folk_glow);
#endif
}

#ifdef HELD
#include "held_light.gdshaderinc"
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
