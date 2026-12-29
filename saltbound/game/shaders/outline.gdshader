shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
stencil_mode read, compare_not_equal, 1; // leaves are left to outline_leaves.gdshader
#endif
// The pen. A sheet across the whole screen that finds edges and inks them.

#include "pen.gdshaderinc"
