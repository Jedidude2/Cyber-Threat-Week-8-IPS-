shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
stencil_mode read, compare_equal, 1; // only where foliage.gdshader left its mark
// A lighter pen for leaves, for the browser version. The full version does this in outline.gdshader.

#define ONLY_LEAVES
#include "pen.gdshaderinc"
