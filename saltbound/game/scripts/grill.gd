class_name Grill
extends Bench
## A ring of stones with a fire in it and a grate on top. Four things cook side by side, and a pot at the back makes stew.
## Food says when it is ready by its colour, its smell (steam) and a sound. Leave it too long and it turns to coal.

const COOK := 25.0 ## seconds until something is done
const BURN := 40.0 ## how much longer it can lie there before it is burnt
const FUEL: Dictionary[StringName, float] = {&"charcoal": 180.0, &"timber": 60.0} ## seconds of fire in one of each
const MOST_FUEL := 6 ## pieces that fit
const COOKED: Dictionary[StringName, StringName] = {&"raw_fish": &"grilled_fish", &"crab_meat": &"grilled_crab"}
const STEW: Dictionary[StringName, int] = {&"raw_fish": 2, &"seaweed": 1, &"coconut": 1} ## what goes in the pot
const STEW_TIME := 35.0
const BOWLS := 2 ## and how many people it feeds

var lit := false
var heat := 0.0 ## 0 to 1. It takes a moment for the grate to get hot
var fuel: Array[Dictionary] = [] ## {"kind", "left"}, the one that burns now is first
var places: Array[Dictionary] = [{}, {}, {}, {}] ## {"kind", "time"}
var pot: Dictionary[StringName, int] = {} ## what is in it so far
var stew := 0.0 ## seconds it has been cooking
var bowls := 0 ## ready to eat

var _wet := 0.0
var _until_look := 0.0
var _sizzle: AudioStreamPlayer3D
var _bubbles: AudioStreamPlayer3D
var _food: Array[Dictionary] = [] # for each place: kind -> MeshInstance3D
var _said: Array[int] = [0, 0, 0, 0] # 1 once it has said it is ready, 2 once it is burnt

@onready var fire: Fire = $Fire
@onready var _coals: MeshInstance3D = $Coals
@onready var _logs: Node3D = $Logs
@onready var _soup: Node3D = $Pot/Soup
@onready var _lid: Node3D = $Pot/Lid
@onready var _steam: CPUParticles3D = $Pot/Steam


func _ready() -> void:
	_coals.material_override = _coals.material_override.duplicate()
	for i in places.size():
		var here := {}
		for m: MeshInstance3D in get_node("Food/Place%d" % (i + 1)).get_children():
			m.material_override = m.material_override.duplicate()
			here[StringName(m.name)] = m
		_food.append(here)
	_show()


# ---------------------------------------------------------------- burning and cooking

func fuel_left() -> float:
	var t := 0.0
	for f in fuel:
		t += f.left
	return t


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 1.5
		_wet = 0.0 if Weather.rain < 0.05 or is_sheltered() else Weather.rain
	if lit:
		fuel[0].left -= delta * (1.0 + 0.5 * _wet)
		if fuel[0].left <= 0.0:
			fuel.remove_at(0)
			_show_fuel()
			if fuel.is_empty():
				lit = false
				WorldSounds.play_at(&"quench", global_position, -24.0, 0.8)
				Fire.steam(self, global_position + global_basis * Vector3(0, 0.35, -0.28), 0.9, "fumes")
	heat = move_toward(heat, (1.0 - 0.45 * _wet) if lit else 0.0, delta / 3.0)
	var cooking := 0
	for i in places.size():
		if places[i].is_empty():
			continue
		if heat > 0.05:
			places[i].time += delta * heat
			cooking += 1
			_check(i)
		_show_place(i)
	if _pot_is_full():
		if heat > 0.05:
			stew += delta * heat
		if stew >= STEW_TIME:
			pot.clear()
			stew = 0.0
			bowls = BOWLS
			_ready_now(_lid.global_position)
	_show_pot()
	fire.burning = (0.35 + 0.55 * clampf(fuel_left() / 60.0, 0.0, 1.0)) * (1.0 - 0.4 * _wet) if lit else 0.0
	(_coals.material_override as ShaderMaterial).set_shader_parameter(&"heat", heat * (0.62 + 0.06 * sin(Time.get_ticks_msec() * 0.004)))
	_sizzle = _sound(_sizzle, &"sizzle", cooking > 0, -17.0 + 2.0 * cooking)
	_bubbles = _sound(_bubbles, &"bubbling", _pot_is_full() and heat > 0.3 and stew > 4.0, -16.0)


func _check(i: int) -> void:
	var where := (get_node("Food/Place%d" % (i + 1)) as Node3D).global_position
	if places[i].time >= COOK and _said[i] < 1:
		_said[i] = 1
		_ready_now(where)
	elif places[i].time >= COOK + BURN and _said[i] < 2:
		_said[i] = 2
		WorldSounds.play_at(&"quench", where, -26.0, 1.3)
		Fire.steam(self, where, 0.8, "fumes")


## You hear it, and you see the steam that you would smell.
func _ready_now(where: Vector3) -> void:
	WorldSounds.play_at(&"ready", where, -13.0)
	Fire.steam(self, where + Vector3.UP * 0.05, 0.6)


func _sound(now: AudioStreamPlayer3D, kind: StringName, on: bool, loud: float) -> AudioStreamPlayer3D:
	if on and now == null:
		now = WorldSounds.loop(kind, self, loud, 2.5, 18.0)
	elif not on and now:
		now.queue_free()
		return null
	if now:
		now.volume_db = loud
	return now


# ---------------------------------------------------------------- hands on

func prompt_at(part: StringName, who: Player) -> String:
	match part:
		&"fire":
			var fits := _fuel_for(who)
			var kind := choice(part, who, fits)
			if not lit and not fuel.is_empty():
				return "Light the fire"
			if fuel.size() >= MOST_FUEL:
				return "The fire has all it can take, %s of it" % long(fuel_left())
			if kind == &"":
				return ("Burns for another %s" % long(fuel_left())) if lit else "The fire needs timber or charcoal"
			return "Put %s on the fire%s%s" % [Catalogue.GOODS[kind].to_lower(), "   (%s left)" % long(fuel_left()) if lit else "", or_else(kind, who, fits)]
		&"pot":
			return _pot_prompt(who)
	var done := _count(COOK, COOK + BURN)
	var burnt := _count(COOK + BURN, 1e9)
	if done > 0:
		return "Take %s" % ("it off, it's ready" if done == 1 else "all %d off, they're ready" % done)
	if burnt > 0:
		return "Scrape off the burnt %s" % ("one" if burnt == 1 else "ones")
	var options := at_hand(who, {&"raw_fish": 1, &"crab_meat": 1})
	var food := choice(part, who, options)
	if food != &"" and _free() >= 0:
		return "Put %s on the grill%s" % ["a raw fish" if food == &"raw_fish" else "a crab claw", or_else(food, who, options)]
	if not who.pockets.fish.is_empty() and _free() >= 0:
		return "Cut up your %s for the grill" % _name_of(who.pockets.fish.back())
	var next := _until_done()
	if next > 0.0:
		return ("Ready in %s" % long(next)) if lit else "The fire is out"
	return "Raw fish and crab go on here"


func use_at(part: StringName, who: Player) -> void:
	match part:
		&"fire": _tend(who)
		&"pot": _stir(who)
		_: _turn_out(who)


func _fuel_for(who: Player) -> Array[StringName]:
	return at_hand(who, {&"charcoal": 1, &"timber": 1})


func _tend(who: Player) -> void:
	if not lit and not fuel.is_empty():
		lit = true
		WorldSounds.play_at(&"fire_light", fire.global_position, -12.0)
		who.controls.rumble(0.15, 0.05, 0.12)
		return
	var kind := choice(&"fire", who, _fuel_for(who))
	if kind == &"" or fuel.size() >= MOST_FUEL or not who.pockets.pay({kind: 1}):
		who.sounds.play("cant", -20.0)
		return
	fuel.append({"kind": kind, "left": FUEL[kind]})
	WorldSounds.play_at(&"stake" if kind == &"timber" else &"stone_drop", fire.global_position, -20.0, 1.2)
	if lit:
		Fire.sparks(self, fire.global_position, Vector3.UP, 8, 1.6)
	_show_fuel()


func _turn_out(who: Player) -> void:
	var took := false
	for i in places.size():
		if places[i].is_empty() or places[i].time < COOK:
			continue
		var burnt: bool = places[i].time >= COOK + BURN
		var gives: StringName = &"charcoal" if burnt else COOKED[places[i].kind]
		if hand_over(who, gives, 1) > 0:
			who.say("You have no room for more", 2.5)
			break
		places[i] = {}
		_said[i] = 0
		_show_place(i)
		took = true
	if took:
		who.sounds.play("item_move", -16.0)
		who.controls.rumble(0.1, 0.0, 0.08)
		return
	var at := _free()
	var kind := choice(&"grate", who, at_hand(who, {&"raw_fish": 1, &"crab_meat": 1}))
	if at < 0 or (kind == &"" and who.pockets.fish.is_empty()):
		who.sounds.play("cant", -20.0)
		return
	if kind == &"":
		if cut_up(who, 0.6):
			kind = &"raw_fish"
		else:
			return
	if not who.pockets.pay({kind: 1}):
		return
	places[at] = {"kind": kind, "time": 0.0}
	_said[at] = 0
	_show_place(at)
	WorldSounds.play_at(&"fish_flop", global_position + Vector3.UP * 0.5, -22.0, 1.3)
	if heat > 0.3:
		Fire.steam(self, (get_node("Food/Place%d" % (at + 1)) as Node3D).global_position, 0.45)


func _stir(who: Player) -> void:
	if bowls > 0:
		if hand_over(who, &"stew", 1) > 0:
			who.say("You have no room for more", 2.5)
			return
		bowls -= 1
		WorldSounds.play_at(&"pour", _soup.global_position, -18.0, 1.2)
		return
	var next := _next_for(who)
	if next == &"" or not who.pockets.pay({next: 1}):
		who.sounds.play("cant", -20.0)
		return
	pot[next] = int(pot.get(next, 0)) + 1
	WorldSounds.play_at(&"plop", _soup.global_position, -17.0, 1.2)
	Bits.splash(self, _soup.global_position, 0.12)


func _pot_prompt(who: Player) -> String:
	if bowls > 0:
		return "Ladle out a bowl of stew   (%d left)" % bowls
	if _pot_is_full():
		return ("Stew, ready in %s" % long(STEW_TIME - stew)) if lit else "The pot is full, and the fire is out"
	var next := _next_for(who)
	if next == &"":
		return "Stew takes %s" % _missing()
	return "Put %s in the pot%s" % [_one(next), "" if pot.is_empty() else "   (still needs %s)" % _missing()]


## The next thing for the pot that this person has.
func _next_for(who: Player) -> StringName:
	for kind in STEW:
		if int(pot.get(kind, 0)) < STEW[kind] and who.pockets.have(kind) > 0:
			return kind
	return &""


func _missing() -> String:
	var words: PackedStringArray = []
	for kind in STEW:
		var short: int = STEW[kind] - int(pot.get(kind, 0))
		if short > 0:
			words.append(("%d raw fish" % short) if kind == &"raw_fish" else _one(kind))
	return " and ".join([", ".join(words.slice(0, -1)), words[-1]]) if words.size() > 1 else words[0]


static func _one(kind: StringName) -> String:
	return {&"raw_fish": "a raw fish", &"seaweed": "some seaweed", &"coconut": "a coconut"}.get(kind, String(kind))


func _pot_is_full() -> bool:
	for kind in STEW:
		if int(pot.get(kind, 0)) < STEW[kind]:
			return false
	return true


func _free() -> int:
	for i in places.size():
		if places[i].is_empty():
			return i
	return -1


func _count(from: float, to: float) -> int:
	return places.reduce(func(n: int, p: Dictionary) -> int: return n + int(not p.is_empty() and p.time >= from and p.time < to), 0)


func _until_done() -> float:
	var t := 1e9
	for p in places:
		if not p.is_empty() and p.time < COOK:
			t = minf(t, COOK - p.time)
	return t if t < 1e8 else 0.0


# ---------------------------------------------------------------- what you see

func _show() -> void:
	for i in places.size():
		_show_place(i)
	_show_fuel()
	_show_pot()


func _show_place(i: int) -> void:
	var p := places[i]
	for kind: StringName in _food[i]:
		var m: MeshInstance3D = _food[i][kind]
		m.visible = not p.is_empty() and p.kind == kind
		if m.visible:
			var done := clampf(p.time / COOK, 0.0, 1.0) + clampf((p.time - COOK - BURN * 0.35) / (BURN * 0.65), 0.0, 1.0)
			(m.material_override as ShaderMaterial).set_shader_parameter(&"done", done)
			m.position.y = 0.0025 * absf(sin(Time.get_ticks_msec() * 0.021 + i * 2.0)) * heat * float(p.time < COOK) # it jumps as it fries


func _show_fuel() -> void:
	for i in _logs.get_child_count():
		var log_here := _logs.get_child(i) as Node3D
		log_here.visible = i < fuel.size() and fuel[i].kind == &"timber"
	_coals.scale = Vector3.ONE * (0.75 + 0.25 * clampf(fuel.size() / 3.0, 0.0, 1.0))


func _show_pot() -> void:
	var filled := 0
	for kind: StringName in pot:
		filled += pot[kind]
	var level := bowls / float(BOWLS) if bowls > 0 else filled / 4.0
	_soup.visible = level > 0.0
	_soup.position.y = lerpf(0.055, 0.135, level)
	var full := _pot_is_full()
	_lid.visible = full
	if full and heat > 0.3 and stew > 4.0:
		_lid.rotation.z = 0.035 * maxf(sin(Time.get_ticks_msec() * 0.03), 0.0)
	_steam.emitting = (full and heat > 0.3 and stew > 4.0) or bowls > 0


# ---------------------------------------------------------------- fish off your string

static func _name_of(fish: Dictionary) -> String:
	var all: Dictionary = Species.ALL.get(StringName(fish.get("kind", "")), {})
	return String(all.get("name", "fish")).to_lower()


## Cuts the last fish on somebody's string into pieces. False if there is no room for them.
static func cut_up(who: Player, loud := 1.0) -> bool:
	if who.pockets.fish.is_empty():
		return false
	var one: Dictionary = who.pockets.fish.back()
	var pieces := Pockets.portions(one.kilos)
	if int(who.pockets.room().get(&"raw_fish", 0)) < pieces:
		who.say("You have no room for %d pieces of fish" % pieces, 3.0)
		return false
	who.pockets.take_fish(-1)
	who.pockets.add(&"raw_fish", pieces)
	who.sounds.play("chop_board", -16.0 + linear_to_db(loud))
	who.controls.rumble(0.2, 0.1, 0.10)
	return true


# ---------------------------------------------------------------- keeping it

func contents() -> Dictionary:
	var out := {}
	for p in places:
		if not p.is_empty():
			var kind: StringName = p.kind if p.time < COOK else (COOKED[p.kind] if p.time < COOK + BURN else &"charcoal")
			out[kind] = int(out.get(kind, 0)) + 1
	for f in fuel:
		if f.left > FUEL[f.kind] * 0.5:
			out[f.kind] = int(out.get(f.kind, 0)) + 1
	for kind: StringName in pot:
		out[kind] = int(out.get(kind, 0)) + pot[kind]
	if bowls > 0:
		out[&"stew"] = bowls
	return out


func pack() -> Dictionary:
	return {
		"lit": lit, "heat": snappedf(heat, 0.01), "stew": snappedf(stew, 0.1), "bowls": bowls, "pot": pot.duplicate(),
		"fuel": fuel.map(func(f: Dictionary) -> Dictionary: return {"kind": f.kind, "left": snappedf(f.left, 0.1)}),
		"on": places.map(func(p: Dictionary) -> Dictionary: return {} if p.is_empty() else {"kind": p.kind, "time": snappedf(p.time, 0.1)}),
	}


func unpack(d: Dictionary) -> void:
	fuel.clear()
	for f: Variant in Saves.list(d, "fuel"):
		if f is Dictionary and FUEL.has(StringName(Saves.word(f, "kind"))) and fuel.size() < MOST_FUEL:
			var burns := StringName(Saves.word(f, "kind"))
			fuel.append({"kind": burns, "left": Saves.number(f, "left", 10.0, 0.1, FUEL[burns])})
	lit = Saves.yes(d, "lit") and not fuel.is_empty()
	heat = Saves.number(d, "heat", 0.0, 0.0, 1.0)
	stew = Saves.number(d, "stew", 0.0, 0.0, STEW_TIME)
	bowls = int(Saves.number(d, "bowls", 0.0, 0.0, BOWLS))
	pot.clear()
	var in_pot := Saves.part(d, "pot")
	for kind in STEW:
		var n := int(Saves.number(in_pot, kind, 0.0, 0.0, STEW[kind]))
		if n > 0:
			pot[kind] = n
	var on := Saves.list(d, "on")
	for i in places.size():
		places[i] = {}
		_said[i] = 0
		if i < on.size() and on[i] is Dictionary and COOKED.has(StringName(Saves.word(on[i], "kind"))):
			places[i] = {"kind": StringName(Saves.word(on[i], "kind")), "time": Saves.number(on[i], "time", 0.0, 0.0, 9999.0)}
			_said[i] = int(places[i].time >= COOK) + int(places[i].time >= COOK + BURN)
	if lit:
		fire.be(0.6)
	_show()
