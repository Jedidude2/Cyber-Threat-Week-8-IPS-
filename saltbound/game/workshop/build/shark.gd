extends RefCounted
## Builds the shark: its body, and the white water behind its fin. Called by build_scenes.gd, which is "b" here.

static func make(b: SceneTree) -> void:
	var s := Node3D.new()
	s.name = "Shark"
	s.set_script(load("res://scripts/shark.gd"))
	s.position = Vector3(30, -8, 30)
	var body: MeshInstance3D = b.shown("shark", "shark", "Body")
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = 0.8 # the tail swings further than the mesh knows
	s.add_child(body)
	for i in 3:
		var pilot: MeshInstance3D = b.shown("pilot_fish", "pilot_fish", "Pilot%d" % (i + 1))
		pilot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pilot.visibility_range_end = 30.0
		s.add_child(pilot)
	var foam := ShaderMaterial.new()
	foam.shader = load("res://shaders/wake.gdshader")
	foam.render_priority = 5 # after the water
	var wake := MeshInstance3D.new()
	wake.name = "Wake"
	wake.mesh = b.keep(wake_mesh(), "res://scenes/bits/wake.res")
	wake.material_override = b.keep(foam, "res://materials/wake.tres")
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.position.z = -0.42
	s.add_child(wake)
	b.pack(s, "res://scenes/shark.tscn")


## Two strokes that open out behind the fin, and a patch round the body for when the water churns.
## shaders/wake.gdshader lays it on the waves and draws the foam.
static func wake_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for side: float in [-1.0, 1.0]:
		const STEPS := 14
		for i in STEPS + 1:
			var t := float(i) / STEPS
			var back := 3.4 * t * t + 0.5 * t
			var middle := side * (0.03 + 0.34 * pow(back, 0.80))
			var wide := 0.055 + 0.20 * t
			for v: float in [0.0, 1.0]:
				s.set_normal(Vector3.UP)
				s.set_uv(Vector2(t, v))
				s.set_uv2(Vector2.ZERO)
				s.add_vertex(Vector3(middle + (v - 0.5) * wide * 2.0, 0.0, back))
		for i in STEPS:
			for k: int in [0, 1, 2, 2, 1, 3]:
				s.add_index(count + i * 2 + k)
		count += (STEPS + 1) * 2
	const RINGS := 6
	const ROUND := 20
	for i in RINGS + 1:
		var r := float(i) / RINGS
		for k in ROUND:
			var a := TAU * k / ROUND
			var at := Vector3(sin(a) * 1.05 * r, 0.0, cos(a) * 1.95 * r + 0.25)
			s.set_normal(Vector3.UP)
			s.set_uv(Vector2(at.x, at.z))
			s.set_uv2(Vector2(1.0, r))
			s.add_vertex(at)
	for i in RINGS:
		for k in ROUND:
			var a := count + i * ROUND + k
			var b := count + i * ROUND + (k + 1) % ROUND
			for n: int in [a, b, a + ROUND, a + ROUND, b, b + ROUND]:
				s.add_index(n)
	return s.commit()
