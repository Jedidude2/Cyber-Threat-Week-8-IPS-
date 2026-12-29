shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The axe in your hands. Whatever has gone into the wood is left out: everything past "wood_at", a plane measured from the eyes.

#define HELD
#define STOPS_AT_WOOD
#include "solid.gdshaderinc"
