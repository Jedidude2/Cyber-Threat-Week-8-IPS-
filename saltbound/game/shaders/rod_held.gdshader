shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The fishing rod in your own hands.

#define HELD
#define BENDS
#include "rod_bend.gdshaderinc"
#include "solid.gdshaderinc"
