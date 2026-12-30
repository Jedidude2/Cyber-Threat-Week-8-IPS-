extends Job
## Repair: something out at sea has stopped working, and Tug wants it going again before he misses his tea.
##   pump   shut three valves in the order of the bands on their pipes, bolt on a new joint, and pump until water comes
##   mast   wind the radio mast up straight, bolt its foot down, and join its wires
##   buoy   make a silent bell buoy fast to your raft, bolt its bell back on, and join the wires of its lamp
## Half way through something goes wrong, and it has to be dealt with before the rest. With two of you one holds and one bolts.

const READY := true
const PLANS: Dictionary[StringName, Array] = {&"pump": [&"valves", &"bolts", &"draw"], &"mast": [&"winch", &"bolts", &"wires"], &"buoy": [&"fast", &"bolts", &"wires"]}
const TROUBLE_AT := 3 ## good pulls on the bolts before something goes wrong
const NOTES: Dictionary[StringName, Dictionary] = {
	&"pump": {"titles": ["The pump has given up", "No water at the pump"], "says": ["The hand pump on the platform sucks air. New joint wants bolting on. Mind which valve you shut first, the pipes will tell you.", "Half the town drinks from that pump. Joint's gone. Shut the valves in the right order or you'll wear it."],
		"wrong": ["A pump has given up", "The hand pump at %s sucks air. It wants a new joint bolted on. Mind which valve you shut first, the pipes will tell you."]},
	&"mast": {"titles": ["The mast at the light", "Get the mast up"], "says": ["The radio mast on the drowned light has gone over. Wind it up, bolt it down, join the wires. In that order, please.", "We haven't heard the light on the radio since the blow. Stand its mast up again. Two of you would be quicker."],
		"wrong": ["A radio mast is down", "The radio mast at %s has gone over. Wind it up, bolt it down, join the wires. In that order, please."]},
	&"buoy": {"titles": ["A bell that doesn't ring", "Bell %d has gone quiet"], "says": ["Number %d has gone quiet and boats will miss it in the dark. Tie up beside it and put its bell back on.", "Bell %d hangs by one bolt. Make it fast to your raft and do it from the deck. Don't drop the bolts."]},
}

var what := &"pump"
var number := 1 ## which buoy
var at := 0 ## how far through its plan
var trouble := 0 ## 0 not yet, 1 now, 2 dealt with

var bolting: Bolting = null
var wires: Wires = null
var spots: Array[WorkSpot] = [] ## what can be held on to in this part of the work
var shut: Array[int] = [] ## valves that are shut, in the order it was done
var bands: Array[int] = [2, 3, 1] ## how many are painted on each of the three pipes
var buoy: BellBuoy = null

var _light: SiteLight = null
var _pump: SiteThing = null
var _fix: WorkSpot = null # what stops the trouble
var _thief: BoltThief = null # or a gull, which has the bolt
var _until_spray := 0.0
var _swing := 0.0


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, from: Jobs) -> void:
	var sorts: Array[StringName] = [&"pump", &"buoy"]
	var sites := Sites.of(from)
	if sites and not sites.mast_up:
		sorts.append(&"mast")
	describe(d, sorts[luck.randi() % sorts.size()], luck)


static func describe(d: Dictionary, sort: StringName, luck: RandomNumberGenerator) -> void:
	d.what = String(sort)
	d.number = luck.randi_range(1, 4)
	var title := String(NOTES[sort].titles[luck.randi() % 2])
	var says := String(NOTES[sort].says[luck.randi() % 2])
	d.title = title % d.number if title.contains("%d") else title
	d.says = says % d.number if says.contains("%d") else says
	match sort:
		&"pump": d.where = "pump"
		&"mast": d.where = "light"
		&"buoy":
			var at_sea := [Vector2(84, -196), Vector2(128, -252), Vector2(186, -306), Vector2(212, -358)]
			d.where = [at_sea[int(d.number) - 1].x, at_sea[int(d.number) - 1].y]
	if str(d.get("twist", "")) == "wrong" and NOTES[sort].has("wrong"): # in words that would fit any place, because the note names another
		d.title = NOTES[sort].wrong[0]
		d.says = String(NOTES[sort].wrong[1]) % JobNote.the(StringName(d.where))


func begin() -> void:
	what = StringName(str(offer.get("what", "pump")))
	if not PLANS.has(what):
		what = &"pump"
	number = int(Saves.number(offer, "number", 1, 1, 5))
	var sites := Sites.of(self)
	match what:
		&"pump":
			var orders := [[2, 3, 1], [3, 1, 2], [1, 3, 2], [2, 1, 3], [3, 2, 1]]
			bands.assign(orders[absi(int(offer.get("seed", 0))) % orders.size()])
			for i in 3:
				for k in 3:
					(sites.mark(&"pump", "Bands%d" % (i + 1)).get_child(k) as Node3D).visible = k < bands[i]
			_pump = sites.mark(&"pump", "PumpUse") as SiteThing
			_pump.dry = true
			if not _pump.drew.is_connected(_on_drew):
				_pump.drew.connect(_on_drew)
		&"mast":
			_light = sites.place(&"light") as SiteLight
			_light.add_to_group(&"being_mended")
			_light.hang = 1.0
		&"buoy":
			buoy = BellBuoy.number_of(self, number)
			buoy.silent = true
	_set_up()


func stage() -> StringName:
	var plan: Array = PLANS[what]
	return plan[at] if at < plan.size() else &"done"


# ---------------------------------------------------------------- one part of the work after the other

## Puts out what this part of the work needs, and takes away what the last one had.
func _set_up() -> void:
	for s in spots:
		s.queue_free()
	spots.clear()
	if _fix:
		_fix.queue_free()
		_fix = null
	if _thief:
		_thief.queue_free()
		_thief = null
	var sites := Sites.of(self)
	match stage():
		&"valves":
			for i in 3:
				var w := WorkSpot.at(self, sites.spot(&"pump", "Valve%d" % (i + 1)), Vector3(0.44, 0.44, 0.22), "Hold to shut the valve")
				w.sound = &"valve_turn"
				w.seconds = 1.5
				w.asks = _may_start
				w.is_open = not shut.has(i)
				w.finished.connect(_on_valve.bind(i))
				spots.append(w)
		&"winch":
			var w := WorkSpot.at(self, sites.spot(&"light", "WinchUse"), Vector3(0.55, 0.6, 0.55), "Hold to wind the winch")
			w.goes = 5
			w.seconds = 1.15
			w.sound = &"metal_groan"
			w.pattern = &"reel"
			w.asks = _may_start
			w.finished.connect(func(_who: Player) -> void: _stage_done())
			spots.append(w)
		&"fast":
			var w := WorkSpot.at(buoy, buoy.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0)), Vector3(3.6, 2.4, 3.6), "Hold to make the buoy fast")
			w.seconds = 1.2
			w.reach = 6.0
			w.sound = &"rope_tie"
			w.asks = func(who: Player) -> String: return _may_start(who) if who.ship and not who.ship is Plot else "Bring your raft beside it and do this from the deck"
			w.finished.connect(_on_fast)
			spots.append(w)
	if stage() == &"bolts" and bolting == null:
		_put_up_the_part()
	if stage() == &"wires" and wires == null:
		var home: Node = buoy if buoy else self
		wires = Wires.make(home, _wires_at(), int(offer.get("seed", 0)))
		wires.finished.connect(func(_who: Player) -> void: _stage_done())
	if trouble == 1 and stage() == &"bolts":
		_trouble_starts(false)


func _put_up_the_part() -> void:
	var sites := Sites.of(self)
	var where := Transform3D.IDENTITY
	var called := "joint"
	match what:
		&"pump":
			where = sites.spot(&"pump", "Joint").translated_local(Vector3(0, 0, 0.15))
		&"mast":
			called = "foot of the mast"
			var side := sites.spot(&"light", "MastWork").basis
			where = Transform3D(Basis(-side.x, side.y, -side.z), sites.spot(&"light", "Mast").origin + side.y * 0.95 - side.z * 0.34)
		&"buoy":
			called = "bell"
			where = (buoy.get_node("Work") as Node3D).global_transform
	bolting = Bolting.make(buoy if buoy else self, where, called)
	bolting.asks = func(who: Player) -> String: return _what_first() if trouble == 1 else _may_start(who)
	bolting.bit.connect(func(_who: Player, all: int) -> void:
		if all >= TROUBLE_AT and trouble == 0:
			trouble = 1
			_trouble_starts(true)
			jobs.changed())
	bolting.finished.connect(func(_who: Player) -> void: _stage_done())


func _wires_at() -> Transform3D:
	if buoy:
		return (buoy.get_node("Work") as Node3D).global_transform.translated_local(Vector3(0, 0.38, -0.06))
	var sites := Sites.of(self)
	var out := sites.spot(&"light", "Mast").basis
	return Transform3D(Basis(-out.x, out.y, -out.z), sites.spot(&"light", "Mast").origin + out.y * 1.15 - out.z * 0.34)


func _stage_done() -> void:
	at += 1
	if bolting and bolting.is_done():
		bolting.is_open = false
		bolting.collision_layer = 0 # or it would be in the way of what comes next
	if what == &"pump" and stage() == &"draw":
		_pump.dry = false
		tell_all("Now the pump. Give it a few strokes", 4.0)
	if stage() == &"done":
		_all_done()
		return
	_set_up()
	jobs.changed()


func _all_done() -> void:
	for s in spots:
		s.queue_free()
	spots.clear()
	match what:
		&"mast":
			var sites := Sites.of(self)
			sites.mast_up = true
			_light.remove_from_group(&"being_mended")
			sites.keep()
			WorldSounds.play_at(&"radio_call", _light.mast.global_position + Vector3.UP * 2.0, -8.0)
			tell_all("The mast stands. The light is back on the air")
		&"buoy":
			buoy.silent = false
			buoy.knock(Vector3.RIGHT, 2.0)
			buoy.ring(1.0)
			buoy.cast_off()
			tell_all("Number %d rings again" % number)
		&"pump": tell_all("Clear, cold water. That will do")
	has_got()
	step_to(&"back")


func _may_start(who: Player) -> String:
	return twist.why_not() if twist and not twist.allows(who) else ""


# ---------------------------------------------------------------- valves, the buoy and the pump

func _on_valve(who: Player, which: int) -> void:
	if bands[which] == shut.size() + 1:
		shut.append(which)
		spots[which].is_open = false
		WorldSounds.play_at(&"valve_turn", spots[which].global_position, -4.0, 0.8)
		who.say(["One shut", "Two shut", "All three shut. It's quiet now"][shut.size() - 1], 2.0)
		if shut.size() == 3:
			_stage_done()
		else:
			jobs.changed()
		return
	# the pressure finds another way out
	shut.clear()
	for s in spots:
		s.done = 0
		s.is_open = true
	var from := Sites.of(self).spot(&"pump", "Burst").origin
	WorldSounds.play_at(&"hiss_out", from, -2.0)
	Bits.splash(self, from, 0.7)
	for p in world.players:
		if p.global_position.distance_to(from) < 3.5:
			p.shake(0.4)
			Feel.play(p, &"splash", 1.0)
			p.velocity += (p.global_position - from).normalized() * Vector3(2.4, 0.0, 2.4)
	who.say("Wrong one. Count the bands: one first, then two, then three", 4.0)
	jobs.changed()


func _on_fast(who: Player) -> void:
	buoy.make_fast(who.ship)
	tell_all("Fast. Now its bell", 3.0)
	_stage_done()


func _on_drew(_who: Player) -> void:
	if stage() == &"draw":
		_stage_done()


# ---------------------------------------------------------------- something goes wrong

## On the platform and at the light it can be a gull instead of the work itself.
func _by_a_gull() -> bool:
	return what != &"buoy" and absi(int(offer.get("seed", 0))) % 3 == 0


func _what_first() -> String:
	if _by_a_gull():
		return "A gull has your bolt. Go after it"
	match what:
		&"pump": return "Stop the water first"
		&"mast": return "The mast is loose. Wind the winch first"
	return "She's taking in water. Plug the hole first"


func _trouble_starts(now: bool) -> void:
	var sites := Sites.of(self)
	if _by_a_gull():
		var place := &"pump" if what == &"pump" else &"light"
		var from := bolting.global_position if bolting else sites.spot(place, "ThiefDrop").origin
		_thief = BoltThief.make(self, from + Vector3.UP * 0.1, sites.spot(place, "Thief").origin, sites.spot(place, "ThiefDrop").origin, not now)
		_thief.dropped.connect(_on_dropped)
		if now:
			tell_all("A gull! It has one of the bolts!", 3.0)
			_break_off()
		return
	match what:
		&"pump":
			_fix = WorkSpot.at(self, sites.spot(&"pump", "Burst"), Vector3(0.6, 0.6, 0.5), "Hold to clamp the pipe")
			_fix.seconds = 2.6
			_fix.sound = &"spanner"
			if now:
				tell_all("The pipe has burst!", 3.0)
				WorldSounds.play_at(&"hiss_out", _fix.global_position, 0.0)
		&"mast":
			_fix = WorkSpot.at(self, sites.spot(&"light", "WinchUse"), Vector3(0.55, 0.6, 0.55), "Hold to wind the winch")
			_fix.goes = 2
			_fix.seconds = 1.2
			_fix.sound = &"metal_groan"
			_fix.pattern = &"reel"
			if now:
				tell_all("The stay has slipped! The mast is coming down!", 3.0)
				WorldSounds.play_at(&"metal_groan", _light.mast.global_position + Vector3.UP * 2.0, 0.0, 0.8)
		&"buoy":
			_fix = WorkSpot.at(buoy, (buoy.get_node("Hole") as Node3D).global_transform, Vector3(0.7, 0.7, 0.5), "Hold to hammer in a plug")
			_fix.goes = 3
			_fix.seconds = 0.8
			_fix.sound = &"knock"
			if now:
				tell_all("Water is coming in! There's a hole low down on the float", 3.5)
				WorldSounds.play_at(&"splash_big", _fix.global_position, -4.0)
	_fix.finished.connect(_on_fixed)
	if now:
		_break_off()


## Everybody has to let go of the part.
func _break_off() -> void:
	if bolting == null:
		return
	bolting.knock_out(0.15)
	for p in world.players:
		if p.global_position.distance_to(bolting.global_position) < 5.0:
			p.shake(0.5)
			Feel.play(p, &"thud", 1.0)
	if bolting.mate:
		bolting.mate.let_go()
	if bolting.holder:
		bolting.holder.let_go()


func _on_dropped(where: Vector3) -> void:
	_fix = WorkSpot.at(self, Transform3D(Basis.IDENTITY, where + Vector3.UP * 0.1), Vector3(0.8, 0.5, 0.8), "Pick up the bolt")
	_fix.seconds = 0.12
	_fix.sound = &"tick"
	_fix.finished.connect(_on_fixed)
	jobs.changed()


func _on_fixed(who: Player) -> void:
	trouble = 2
	if _thief:
		_thief.queue_free()
		_thief = null
		who.sounds.play("stow", -10.0)
	who.say("Got it. Back to work, and keep an eye on the sky" if _by_a_gull() else {&"pump": "That holds. Back to the joint", &"mast": "She's up again. Now bolt her down", &"buoy": "Dry enough. Back to the bell"}[what], 3.0)
	_fix.queue_free()
	_fix = null
	jobs.changed()


func tick(delta: float) -> void:
	if step == &"out" and is_there:
		step_to(&"work")
		return
	var sites := Sites.of(self)
	if what == &"pump" and stage() == &"valves":
		for i in spots.size():
			(sites.mark(&"pump", "Wheel%d" % (i + 1))).rotation.z = -TAU * 1.5 * (spots[i].how_far + spots[i].done)
	if what == &"pump" and trouble == 1 and not _by_a_gull():
		_until_spray -= delta
		if _until_spray <= 0.0:
			_until_spray = 0.16
			var from := sites.spot(&"pump", "Burst")
			Bits.splash(self, from.origin + from.basis.z * randf_range(0.1, 0.9) + from.basis.y * randf_range(0.0, 0.5), 0.5)
			if randf() < 0.2:
				WorldSounds.play_at(&"hiss_out", from.origin, -7.0, 1.2)
			for p in world.players:
				if p.global_position.distance_to(from.origin) < 2.2:
					Feel.hold(p, &"line_run", 0.5)
	if _light and is_instance_valid(_light) and step != &"back":
		_move_the_mast(delta)
	if buoy and is_instance_valid(buoy) and step != &"back":
		buoy.sits_at = move_toward(buoy.sits_at, -0.42 if trouble == 1 else 0.0, delta * 0.10)
		if at > 0 and buoy.held == null: # it came off, or the game was loaded
			at = 0
			_set_up()
			jobs.changed()


func _move_the_mast(delta: float) -> void:
	var want := 0.0
	if stage() == &"winch" and not spots.is_empty():
		want = 1.0 - (spots[0].done + spots[0].how_far) / spots[0].goes
	elif trouble == 1 and _fix and not _by_a_gull():
		want = 0.55 - 0.5 * (_fix.done + _fix.how_far) / _fix.goes
	_light.hang = move_toward(_light.hang, want, delta * (0.9 if want > _light.hang else 0.5))
	_swing = move_toward(_swing, 1.0 if trouble == 1 and not _by_a_gull() else 0.0, delta * 0.8)
	_light.swing = sin(Sea.time * 2.4) * 5.0 * _swing
	var wheel := Sites.of(self).mark(&"light", "WinchWheel")
	if wheel:
		wheel.rotation.z = -_light.hang * TAU * 4.0


# ---------------------------------------------------------------- words, and taking it all away again

func mark() -> Vector3:
	if step == &"back":
		return pays_at()
	if trouble == 1 and is_instance_valid(_thief) and is_there:
		return _thief.below
	return buoy.global_position if buoy and is_instance_valid(buoy) else site


func words(who: Player) -> String:
	if step == &"back":
		return "Go back to %s and be paid" % JobNote.name_of(StringName(offer.from))
	if who.global_position.distance_to(site) > HERE + 10.0:
		var to: String = {&"pump": "Sail to the pump platform\nThere is a landing with a ladder on its near side", &"mast": "Sail to the drowned light\nStep up onto the stone pier", &"buoy": "Sail to bell buoy number %d\nIt has its number on it" % number}[what]
		return to.get_slice("\n", 0) if Sites.told_wrong(self) else to
	if trouble == 1 and _by_a_gull():
		return _what_first() + ("\nIt sits up on the gallery. It drops things when you come close" if what == &"mast" else "\nIt sits on the rail. It drops things when you come close")
	if trouble == 1:
		return _what_first() + {&"pump": "\nClamp the pipe where it sprays", &"mast": "\nThe winch stands on the corner of the pier", &"buoy": "\nHammer a plug into the hole"}[what]
	match stage():
		&"valves": return "Shut the three valves in order\nCount the bands on their pipes: one, then two, then three"
		&"winch": return "Wind the mast up straight\nThe winch stands on the corner of the pier"
		&"fast": return "Make the buoy fast to your raft\nCome right up beside it and do it from the deck"
		&"bolts": return "Bolt on the %s\nPull on the spanner and let go when it bites. A friend can hold the part" % bolting.title if bolting else ""
		&"wires": return "Join the wires\nThe same colour and the same stripes on both sides"
		&"draw": return "Pump until water comes\nThe red hand pump on the deck"
	return ""


func hands_over() -> String:
	return {&"pump": "The pump gives water again", &"mast": "The mast is up, and it's talking", &"buoy": "Number %d rings again" % number}[what]


func clear_up() -> void:
	if _light and is_instance_valid(_light):
		_light.remove_from_group(&"being_mended")
		_light.swing = 0.0
		_light.catch_up()
	if _pump and is_instance_valid(_pump):
		_pump.dry = false
		if _pump.drew.is_connected(_on_drew):
			_pump.drew.disconnect(_on_drew)
	if buoy and is_instance_valid(buoy):
		buoy.silent = false
		buoy.sits_at = 0.0
		buoy.cast_off()
		for n: Node in [bolting, wires, _fix]:
			if is_instance_valid(n):
				n.queue_free()
		for s in spots:
			if is_instance_valid(s):
				s.queue_free()


func pack() -> Dictionary:
	return {"at": at, "trouble": trouble, "shut": shut.duplicate(), "bolts": bolting.pack() if is_instance_valid(bolting) else {}, "wires": wires.pack() if is_instance_valid(wires) else {}}


func unpack(d: Dictionary) -> void:
	at = int(Saves.number(d, "at", 0, 0, 3))
	trouble = int(Saves.number(d, "trouble", 0, 0, 2))
	shut.clear()
	for n: Variant in Saves.list(d, "shut").slice(0, 3):
		if (n is float or n is int) and int(n) in [0, 1, 2] and not shut.has(int(n)):
			shut.append(int(n))
	if what == &"mast" and at > 0:
		_light.hang = 0.0
	if step == &"back":
		return
	if what == &"pump":
		_pump.dry = at < 2
	if what != &"buoy" and (at > 1 or not Saves.part(d, "bolts").is_empty()):
		_put_up_the_part()
		bolting.unpack(Saves.part(d, "bolts"))
		bolting.is_open = at == 1
	_set_up()
	if wires and not Saves.part(d, "wires").is_empty():
		wires.unpack(Saves.part(d, "wires"))
