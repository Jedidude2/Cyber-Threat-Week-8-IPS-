shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// surface.gdshader for a thing that goes in and out of the water while people look at it, like a spear. From above, the part
// under water seems less deep than it is. See bend.gdshaderinc.

#define WET
#include "solid.gdshaderinc"
