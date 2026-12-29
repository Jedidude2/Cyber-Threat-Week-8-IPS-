shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled; // you can look up the leg of a pair of shorts
// Skin and clothes, out in the world. scripts/looks.gd picks the colours. people_held.gdshader is the same for your own arms.

#define PEOPLE
#include "solid.gdshaderinc"
