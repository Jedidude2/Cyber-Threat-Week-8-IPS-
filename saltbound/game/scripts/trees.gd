class_name Trees
extends Node3D
## Looks after everything that grows on the islands and can be taken: palms, their stumps and what comes up after them, loose
## stones, sticks and flax. It keeps the hours for them, makes the noise when a tree lands, and saves the lot.
## Get it from anywhere with  Trees.of(node)

const KEPT_AS := "trees"
const SHAKES := 34.0 ## metres from a landing tree that you can feel it
const HOUR := 60.0 ## seconds in an hour of the game, if there is no weather to ask. A day is 24 minutes

@onready var litter: Litter = $Litter

var hours := 0.0 ## since this game began

var _until := 0.0
var _last := -1.0


static func of(node: Node) -> Trees:
	return node.get_tree().get_first_node_in_group(&"trees_home") as Trees


func _enter_tree() -> void:
	add_to_group(&"trees_home")
	add_to_group(&"kept")


func palms() -> Array[Palm]:
	var out: Array[Palm] = []
	out.assign(get_tree().get_nodes_in_group(&"palms"))
	return out


func forage() -> Array[Forage]:
	var out: Array[Forage] = []
	out.assign(get_tree().get_nodes_in_group(&"forage"))
	return out


func trunks() -> Array[FallenTrunk]:
	var out: Array[FallenTrunk] = []
	for n in get_tree().get_nodes_in_group(&"trunks"):
		if not n.is_queued_for_deletion():
			out.append(n as FallenTrunk)
	return out


# ---------------------------------------------------------------- time

func _physics_process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = 1.0
	var weather := get_node_or_null(^"/root/Weather")
	var by := 1.0 / HOUR
	if weather and weather.get(&"hour") != null and weather.get(&"day") != null:
		var now: float = float(weather.get(&"day")) * 24.0 + float(weather.get(&"hour"))
		by = clampf(now - _last, 0.0, 24.0) if _last >= 0.0 else 0.0
		_last = now
	if by > 0.0:
		pass_hours(by)


## Everything gets this much older.
func pass_hours(by: float) -> void:
	hours += by
	for p in palms():
		p.grow(by)
	for f in forage():
		f.grow(by)
	if Loose.of(self):
		for thing in Loose.of(self).all():
			if thing is Handful:
				(thing as Handful).age(by)


# ---------------------------------------------------------------- a tree comes down

## Calls this for everybody within reach, with how close they are: 1 is right beside it, 0 is as far as it goes.
func everyone_near(at: Vector3, reach: float, what: Callable) -> void:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var close := 1.0 - clampf(p.global_position.distance_to(at) / reach, 0.0, 1.0)
		if close > 0.0:
			what.call(p, close)


## The last blow has been struck: a crack, and then a breath of nothing.
func fell_one(palm: Palm, who: Player) -> void:
	var at := palm.to_global(palm.line.at(palm.broke_at))
	var way := (palm.global_basis * palm.fell).normalized()
	WorldSounds.play_at(&"tree_crack", at, -1.0)
	litter.chips(at, -way, 14, 1.25)
	var trunk := FallenTrunk.new()
	add_child(trunk)
	trunk.start(palm, who)
	palm.become_stump()
	everyone_near(at, 14.0, func(p: Player, close: float) -> void:
		p.shake(0.55 * close)
		Feel.play(p, &"crack", close))
	_startle(at)


## It starts to move. This sound is loudest about two seconds in, which is when the tree lands.
func start_of_fall(trunk: FallenTrunk) -> void:
	WorldSounds.play_at(&"tree_fall", trunk.to_global(trunk.line.at(trunk.high * 0.6)), -2.0)


func _startle(at: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"birds"):
		if n.has_method(&"startle"):
			n.call(&"startle", at, 60.0)


## It has hit the ground, or the sea, or somebody's raft.
func landed(trunk: FallenTrunk, fast: Vector3) -> void:
	var hard := clampf(fast.length() / 9.0, 0.4, 1.2)
	var a := trunk.to_global(trunk.line.at(trunk.low))
	var b := trunk.tip()
	var middle := a.lerp(b, 0.65)
	WorldSounds.play_at(&"tree_thump", middle, 1.0 + 2.0 * hard)
	WorldSounds.play_at(&"leaves", b, -6.0)
	var way := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var side := way.cross(Vector3.UP)
	var ship := Drift.of(self).ship if Drift.of(self) else null
	var on_ship := false
	for i in 9:
		var p := a.lerp(b, 0.25 + 0.75 * i / 8.0)
		if ship and ship.is_over_deck(p):
			if not on_ship:
				on_ship = true
				ship.thump(p, 16.0)
				WorldSounds.play_at(&"break", p, -5.0, 0.8)
			litter.chips(p, Vector3.UP, 5, 1.0)
			continue
		var wet := Sea.height_at(p.x, p.z)
		var ground := litter.ground_under(p + Vector3.UP * 1.5)[0] as Vector3
		if wet > ground.y + 0.12:
			Bits.splash(self, Vector3(p.x, wet, p.z), 1.5 + hard)
			if i % 3 == 0:
				WorldSounds.play_at(&"splash_big", Vector3(p.x, wet, p.z), -4.0)
		else:
			for s: float in [-1.0, 1.0]:
				litter.sand(ground + side * s * 0.12, 5, 0.9 + 0.5 * hard, side * s * 0.9)
	litter.sand(litter.ground_under(b + Vector3.UP)[0], 12, 1.6)
	litter.leaves(b + Vector3.UP * 0.7, 40, 1.9, Vector3.UP * 2.6 + way * 1.6)
	for i in mini(trunk.nuts, randi_range(1, 2)): # and a coconut or two rolls away
		var out := (way * randf_range(0.6, 1.0) + side * randf_range(-1.0, 1.0)).normalized()
		Loose.of(self).drop(&"coconut", Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), b + out * 0.5 + Vector3.UP * 0.45), out * randf_range(1.4, 2.8) + Vector3.UP * randf_range(1.2, 2.2))
		trunk.lose_a_nut()
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var along := Geometry3D.get_closest_point_to_segment(p.global_position, a, b)
		var near := 1.0 - clampf(p.global_position.distance_to(along) / SHAKES, 0.0, 1.0)
		near *= near
		if near > 0.01:
			p.shake(1.15 * near)
			Feel.play(p, &"thud", 0.25 + 0.75 * near)
			if Flinch.of(p) and not Flinch.of(p).is_flat(): # the ground jumps under you
				Flinch.of(p).kick(Vector3(1.5, 0.0, randf_range(-0.5, 0.5)) * near)
	_brush(a, b)
	_startle(middle)


## Grass and ferns under it are pressed flat, away from its middle. They come up again by themselves in the next game.
func _brush(a: Vector3, b: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"palms"):
		var plants := n.get_parent().get_parent().get_node_or_null(^"Plants") if n.get_parent() and n.get_parent().get_parent() else null
		if plants == null:
			continue
		for m in plants.get_children():
			if m is MultiMeshInstance3D:
				_brush_patch(m as MultiMeshInstance3D, a, b)
		return


func _brush_patch(m: MultiMeshInstance3D, a: Vector3, b: Vector3) -> void:
	var box := m.global_transform * m.get_aabb()
	if not box.grow(1.2).intersects_segment(a, b):
		return
	var many := m.multimesh
	if many.resource_path != "": # its own copy, so the island is whole again in the next game
		many = many.duplicate() as MultiMesh
		m.multimesh = many
	var back := m.global_transform.affine_inverse()
	for i in many.instance_count:
		var t := many.get_instance_transform(i)
		var p := m.global_transform * t.origin
		var near := Geometry3D.get_closest_point_to_segment(p, a, b)
		var off := Vector3(p.x - near.x, 0.0, p.z - near.z)
		var reach := 0.45 + 1.1 * smoothstep(0.75, 1.0, near.distance_to(a) / maxf(a.distance_to(b), 0.1))
		if off.length() > reach or absf(p.y - near.y) > 1.6:
			continue
		var out := off.normalized() if off.length() > 0.05 else (b - a).cross(Vector3.UP).normalized()
		var flat := 1.0 - smoothstep(reach * 0.6, reach, off.length())
		var turn := Basis(Vector3.UP.cross(out).normalized(), 1.15 * flat)
		many.set_instance_transform(i, back * Transform3D(turn * (m.global_basis * t.basis).scaled_local(Vector3(1.0, 1.0 - 0.45 * flat, 1.0)), p))


# ---------------------------------------------------------------- everything that isn't an axe

## Something that can't cut wood hits a tree: a dull tap, and nothing else. True if there was a tree there.
static func tap(who: Player, reach := 2.6) -> bool:
	var from := who.camera.global_position
	var look := -who.camera.global_basis.z
	for n in who.get_tree().get_nodes_in_group(&"choppable"):
		if n is Forage:
			continue
		var hit: Dictionary = n.call(&"axe_finds", from, look, reach, 0.05)
		if not hit.is_empty():
			WorldSounds.play_at(&"knock", hit.at, -17.0, 0.62)
			who.controls.rumble(0.2, 0.0, 0.05)
			return true
	return false


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var trees := {}
	for p in palms():
		var d := p.pack()
		if not d.is_empty():
			trees[_name_of(p)] = d
	var picked := {}
	for f in forage():
		var d := f.pack()
		if not d.is_empty():
			picked[_name_of(f)] = d
	return {"palms": trees, "down": trunks().map(func(t: FallenTrunk) -> Dictionary: return t.pack()), "picked": picked}


func unpack(d: Dictionary) -> void:
	for t in trunks():
		t.queue_free()
	for p in palms():
		p.unpack(Saves.part(Saves.part(d, "palms"), _name_of(p)))
	for f in forage():
		f.unpack(Saves.part(Saves.part(d, "picked"), _name_of(f)))
	if not Saves.list(d, "down").is_empty():
		_logs_again.call_deferred(Saves.list(d, "down").slice(0, 12)) # once loose.gd has put its own things back


static func _name_of(n: Node) -> String:
	return "%s/%s" % [n.get_parent().get_parent().name if n.get_parent() and n.get_parent().get_parent() else "", n.name]


## A palm that was down when the game was saved comes back as its logs.
func _logs_again(down: Array) -> void:
	var home := Loose.of(self)
	for one: Variant in down:
		if not one is Dictionary:
			continue
		for l: Variant in Saves.list(one, "logs").slice(0, 6):
			if l is Dictionary:
				home.drop(&"log", Loose._place(Saves.list(l, "at"), 900.0), Vector3.ZERO, l)
		var at := Saves.list(one, "leaves")
		if at.size() >= 3:
			var spot := Loose._place(at, 900.0).origin
			for i in FallenTrunk.FRONDS:
				var a := TAU * i / FallenTrunk.FRONDS
				home.drop(&"palm_leaf", Transform3D(Basis(Vector3.UP, -a), spot + Vector3(cos(a), 0.3 + 0.08 * i, sin(a)) * 0.7))
