shader_type canvas_item;
// A drawing on a page of the log book.

#include "sketch.gdshaderinc"

void fragment() {
	COLOR = vec4(sketch(UV, vec3(0.95, 0.92, 0.83)), 1.0);
}
