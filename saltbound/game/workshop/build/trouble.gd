extends RefCounted
## Builds what you see when the cargo itself is trouble: drops, smoke, flies, and the cloth that goes round it. Called by
## build_scenes.gd, which is "b" here. See scripts/trouble.gd and scripts/twist_cargo.gd.

const Lie := preload("res://workshop/build/loose.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Bench := preload("res://workshop/build/bench.gd")
const Stakeout := preload("res://workshop/build/stakeout.gd")


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/jobs")
	var n := Node3D.new()
	n.name = "Trouble"
	n.set_script(load("res://scripts/trouble.gd"))
	n.add_child(drip(b))
	n.add_child(Bench.stream("fumes", "Smoke", Vector3(0, 0.15, 0), 16, 3.0, Vector2(0.25, 0.60), 0.8))
	var steam: CPUParticles3D = Bench.stream("steam", "Steam", Vector3(0, 0.1, 0), 10, 1.3, Vector2(0.25, 0.55), 1.1)
	steam.one_shot = true
	steam.explosiveness = 0.6
	n.add_child(steam)
	n.add_child(Bench.stream("spark", "Embers", Vector3(0, 0.1, 0), 7, 1.1, Vector2(0.5, 1.0), 0.9))
	n.add_child(flies(b))
	n.add_child(band(b))
	n.add_child(Pieces.use_spot(b, n, Vector3.ONE, Vector3.ZERO))
	b.pack(n, "res://scenes/jobs/trouble.tscn")
	samples(b)


static func drip(b: SceneTree) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Drip"
	var drop := SphereMesh.new()
	drop.radius = 0.014
	drop.height = 0.045
	drop.radial_segments = 6
	drop.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	drop.material = b.keep(paint, "res://materials/drip.tres")
	p.mesh = b.keep(drop, "res://scenes/bits/drip.res")
	p.amount = 7
	p.lifetime = 0.55
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.2, 0.01, 0.2)
	p.direction = Vector3.DOWN
	p.spread = 4.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.2
	p.gravity = Vector3(0, -9.8, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func flies(b: SceneTree) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flies"
	var fly := QuadMesh.new()
	fly.size = Vector2(0.022, 0.016)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.06, 0.06, 0.07)
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	fly.material = b.keep(paint, "res://materials/fly.tres")
	p.mesh = b.keep(fly, "res://scenes/bits/fly.res")
	p.amount = 16
	p.lifetime = 2.2
	p.emitting = false
	p.position.y = 0.3
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.42
	p.direction = Vector3(1, 0.3, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.tangential_accel_min = -2.5
	p.tangential_accel_max = 2.5
	p.radial_accel_min = -3.0
	p.radial_accel_max = -1.0
	p.gravity = Vector3.ZERO
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## A band of cloth, one metre wide and high. trouble.gd makes it fit.
static func band(b: SceneTree) -> Node3D:
	var n := Node3D.new()
	n.name = "Wrap"
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CLOTH := Color(0.80, 0.74, 0.62)
	const N := 20
	for i in N + 1:
		var a := TAU * i / N
		var at := Vector3(clampf(cos(a) * 0.80, -0.5, 0.5), 0.0, clampf(sin(a) * 0.80, -0.5, 0.5))
		for k in 3:
			s.set_color(CLOTH if k != 1 else CLOTH * 0.86)
			s.set_uv(Vector2(i * 0.12, k * 0.2))
			s.set_normal(Vector3(cos(a), 0, sin(a)))
			s.add_vertex(at * (1.03 if k == 1 else 1.0) + Vector3.UP * (float([-0.17, 0.0, 0.17][k]) + 0.025 * sin(a * 3.0 + k)))
	for i in N:
		for k in 2:
			var a := i * 3 + k
			for one: int in [a, a + 3, a + 1, a + 1, a + 3, a + 4]:
				s.add_index(one)
	var m := MeshInstance3D.new()
	m.name = "Cloth"
	m.mesh = b.keep(s.commit(), "res://scenes/bits/wrap.res")
	m.material_override = b.paint["fabric"]
	n.add_child(m)
	return n


## What Pip wants from the bottom of the sea, a day old.
static func samples(b: SceneTree) -> void:
	const SIZE := Vector3(0.36, 0.38, 0.36)
	var c: RigidBody3D = Lie.thing(b, "CargoSamples", "cargo", SIZE, 0.55)
	c.set("title", "bucket of samples")
	c.set("inside", "mud, weed and something with legs")
	c.set("slows", 0.08)
	c.set("rattle", &"splash_small")
	Bench.show(b, c, "bucket", "bucket", "Bucket", Vector3(0, -0.19, 0))
	Bench.show(b, c, "heap_of_sand", "goods", "Mud", Vector3(0, 0.03, 0), Vector3.ZERO, 0.9)
	c.add_child(b.box_shape("Shape", SIZE, Vector3.ZERO))
	c.add_child(Stakeout.reach(b, c, SIZE))
	b.pack(c, "res://scenes/loose/cargo_samples.tscn")
