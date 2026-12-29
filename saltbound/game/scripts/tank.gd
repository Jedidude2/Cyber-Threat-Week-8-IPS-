class_name FishTank
extends Thing
## A tank for small fish. Tanks side by side are one long tank, as many as you like, on the raft or on land.
## Each one keeps a list of its own fish, but they swim through all of them.

const ROOM := 6 ## fish for each floor piece
const WATER := AABB(Vector3(-0.75, 0.60, -0.69), Vector3(1.5, 0.67, 0.71)) ## of one piece, measured from the middle of its floor
const LEVEL := 1.29 ## height of the water
const DARK := 0.5 ## the lamps come on when there is less daylight than this

var fish: Array[Dictionary] = [] ## each {"kind", "kilos", "by"}
var look := -1 ## which plants and stones it has

var _run: Array[FishTank] = [] # all that are joined, from left to right. The first one has every fish in it
var _swimmers: Array[LiveFish] = []
var _whose: Array[Dictionary] = [] # which fish each of them is, in the same order
var _tilt := Vector2.ZERO
var _tilt_speed := Vector2.ZERO
var _stir := 0.12
var _lamp := 0.0
var _until_look := 0.0
var _until_roam := 1.0
var _hum: AudioStreamPlayer3D
var _water: ShaderMaterial
var _strip: ShaderMaterial

@onready var _left := $Left as Node3D
@onready var _right := $Right as Node3D
@onready var _light := $Light as OmniLight3D


func _enter_tree() -> void:
	add_to_group(&"tanks")
	_all_join(get_tree())


func _ready() -> void:
	_water = ($Water as MeshInstance3D).material_override.duplicate()
	for m: MeshInstance3D in [$Water, $Left/Water, $Right/Water]:
		m.material_override = _water
	_strip = ($Lamp as MeshInstance3D).material_override.duplicate()
	($Lamp as MeshInstance3D).material_override = _strip
	_light.light_energy = 0.0
	($Bubbles as CPUParticles3D).emitting = true
	if look < 0:
		look = randi() % 3
	_show_inside()


## A tank that is taken apart, or bitten away from under it, leaves its fish on the deck.
func _exit_tree() -> void:
	remove_from_group(&"tanks")
	_all_join(get_tree())
	if not is_queued_for_deletion() or has_meta(&"put_away") or fish.is_empty() or Loose.of(self) == null:
		return
	for one in fish:
		var at := Transform3D(Basis(Vector3.UP, randf() * TAU), global_position + Vector3(randf_range(-0.4, 0.4), 0.7, randf_range(-0.3, 0.3)))
		Loose.of(self).drop.call_deferred(&"big_fish", at, Vector3.UP * 1.5, {"fish": one})
	fish.clear()


func _show_inside() -> void:
	var i := 0
	for n: Node3D in $Inside.get_children():
		n.visible = i == look
		i += 1


func pack() -> Dictionary:
	return {"fish": fish.duplicate(true), "look": look}


func unpack(d: Dictionary) -> void:
	fish.clear()
	for one: Variant in Saves.list(d, "fish").slice(0, ROOM):
		var f := BigFish.read(one) if one is Dictionary else {}
		if not f.is_empty() and BigFish.is_small(f.kind):
			fish.append(f)
	look = int(Saves.number(d, "look", 0, 0, 2))
	if is_node_ready():
		_show_inside()
	if is_inside_tree():
		_all_join(get_tree())


# ---------------------------------------------------------------- one long tank

## Every tank looks for its neighbours again, once whatever is going on is over.
static func _all_join(tree: SceneTree) -> void:
	if not tree.has_meta(&"tanks_join"):
		tree.set_meta(&"tanks_join", true)
		_join_all.call_deferred(tree)


static func _join_all(tree: SceneTree) -> void:
	tree.remove_meta(&"tanks_join")
	var all := tree.get_nodes_in_group(&"tanks").filter(func(t: FishTank) -> bool: return t.is_node_ready() and not t.is_queued_for_deletion())
	for t: FishTank in all:
		if t._beside(all, -1) == null:
			var run: Array[FishTank] = [t]
			while run.size() < 64:
				var next := run[-1]._beside(all, 1)
				if next == null:
					break
				run.append(next)
			for one in run:
				one._join(run)


## The tank against this side of it, or null. -1 is the left as you look at it, and 1 the right.
func _beside(all: Array, side: int) -> FishTank:
	var to_me := global_transform.affine_inverse()
	for t: FishTank in all:
		if t != self and (to_me * t.global_position).distance_to(Vector3(side * Deck.CELL, 0.0, 0.0)) < 0.2 and global_basis.z.dot(t.global_basis.z) > 0.95:
			return t
	return null


func _join(run: Array[FishTank]) -> void:
	var same := _run == run
	_run = run
	_left.visible = run[0] == self
	_right.visible = run[-1] == self
	var place := run.find(self)
	_water.set_shader_parameter(&"along", (place - (run.size() - 1) * 0.5) * Deck.CELL)
	_water.set_shader_parameter(&"half_long", run.size() * Deck.CELL * 0.5)
	_light.visible = place % 2 == 0 # one lamp in two throws light, and that is plenty
	if place == 0:
		if _hum == null:
			_hum = WorldSounds.loop(&"tank", self, -19.0, 1.2, 7.0)
	elif _hum:
		_hum.queue_free()
		_hum = null
	_show_fish(not same)


func first() -> FishTank:
	return _run[0] if not _run.is_empty() and is_instance_valid(_run[0]) else self


## The water of the whole tank, measured from the first piece.
func water() -> AABB:
	return AABB(WATER.position + Vector3(0.05, 0.0, 0.0), WATER.size + Vector3((maxi(_run.size(), 1) - 1) * Deck.CELL - 0.10, 0.0, 0.0))


## Every fish in the whole tank.
func all_fish() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in _run:
		if is_instance_valid(t):
			out.append_array(t.fish)
	return out


## Makes sure that there is one swimmer for each fish, in the first piece.
func _show_fish(again := false) -> void:
	if first() != self:
		for f in _swimmers:
			f.queue_free()
		_swimmers.clear()
		_whose.clear()
		return
	var want := all_fish()
	for i in range(_swimmers.size() - 1, -1, -1):
		if again or not want.any(func(d: Dictionary) -> bool: return is_same(d, _whose[i])):
			_swimmers[i].queue_free()
			_swimmers.remove_at(i)
			_whose.remove_at(i)
	for one in want:
		if not _whose.any(func(d: Dictionary) -> bool: return is_same(d, one)):
			var f := LiveFish.make(one.kind, one.kilos)
			_swimmers.append(f)
			_whose.append(one)
			add_child(f)
			f.live_in(water())


# ---------------------------------------------------------------- putting them in and taking them out

func has_room() -> bool:
	return _run.any(func(t: FishTank) -> bool: return is_instance_valid(t) and t.fish.size() < ROOM)


## Puts a small living fish in. False if there is no room, or if it is far too big.
func put_fish(one: Dictionary) -> bool:
	if one.is_empty() or not BigFish.is_small(one.kind) or not has_room():
		return false
	var home := self
	if fish.size() >= ROOM:
		home = _run[_run.find_custom(func(t: FishTank) -> bool: return t.fish.size() < ROOM)]
	home.fish.append(one)
	_splash()
	var lead := first()
	lead._show_fish()
	var f := lead._swimmers[-1] # it goes in at the top, right here, and dives
	f.position = lead.to_local(to_global(Vector3(0.0, LEVEL - 0.10, WATER.get_center().z)))
	f.flee(to_global(Vector3(randf_range(-0.3, 0.3), LEVEL + 0.2, WATER.get_center().z)), 0.8)
	return true


## Takes this one out: a number in all_fish().
func take_fish(which: int) -> Dictionary:
	var all := all_fish()
	if which < 0 or which >= all.size():
		return {}
	var one := all[which]
	for t in _run:
		for i in t.fish.size():
			if is_same(t.fish[i], one):
				t.fish.remove_at(i)
				first()._show_fish()
				_splash()
				return one
	return {}


func _splash() -> void:
	for t in _run:
		t._stir = 1.0
	var at := to_global(Vector3(0.0, LEVEL + 0.03, WATER.get_center().z))
	Bits.splash(self, at, 0.35)
	WorldSounds.play_at(&"fish_splash", at, -9.0, 1.25)


## The fish somebody is looking at: a number in all_fish(), or -1 if there are none.
func looked_at(who: Player) -> int:
	var lead := first()
	var best := -1
	var most := -2.0
	var eyes := who.camera.global_transform
	for i in lead._swimmers.size():
		var near := (lead._swimmers[i].global_position - eyes.origin).normalized().dot(-eyes.basis.z)
		if near > most:
			most = near
			best = i
	if best < 0:
		return -1
	var all := all_fish()
	for i in all.size():
		if is_same(all[i], lead._whose[best]):
			return i
	return -1


## "Blue tang, 350 g, caught by you"
static func about(one: Dictionary, who: Player) -> String:
	return "%s, %s, caught by %s" % [Species.ALL[one.kind].name, Species.in_words(one.kilos), "you" if int(one.by) == who.number else "your mate"]


func prompt(who: Player) -> String:
	var thing := who.carrying
	if thing is BigFish and not (thing as BigFish).fish.is_empty():
		var one := (thing as BigFish).fish
		if not BigFish.is_small(one.kind):
			return "Far too big for a tank. It needs a pond"
		return "Put the %s in the tank" % BigFish.name_of(one) if has_room() else "The tank is full. Put another one beside it"
	if thing is FishBucket:
		var tub := thing as FishBucket
		if not tub.fish.is_empty():
			if not BigFish.is_small(tub.fish.kind):
				return "Far too big for a tank. It needs a pond"
			return "Pour the %s in" % BigFish.name_of(tub.fish) if has_room() else "The tank is full. Put another one beside it"
		var which := looked_at(who)
		if which >= 0:
			return "Scoop up the %s" % BigFish.name_of(all_fish()[which]) if tub.full else "The tub needs sea water first"
		return ""
	if thing:
		return ""
	var at := looked_at(who)
	if at < 0:
		return "An empty tank. Bring small fish home in a tub"
	return "Feed them      " + about(all_fish()[at], who)


func use(who: Player) -> void:
	var thing := who.carrying
	if thing is BigFish and not (thing as BigFish).fish.is_empty():
		if BigFish.is_small((thing as BigFish).fish.kind) and has_room():
			put_fish((thing as BigFish).take_fish())
			_thanks(who)
			Goals.tell(who, &"tank")
	elif thing is FishBucket:
		var tub := thing as FishBucket
		if not tub.fish.is_empty():
			if BigFish.is_small(tub.fish.kind) and has_room():
				put_fish(tub.take_fish())
				who.sounds.play("pour", -10.0)
				_thanks(who)
				Goals.tell(who, &"tank")
		elif tub.full and looked_at(who) >= 0:
			tub.put_fish(take_fish(looked_at(who)))
			_thanks(who)
	elif thing == null and not all_fish().is_empty():
		_feed(who)


func _thanks(who: Player) -> void:
	who.controls.rumble(0.2, 0.25, 0.1)


## A pinch of food where you are looking. They all come for it.
func _feed(who: Player) -> void:
	var eyes := who.camera.global_transform
	var here := to_local(eyes.origin - eyes.basis.z * 1.2)
	var box := water()
	var spot := to_global(Vector3(clampf(here.x, -0.6, 0.6), LEVEL - 0.03, WATER.get_center().z + 0.10))
	($Food as CPUParticles3D).global_position = spot
	($Food as CPUParticles3D).restart()
	who.sounds.play("plop", -20.0, 0.1, 1.5)
	_stir = maxf(_stir, 0.4)
	for f in first()._swimmers:
		var to := first().to_local(spot) + Vector3(randf_range(-0.22, 0.22), randf_range(-0.26, -0.10), randf_range(-0.12, 0.10))
		to.x = clampf(to.x, box.position.x + 0.1, box.end.x - 0.1)
		f.come_to(first().to_global(to), randf_range(3.0, 5.5))


## Left to themselves small fish stay where they are. Every now and then one sets off for somewhere else in the tank.
func _send_one_off(delta: float) -> void:
	_until_roam -= delta
	if _until_roam > 0.0 or _swimmers.is_empty():
		return
	_until_roam = randf_range(2.0, 6.0) / minf(_swimmers.size(), 8.0)
	var box := water().grow(-0.12)
	var to := box.position + box.size * Vector3(randf(), randf_range(0.15, 0.85), randf())
	(_swimmers.pick_random() as LiveFish).come_to(to_global(to), randf_range(4.0, 9.0))


# ---------------------------------------------------------------- water and light

func _process(delta: float) -> void:
	_stir = lerpf(_stir, 0.12, 1.0 - exp(-0.8 * delta))
	if first() == self:
		# The water wants to stay level, and swings past it like anything heavy.
		var up := global_basis.inverse() * Vector3.UP
		var want := Vector2(-up.x, -up.z) / maxf(up.y, 0.5) * 1.6
		var left := minf(delta, 0.1)
		while left > 0.0:
			var d := minf(left, 1.0 / 60.0)
			_tilt_speed += ((want - _tilt) * 22.0 - _tilt_speed * 1.5) * d
			_tilt += _tilt_speed * d
			left -= d
		_send_one_off(delta)
	_water.set_shader_parameter(&"tilt", first()._tilt)
	_water.set_shader_parameter(&"stir", _stir)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.4
		var sky := get_node_or_null(^"/root/Weather")
		_lamp = 1.0 if sky and float(sky.get(&"daylight")) < DARK else 0.0
	var now := move_toward(_light.light_energy, _lamp * 1.25, delta * 1.5)
	if now != _light.light_energy:
		_light.light_energy = now
		_water.set_shader_parameter(&"lamp", now / 1.25)
		_strip.set_shader_parameter(&"tint", Color(0.62, 0.66, 0.62).lerp(Color(2.4, 2.3, 1.9), now / 1.25))
