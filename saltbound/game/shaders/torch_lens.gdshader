shader_type spatial;
render_mode unshaded, shadows_disabled;
// The glass of a head torch: a pale dish by day, and too bright to look at when it is on.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

instance uniform float lit = 0.0;

void fragment() {
	vec3 dull = vec3(0.62, 0.66, 0.64) * (light_above + light_sun * 0.35);
	ALBEDO = paint_out(mix(dull, vec3(1.0, 0.90, 0.68), lit));
}
