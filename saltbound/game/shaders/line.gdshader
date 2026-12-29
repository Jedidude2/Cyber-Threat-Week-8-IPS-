shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// A fishing line. The mesh is a ribbon: u runs along it from the tip of the rod and v across it. It is always turned to
// whoever is looking, and never thinner than a pen can draw. scripts/fishing_line.gd says where it goes.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform vec3 from;
uniform vec3 to;
uniform float sag = 0.0; // how far the middle hangs down, in metres. Less than nothing bows it up
uniform float lie = -100.0; // it can't hang lower than this, because the water holds it up
uniform float shiver = 0.0; // a tight line sings
uniform vec3 pale : source_color = vec3(0.93, 0.95, 0.90);
uniform float pixels = 2.6; // on a screen 1080 lines high

vec3 spot(float t) {
	vec3 p = mix(from, to, t);
	p.y -= sag * 4.0 * t * (1.0 - t);
	p.y = max(p.y, min(lie, from.y));
	p.y += shiver * sin(t * 40.0 + TIME * 90.0) * t * (1.0 - t);
	return p;
}

void vertex() {
	vec4 a = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(spot(max(UV.x - 0.012, 0.0)), 1.0));
	vec4 b = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(spot(min(UV.x + 0.012, 1.0)), 1.0));
	vec3 here = (VIEW_MATRIX * vec4(spot(UV.x), 1.0)).xyz;
	vec4 c = PROJECTION_MATRIX * vec4(here, 1.0);
	vec2 way = vec2(1.0, 0.0);
	if (a.w > 0.05 && b.w > 0.05) {
		vec2 off = (b.xy / b.w - a.xy / a.w) * VIEWPORT_SIZE;
		way = length(off) > 0.0001 ? normalize(off) : way;
	}
	float wide = max(pixels * max(VIEWPORT_SIZE.y / 1080.0, 0.55), 0.0035 * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(c.w, 0.05));
	c.xy += vec2(-way.y, way.x) * (UV.y - 0.5) * wide * 2.0 / VIEWPORT_SIZE * c.w;
	VERTEX = here;
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = c;
}

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	vec3 lit = min(light_above * 1.1 + light_sun * 0.42, vec3(1.0));
	vec3 c = mix(paint_in(pale) * lit, vec3(0.004, 0.006, 0.010), smoothstep(0.42, 0.62, across));
	ALBEDO = paint_out(c);
	ALPHA = mix(0.95, 0.62, smoothstep(0.55, 1.0, across)) * (1.0 - 0.6 * smoothstep(24.0, 60.0, -VERTEX.z));
}
