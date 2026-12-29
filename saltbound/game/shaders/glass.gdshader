shader_type spatial;
render_mode unshaded;

#include "colour.gdshaderinc"

// The lantern's glass. Bright in the middle when it is lit.

uniform float burn = 1.0;
uniform vec3 flame : source_color = vec3(1.0, 0.72, 0.32);
uniform vec3 cold : source_color = vec3(0.30, 0.36, 0.36);

void fragment() {
	float middle = smoothstep(0.2, 0.9, dot(NORMAL, VIEW));
	ALBEDO = paint_out(mix(paint_in(cold), mix(paint_in(flame), vec3(1.0, 0.80, 0.42), middle) * 1.35, burn));
}
