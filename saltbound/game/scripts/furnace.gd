class_name Furnace
extends Bench
## A clay oven. The low hole is for the fire and the high one for what you want to melt. The bellows at the side make it
## hotter and faster. Metal and glass come out glowing, with the tongs, and cool on the ledge.

## what goes in: [how many at a time, what comes out, how many, seconds]
const MAKES: Dictionary[StringName, Array] = {
	&"scrap": [2, &"metal", 1, 30.0],
	&"sand": [2, &"glass", 1, 30.0],
	&"timber": [2, &"charcoal", 2, 24.0],
}
const FUEL: Dictionary[StringName, float] = {&"charcoal": 150.0, &"timber": 50.0}
const MOST_FUEL := 300.0
const MOST := 4 ## goes that fit at once
const LEDGE := 3 ## bars or panes that fit on the ledge
const BLOWS := 1.4 ## how much faster it is with somebody at the bellows all the time
const TOUCH := 0.30 ## anything that glows less than this is cool enough to pick up

var lit := false
var fuel := 0.0 ## seconds
var heat := 0.0 ## 0 to 1
var blown := 0.0 ## 0 to 1, what the bellows add
var holds := &"" ## what was put in
var waiting := 0 ## goes still to melt
var melted := 0.0 ## seconds the first of them has had
var done := 0 ## goes that are ready to come out
var ledge: Array[Dictionary] = [] ## {"kind", "age"}, what lies there cooling

var _pump := 0.0 # where the bellows are in a stroke
var _pumping := false
var _until_look := 0.0
var _wet := 0.0
var _roar: AudioStreamPlayer3D

@onready var fire: Fire = $Fire
@onready var _coals: MeshInstance3D = $Coals
@onready var _inside: MeshInstance3D = $Inside
@onready var _glow: OmniLight3D = $Glow
@onready var _chimney: CPUParticles3D = $Chimney
@onready var _top: Node3D = $Bellows/Top
@onready var _skin: Node3D = $Bellows/Skin


func _ready() -> void:
	for m: MeshInstance3D in [_coals, _inside]:
		m.material_override = m.material_override.duplicate()
	for m: MeshInstance3D in $Load.get_children() + $Ledge.get_children():
		m.material_override = m.material_override.duplicate()
	_show()


# ---------------------------------------------------------------- the fire

func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 1.5
		_wet = 0.0 if Weather.rain < 0.05 or is_sheltered() else Weather.rain
	_pumping = false
	for who in people():
		if held_on(&"bellows", who):
			_work_bellows(who, delta)
	let_go(delta)
	if not _pumping:
		_pump = move_toward(_pump, roundf(_pump), delta)
	blown = move_toward(blown, 1.0 if _pumping else 0.0, delta / (3.0 if _pumping else 6.0))
	if lit:
		if holds != &"timber" or waiting == 0: # timber on its way to charcoal feeds the fire by itself
			fuel -= delta * (1.0 + 0.4 * blown)
		if fuel <= 0.0 and not (holds == &"timber" and waiting > 0):
			lit = false
			fuel = 0.0
			WorldSounds.play_at(&"quench", fire.global_position, -24.0, 0.7)
	heat = move_toward(heat, (1.0 - 0.3 * _wet) if lit else 0.0, delta / 5.0)
	if waiting > 0 and heat > 0.2:
		melted += delta * heat * (1.0 + BLOWS * blown)
		if melted >= MAKES[holds][3]:
			melted = 0.0
			waiting -= 1
			done += 1
			WorldSounds.play_at(&"ready", global_position + Vector3.UP * 0.7, -13.0)
			Fire.sparks(self, _coals.global_position + global_basis * Vector3(0, 0.35, 0.3), global_basis * Vector3(0, 0.6, 1), 8, 1.6)
	for b in ledge:
		var before: float = b.age
		b.age += delta * (1.0 + 1.5 * _wet)
		if BenchWork.glow_after(before) >= TOUCH and BenchWork.glow_after(b.age) < TOUCH:
			WorldSounds.play_at(&"tick", global_position + Vector3.UP * 0.5, -22.0, 0.8)
	_show()


func _work_bellows(who: Player, delta: float) -> void:
	_pumping = true
	var before := _pump
	_pump += delta * 1.15
	var work := BenchWork.of(who)
	if work and (not work.is_busy() or work.bench != self) and not work.has_bar():
		work.begin(self)
	keep_hands(who, 0.6)
	if floorf(before) != floorf(_pump): # the top of a stroke: air goes in
		WorldSounds.play_at(&"pump", _top.global_position, -17.0, 0.9)
		who.controls.rumble(0.05, 0.18, 0.12)
		if lit:
			Fire.sparks(self, fire.global_position, global_basis * Vector3(0, 0.5, 1), 5, 1.4)


# ---------------------------------------------------------------- hands on

func prompt_at(part: StringName, who: Player) -> String:
	match part:
		&"fire": return _fire_prompt(who)
		&"bellows":
			return "Hold %s to work the bellows%s" % [who.controls.button_name(&"interact"), "" if lit else "   (the fire is out)"]
		&"ledge": return _ledge_prompt(who)
	if done > 0:
		if MAKES[holds][1] == &"charcoal":
			return "Rake out the charcoal   (%d)" % (done * int(MAKES[holds][2]))
		if ledge.size() >= LEDGE:
			return "The ledge is full. Take what lies there first"
		return "Draw out the %s with the tongs   (%d ready)" % ["metal" if holds == &"scrap" else "glass", done]
	var options := _loads_for(who)
	var kind := choice(part, who, options)
	if kind != &"" and waiting < MOST:
		return "Put in %d %s   (makes %s)%s" % [MAKES[kind][0], Catalogue.GOODS[kind].to_lower(), _makes(kind), or_else(kind, who, options)]
	if waiting > 0:
		if heat < 0.2 and not lit:
			return "It needs a fire underneath"
		return "%s, ready in %s" % ["Burning down" if holds == &"timber" else "Melting", long((MAKES[holds][3] - melted) / maxf(heat * (1.0 + BLOWS * blown), 0.3))]
	return "Scrap, sand or timber goes in here"


func use_at(part: StringName, who: Player) -> void:
	match part:
		&"fire": _tend(who)
		&"bellows": pass # held, see _physics_process
		&"ledge": _pick_up(who)
		_:
			if done > 0:
				_draw(who)
			else:
				_load(who)


static func _makes(kind: StringName) -> String:
	return {&"scrap": "a metal bar", &"sand": "a pane of glass", &"timber": "2 charcoal"}[kind]


## What this person could put in. Only one sort at a time fits.
func _loads_for(who: Player) -> Array[StringName]:
	var out := at_hand(who, {&"scrap": 2, &"sand": 2, &"timber": 2})
	if waiting > 0:
		out.assign([holds] if holds in out else [])
	return out


func _load(who: Player) -> void:
	var kind := choice(&"mouth", who, _loads_for(who))
	if kind == &"" or waiting >= MOST or not who.pockets.pay({kind: MAKES[kind][0]}):
		who.sounds.play("cant", -20.0)
		return
	holds = kind
	waiting += 1
	WorldSounds.play_at(&"furnace_open", global_position + Vector3.UP * 0.6, -16.0)
	WorldSounds.play_at(&"stake" if kind == &"timber" else (&"step_sand" if kind == &"sand" else &"metal_step"), global_position + Vector3.UP * 0.6, -18.0)
	who.controls.rumble(0.12, 0.05, 0.10)
	if lit:
		Fire.sparks(self, _coals.global_position + global_basis * Vector3(0, 0.40, 0.3), global_basis * Vector3(0, 0.8, 1), 7, 1.4)
	_show()


func _draw(who: Player) -> void:
	var gives: StringName = MAKES[holds][1]
	if gives == &"charcoal":
		var all := done * int(MAKES[holds][2])
		var left := hand_over(who, gives, all)
		if left == all:
			who.say("You have no room for more", 2.5)
			return
		done = left / 2
		if left % 2 == 1: # the odd piece lands at your feet
			who.pockets.add_or_drop({gives: 1})
		WorldSounds.play_at(&"stone_drop", global_position + Vector3.UP * 0.5, -17.0)
		return
	if ledge.size() >= LEDGE:
		who.sounds.play("cant", -20.0)
		return
	done -= 1
	ledge.append({"kind": gives, "age": 0.0})
	WorldSounds.play_at(&"pour", global_position + Vector3.UP * 0.6, -13.0)
	who.controls.rumble(0.15, 0.10, 0.18)
	Fire.sparks(self, global_position + global_basis * Vector3(0, 0.55, 0.25), Vector3.UP, 12, 1.8)
	_show()


func _ledge_prompt(who: Player) -> String:
	var i := _next_off(who)
	if i < 0:
		return "Hot metal and glass cool here"
	var b := ledge[i]
	var glow := BenchWork.glow_after(b.age)
	if b.kind == &"metal" and b.age < BenchWork.HOT_FOR - 3.0:
		return "Take the red hot bar in the tongs, and hammer it at a workbench"
	if glow >= TOUCH:
		return "Too hot to touch, wait %s" % long(16.0 * log(1.05 / TOUCH) - b.age)
	return "Take the %s" % ("metal bar" if b.kind == &"metal" else "pane of glass")


func _pick_up(who: Player) -> void:
	var i := _next_off(who)
	if i < 0:
		who.sounds.play("cant", -20.0)
		return
	var b := ledge[i]
	if b.kind == &"metal" and b.age < BenchWork.HOT_FOR - 3.0 and BenchWork.of(who):
		ledge.remove_at(i)
		BenchWork.of(who).take_bar(b.age, self)
		who.sounds.play("metal_step", -18.0, 0.05, 1.3)
	elif BenchWork.glow_after(b.age) >= TOUCH:
		who.sounds.play("cant", -20.0)
		who.say("Too hot to touch", 1.5)
		return
	elif hand_over(who, b.kind, 1) > 0:
		who.say("You have no room for more", 2.5)
		return
	else:
		ledge.remove_at(i)
		who.sounds.play("item_move", -16.0)
	who.controls.rumble(0.1, 0.05, 0.08)
	_show()


## Which one to take: the hottest bar while it is still worth hammering, or else the coolest thing there.
func _next_off(who: Player) -> int:
	var best := -1
	var work := BenchWork.of(who)
	for i in ledge.size():
		if ledge[i].kind == &"metal" and ledge[i].age < BenchWork.HOT_FOR - 3.0 and work and not work.has_bar():
			if best < 0 or ledge[i].age > ledge[best].age:
				best = i
	if best >= 0:
		return best
	for i in ledge.size():
		if best < 0 or ledge[i].age > ledge[best].age:
			best = i
	return best


func _fire_prompt(who: Player) -> String:
	if not lit and (fuel > 0.0 or (holds == &"timber" and waiting > 0)):
		return "Light the fire"
	var options := at_hand(who, {&"charcoal": 1, &"timber": 1})
	var kind := choice(&"fire", who, options)
	var left := "   (%s left)" % long(fuel) if lit and fuel > 0.0 else ""
	if kind != &"" and fuel + FUEL[kind] <= MOST_FUEL:
		return "Put %s on the fire%s%s" % [Catalogue.GOODS[kind].to_lower(), left, or_else(kind, who, options)]
	return ("Burns for another %s" % long(fuel)) if lit and fuel > 0.0 else "The fire needs timber or charcoal"


func _tend(who: Player) -> void:
	if not lit and (fuel > 0.0 or (holds == &"timber" and waiting > 0)):
		lit = true
		WorldSounds.play_at(&"fire_light", fire.global_position, -12.0)
		who.controls.rumble(0.15, 0.05, 0.12)
		return
	var kind := choice(&"fire", who, at_hand(who, {&"charcoal": 1, &"timber": 1}))
	if kind == &"" or fuel + FUEL[kind] > MOST_FUEL or not who.pockets.pay({kind: 1}):
		who.sounds.play("cant", -20.0)
		return
	fuel += FUEL[kind]
	WorldSounds.play_at(&"stake" if kind == &"timber" else &"stone_drop", fire.global_position, -20.0, 1.2)
	if lit:
		Fire.sparks(self, fire.global_position, Vector3.UP, 8, 1.4)


# ---------------------------------------------------------------- hands at the bellows

func hands_at(who: Player) -> Array[Transform3D]:
	var handle := _top.global_transform * Vector3(0.54, 0.080, 0.0)
	var side := (_top.global_basis.x).normalized()
	return [reach_to(who, handle, -side), Hands.AWAY]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"none"]


# ---------------------------------------------------------------- what you see

func _show() -> void:
	var flicker := 0.03 * sin(Time.get_ticks_msec() * 0.013) + 0.02 * sin(Time.get_ticks_msec() * 0.031)
	var glow := heat * (0.56 + 0.30 * blown + flicker)
	(_coals.material_override as ShaderMaterial).set_shader_parameter(&"heat", glow * 1.1)
	(_inside.material_override as ShaderMaterial).set_shader_parameter(&"heat", glow * 0.86)
	fire.burning = (0.30 + 0.35 * blown) if lit else 0.0
	_glow.visible = heat > 0.05
	_chimney.emitting = heat > 0.15
	_glow.light_energy = heat * (0.9 + 1.1 * blown + flicker * 3.0) * lerpf(1.0, 0.40, Weather.daylight)
	var up := 0.5 + 0.5 * cos(_pump * TAU) # 1 is open
	_top.rotation.z = lerpf(-0.10, 0.22, up)
	_skin.scale.y = lerpf(0.055, 0.155, up)
	_skin.rotation.z = lerpf(-0.05, 0.11, up)
	for m: MeshInstance3D in $Load.get_children():
		var kind := StringName(m.name.to_lower().rstrip("0123456789"))
		var n := int(String(m.name).right(1))
		m.visible = kind == holds and n <= waiting + done
		if m.visible:
			var part := 1.0 if n <= done else (melted / float(MAKES[holds][3]) if n == done + 1 else 0.25)
			var paint := m.material_override as ShaderMaterial
			if kind == &"timber":
				paint.set_shader_parameter(&"done", clampf(part * 2.0, 0.0, 2.0))
				paint.set_shader_parameter(&"heat", 0.45 * heat * part)
			else:
				paint.set_shader_parameter(&"heat", clampf(heat, 0.25, 1.0) * lerpf(0.30, 1.0, part))
				m.scale.y = lerpf(1.0, 0.45, part)
	for i in LEDGE:
		for part: String in ["Metal", "Glass"]:
			var m := get_node("Ledge/%s%d" % [part, i + 1]) as MeshInstance3D
			m.visible = i < ledge.size() and String(ledge[i].kind) == part.to_lower()
			if m.visible:
				(m.material_override as ShaderMaterial).set_shader_parameter(&"heat", BenchWork.glow_after(ledge[i].age))
	if lit and _roar == null:
		_roar = WorldSounds.loop(&"furnace", self, -16.0, 3.5, 26.0)
	elif not lit and _roar:
		_roar.queue_free()
		_roar = null
	if _roar:
		_roar.volume_db = -17.0 + 6.0 * blown
		_roar.pitch_scale = 0.95 + 0.2 * blown


# ---------------------------------------------------------------- keeping it

func contents() -> Dictionary:
	var out := {}
	if holds != &"":
		if waiting > 0:
			out[holds] = waiting * int(MAKES[holds][0])
		if done > 0:
			out[MAKES[holds][1]] = done * int(MAKES[holds][2])
	for b in ledge:
		out[b.kind] = int(out.get(b.kind, 0)) + 1
	return out


func pack() -> Dictionary:
	return {
		"lit": lit, "fuel": snappedf(fuel, 0.1), "heat": snappedf(heat, 0.01), "of": String(holds), "waiting": waiting, "melted": snappedf(melted, 0.1), "done": done,
		"ledge": ledge.map(func(b: Dictionary) -> Dictionary: return {"kind": b.kind, "age": snappedf(minf(b.age, 999.0), 0.1)}),
	}


func unpack(d: Dictionary) -> void:
	fuel = Saves.number(d, "fuel", 0.0, 0.0, MOST_FUEL)
	heat = Saves.number(d, "heat", 0.0, 0.0, 1.0)
	holds = StringName(Saves.word(d, "of"))
	if not MAKES.has(holds):
		holds = &""
	waiting = int(Saves.number(d, "waiting", 0.0, 0.0, MOST)) if holds != &"" else 0
	done = int(Saves.number(d, "done", 0.0, 0.0, MOST)) if holds != &"" else 0
	melted = Saves.number(d, "melted", 0.0, 0.0, 30.0)
	lit = Saves.yes(d, "lit") and (fuel > 0.0 or (holds == &"timber" and waiting > 0))
	ledge.clear()
	for b: Variant in Saves.list(d, "ledge"):
		if b is Dictionary and Saves.word(b, "kind") in ["metal", "glass"] and ledge.size() < LEDGE:
			ledge.append({"kind": StringName(Saves.word(b, "kind")), "age": Saves.number(b, "age", 60.0, 0.0, 999.0)})
	if lit:
		fire.be(0.3)
	_show()
