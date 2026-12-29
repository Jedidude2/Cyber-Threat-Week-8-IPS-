class_name DryingRack
extends Bench
## Six pegs for fish and seaweed. Sun and wind dry them for free, rain wets them again, and the smoke of a lit grill close by
## turns fish into smoked fish.

const SUN := 170.0 ## seconds to dry in full sun
const SMOKE := 100.0 ## and in the smoke of a grill
const RAIN := 80.0 ## seconds of hard rain to soak it through again
const REACH := 2.4 ## how close the grill has to be
const HANGS: Array[StringName] = [&"raw_fish", &"seaweed"]

var pegs: Array[Dictionary] = [{}, {}, {}, {}, {}, {}] ## {"kind", "dry" 0 to 1, "smoke" how much of that was smoke}

var _until_look := 0.0
var _roofed := false
var _smoky := false
var _food: Array[Dictionary] = []


func _ready() -> void:
	for i in pegs.size():
		var here := {}
		for m: MeshInstance3D in get_node("Pegs/Peg%d" % (i + 1)).get_children():
			m.material_override = m.material_override.duplicate()
			here[StringName(m.name)] = m
		_food.append(here)
	_show()


## How much drier things get in a second, from the sun and the wind. Below 0 it rains on them.
func pace() -> float:
	if Weather.rain > 0.08 and not _roofed:
		return -Weather.rain / RAIN
	var blows := clampf(Weather.wind.length() / 6.0, 0.0, 1.5)
	return Weather.daylight * (0.70 + 0.30 * blows) / SUN + 0.18 * blows / SUN


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 1.0
		_roofed = Weather.rain > 0.08 and is_sheltered()
		_smoky = _grill_smokes()
	var by_air := pace()
	for i in pegs.size():
		var p := pegs[i]
		if p.is_empty():
			continue
		var before: float = p.dry
		if _smoky and p.kind == &"raw_fish":
			var more := delta / SMOKE
			p.smoke = minf(p.smoke + more, 1.0)
			p.dry = clampf(p.dry + more, 0.0, 1.0)
		else:
			p.dry = clampf(p.dry + by_air * delta, 0.0, 1.0)
		if before < 1.0 and p.dry >= 1.0:
			WorldSounds.play_at(&"ready", (get_node("Pegs/Peg%d" % (i + 1)) as Node3D).global_position, -18.0)
		_show_peg(i)


func _process(_delta: float) -> void: # they swing in the wind
	var t := Time.get_ticks_msec() * 0.001
	var push := clampf(Weather.wind.length() / 7.0, 0.1, 1.6)
	for i in pegs.size():
		if not pegs[i].is_empty():
			var n := get_node("Pegs/Peg%d" % (i + 1)) as Node3D
			n.rotation.x = push * (0.05 + 0.07 * sin(t * 1.9 + i * 0.7))
			n.rotation.z = push * 0.04 * sin(t * 1.3 + i * 1.9)


func _grill_smokes() -> bool:
	for t: Node in get_tree().get_nodes_in_group(&"things"):
		if t is Grill and (t as Grill).lit and (t as Grill).global_position.distance_to(global_position) < REACH:
			return true
	return false


func gives(p: Dictionary) -> StringName:
	if p.dry < 1.0:
		return p.kind
	if p.kind == &"seaweed":
		return &"dried_seaweed"
	return &"smoked_fish" if p.smoke > 0.5 else &"dried_fish"


# ---------------------------------------------------------------- hands on

func prompt_at(part: StringName, who: Player) -> String:
	var ready_ones := pegs.reduce(func(n: int, p: Dictionary) -> int: return n + int(not p.is_empty() and p.dry >= 1.0), 0) as int
	if ready_ones > 0:
		return "Take down what is dry   (%d)" % ready_ones
	var options := at_hand(who, {&"raw_fish": 1, &"seaweed": 1})
	var kind := choice(part, who, options)
	if kind != &"" and _free() >= 0:
		return "Hang up %s%s" % ["a raw fish" if kind == &"raw_fish" else "some seaweed", or_else(kind, who, options)]
	if _free() >= 0 and not who.pockets.fish.is_empty():
		return "Cut up your %s to dry" % Grill._name_of(who.pockets.fish.back())
	var next := _next()
	if next < 0:
		return "Raw fish and seaweed hang here"
	if _smoky and pegs[next].kind == &"raw_fish":
		return "In the smoke, done in %s" % long((1.0 - pegs[next].dry) * SMOKE)
	var by := pace()
	if by <= 0.0:
		return "The rain is wetting it" if by < 0.0 else "Nothing dries without sun or wind"
	return "Drying, about %s to go" % long((1.0 - pegs[next].dry) / by)


func use_at(part: StringName, who: Player) -> void:
	var took := false
	for i in pegs.size():
		if not pegs[i].is_empty() and pegs[i].dry >= 1.0:
			if hand_over(who, gives(pegs[i]), 1) > 0:
				who.say("You have no room for more", 2.5)
				break
			pegs[i] = {}
			_show_peg(i)
			took = true
	if took:
		who.sounds.play("item_move", -16.0)
		return
	var kind := choice(part, who, at_hand(who, {&"raw_fish": 1, &"seaweed": 1}))
	if kind == &"" and _free() >= 0 and Grill.cut_up(who, 0.6):
		kind = &"raw_fish"
	if kind == &"" or _free() < 0 or not who.pockets.pay({kind: 1}):
		who.sounds.play("cant", -20.0)
		return
	var at := _free()
	pegs[at] = {"kind": kind, "dry": 0.0, "smoke": 0.0}
	_show_peg(at)
	WorldSounds.play_at(&"fish_flop" if kind == &"raw_fish" else &"leaves", (get_node("Pegs/Peg%d" % (at + 1)) as Node3D).global_position, -23.0, 1.3)
	who.controls.rumble(0.08, 0.0, 0.06)


func _free() -> int:
	for i in [2, 3, 1, 4, 0, 5]: # from the middle out, which looks better half full
		if pegs[i].is_empty():
			return i
	return -1


## The one that will be dry first.
func _next() -> int:
	var best := -1
	for i in pegs.size():
		if not pegs[i].is_empty() and (best < 0 or pegs[i].dry > pegs[best].dry):
			best = i
	return best


func _show() -> void:
	for i in pegs.size():
		_show_peg(i)


func _show_peg(i: int) -> void:
	var p := pegs[i]
	var shown := &""
	if not p.is_empty():
		shown = &"Fish" if p.kind == &"raw_fish" else (&"Dry" if p.dry >= 1.0 else &"Weed")
	for part: StringName in _food[i]:
		var m: MeshInstance3D = _food[i][part]
		m.visible = part == shown
		if m.visible and part != &"Dry":
			var paint := m.material_override as ShaderMaterial
			paint.set_shader_parameter(&"done", p.dry * (1.0 if part == &"Fish" else 0.85))
			if part == &"Fish":
				var smoked := clampf(p.smoke * 2.0, 0.0, 1.0)
				paint.set_shader_parameter(&"ready", Color(0.86, 0.68, 0.42).lerp(Color(0.60, 0.25, 0.07), smoked))


# ---------------------------------------------------------------- keeping it

func contents() -> Dictionary:
	var out := {}
	for p in pegs:
		if not p.is_empty():
			out[gives(p)] = int(out.get(gives(p), 0)) + 1
	return out


func pack() -> Dictionary:
	return {"pegs": pegs.map(func(p: Dictionary) -> Dictionary: return {} if p.is_empty() else {"kind": p.kind, "dry": snappedf(p.dry, 0.001), "smoke": snappedf(p.smoke, 0.001)})}


func unpack(d: Dictionary) -> void:
	var all := Saves.list(d, "pegs")
	for i in pegs.size():
		pegs[i] = {}
		if i < all.size() and all[i] is Dictionary and StringName(Saves.word(all[i], "kind")) in HANGS:
			pegs[i] = {"kind": StringName(Saves.word(all[i], "kind")), "dry": Saves.number(all[i], "dry", 0.0, 0.0, 1.0), "smoke": Saves.number(all[i], "smoke", 0.0, 0.0, 1.0)}
	_show()
