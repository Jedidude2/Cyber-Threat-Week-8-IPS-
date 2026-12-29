// Water bends light. From the air, anything under water looks about a quarter less deep than it is, so you have to aim
// under a fish to hit it. This gives a corner of something its place as it seems to whoever is looking, so it is right in
// both halves of a split screen. The game itself always reckons with the real place.
//
//   #include "bend.gdshaderinc"
//   if (PROJECTION_MATRIX[3][3] < 0.5) {     // the sun's shadows are drawn from the sun, which has no eyes
//       p = bend_light(p, MODEL_MATRIX, CAMERA_POSITION_WORLD);     in vertex(), after everything else has moved p
//   }
//
// p is in the thing's own space, and so is the answer.

#include "waves.gdshaderinc"

const float SEEMS = 0.75; // how deep it looks, for each metre that it is

vec3 bend_light(vec3 p, mat4 model, vec3 eye) {
	vec3 n;
	float out_of_it = smoothstep(0.0, 0.12, eye.y - sea_move(eye.xz, 0.0, n).y); // your eyes come out of the water bit by bit
	if (out_of_it <= 0.0) {
		return p;
	}
	vec3 middle = model[3].xyz;
	float deep = sea_move(middle.xz, distance(middle, eye), n).y - (model * vec4(p, 1.0)).y;
	vec3 up = vec3(0.0, max(deep, 0.0) * (1.0 - SEEMS) * out_of_it, 0.0);
	return p + vec3(dot(model[0].xyz, up) / dot(model[0].xyz, model[0].xyz), dot(model[1].xyz, up) / dot(model[1].xyz, model[1].xyz), dot(model[2].xyz, up) / dot(model[2].xyz, model[2].xyz));
}
