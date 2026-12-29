shader_type spatial;
render_mode unshaded, shadows_disabled;
// Drops of water thrown up by a splash. White by day, and cold light at night.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);

void fragment() {
	ALBEDO = paint_out(hour_foam(paint_in(foam)) * (1.0 + 0.5 * night.y));
}
