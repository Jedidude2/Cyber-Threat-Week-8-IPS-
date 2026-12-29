shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// A fishing rod that somebody else is holding.

#define BENDS
#include "rod_bend.gdshaderinc"
#include "solid.gdshaderinc"
