class_name Visits
extends Node3D
## Decides which boat comes by, and when, and remembers how you got on with each of them. The boats are its children.
##
## About one every ten minutes of play, never the same twice running, never in a squall, in the middle of a shark attack or
## while somebody sleeps, and never two at once. Get it with  Visits.of(node).

const TOWN_WATER := 200.0 ## metres from the town, and trading boats keep out of it
const KEPT_AS := "traders"
const FIRST := Vector2(560.0, 640.0) ## seconds until the first one
const NEXT := Vector2(480.0, 720.0) ## and between one leaving and the next setting out
const ROUGH := 1.3 ## a sea like this keeps them at home
const AGAIN := 20.0 ## seconds until it looks once more when something is in the way

signal set_out(who: Trader) ## a boat is on its way
signal came(who: Trader)
signal went(who: Trader)

var until_next := 0.0 ## seconds
var last := &"" ## who came last
var on_the_way: Trader = null ## whoever is about just now
var known: Dictionary[StringName, Dictionary] = {} ## {"visits", "trust" 0 to 1, "order" {}, "last_order" {}}
var chart := SeaChart.new()

var _books: Array[Control] = [] # pages in the log book

@onready var world: World = get_parent()


static func of(node: Node) -> Visits:
	return node.get_tree().get_first_node_in_group(&"visits") as Visits


func _enter_tree() -> void:
	add_to_group(&"kept")
	add_to_group(&"visits")


func _ready() -> void:
	process_physics_priority = -90 # after the boats
	until_next = randf_range(FIRST.x, FIRST.y)
	for t in traders():
		t.visits = self
		t.boat.gone.connect(_on_gone.bind(t))
	get_tree().process_frame.connect(_pin_up, CONNECT_ONE_SHOT) # the players are ready by then


func traders() -> Array[Trader]:
	var out: Array[Trader] = []
	for n in get_children():
		var t := n.get_node_or_null(^"Trade") as Trader
		if t:
			out.append(t)
	return out


func trader(kind: StringName) -> Trader:
	for t in traders():
		if t.kind == kind:
			return t
	return null


## What this one remembers about you.
func memory(kind: StringName) -> Dictionary:
	if not known.has(kind):
		known[kind] = {"visits": 0, "trust": 0.0, "order": {}, "last_order": {}}
	return known[kind]


## They like you better, or not.
func like(kind: StringName, by: float) -> void:
	var m := memory(kind)
	m.trust = clampf(m.trust + by, 0.0, 1.0)
	world.saves.soon()


# ---------------------------------------------------------------- coming and going

func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % 180 == 0: # somebody may have joined
		_pin_up()
	if not chart.done:
		chart.feel(get_world_3d().direct_space_state)
	if on_the_way:
		_mind_the_weather()
		return
	until_next -= delta
	if until_next > 0.0:
		return
	if not chart.done or not is_good_time():
		until_next = 2.0 if not chart.done else AGAIN
		return
	send(_whose_turn())


## Is it a fair moment for company?
func is_good_time() -> bool:
	if is_foul() or world.get(&"_out_cold") or world.players.is_empty():
		return false
	var raid := world.get_node_or_null(^"Raid") as Raid
	if raid and raid.stage != Raid.Stage.QUIET: # one boat at a time
		return false
	if not get_tree().get_nodes_in_group(&"adrift_boats").is_empty(): # a job has a boat of its own out there
		return false
	if Places.far_from(&"town", world.ship.global_position.x, world.ship.global_position.z) < TOWN_WATER: # people trade ashore there
		return false
	if world.shark and world.shark.state != Shark.State.AWAY and world.shark.state != Shark.State.CIRCLE:
		return false
	for who in world.players:
		if not who.controls.asleep and who.needs.health > 25.0:
			return true
	return false


static func is_foul() -> bool:
	return Weather.is_foul() or Sea.roughness > ROUGH


## Never the same one twice running. The first is somebody who wants what you have: fish go to Nola, scrap to Boof.
func _whose_turn() -> StringName:
	var some: Array[StringName] = []
	for t in traders():
		if t.kind != last:
			some.append(t.kind)
			if last == &"" and _has_for(t.kind):
				some.append_array([t.kind, t.kind])
	return some.pick_random() if not some.is_empty() else &"nola"


func _has_for(kind: StringName) -> bool:
	for who in world.players:
		if kind == &"nola" and not who.pockets.fish.is_empty():
			return true
		if (kind == &"boof" and who.pockets.have(&"scrap") > 6) or (kind == &"jasper" and who.pockets.have(&"cloth") > 3):
			return true
	return false


## Sends this one on its way now. "from" is the way it comes from, as an angle. False if there is nowhere for it to lie.
func send(kind: StringName, from := INF) -> bool:
	var t := trader(kind)
	if t == null or on_the_way:
		return false
	if not chart.done:
		chart.feel_all(get_world_3d().direct_space_state)
	if not t.boat.come(world.ship, world.players, chart, from):
		until_next = AGAIN
		return false
	on_the_way = t
	last = kind
	t.set_out()
	if world.shark:
		var rest: Variant = world.shark.get(&"_until")
		world.shark.leave(maxf(rest if rest is float and world.shark.state == Shark.State.AWAY else 0.0, Trader.STAY + 130.0)) # the noise of an engine keeps it off
	set_out.emit(t)
	return true


func arrived(t: Trader) -> void:
	var m := memory(t.kind)
	if m.order.is_empty():
		m.order = Market.new_order(t.kind, m.last_order)
	came.emit(t)
	world.saves.soon()
	_redraw_books()


## A squall is coming, or somebody lies down to sleep: they say goodbye early.
func _mind_the_weather() -> void:
	var boat := on_the_way.boat
	if boat.state == Visitor.Way.GOING or boat.state == Visitor.Way.AWAY:
		return
	if is_foul() and boat.aboard().is_empty():
		if boat.state == Visitor.Way.LYING:
			on_the_way.say(&"bye")
		boat.leave()


func _on_gone(t: Trader) -> void:
	if on_the_way == t:
		on_the_way = null
	until_next = randf_range(NEXT.x, NEXT.y)
	went.emit(t)
	world.saves.soon()


# ---------------------------------------------------------------- orders

## Can this person hand over all of this order now?
func can_fill(kind: StringName, who: Player) -> bool:
	var o: Dictionary = memory(kind).order
	if o.is_empty() or not o.taken:
		return false
	if o.has("goods"):
		return who.pockets.have(StringName(o.goods)) >= int(o.n)
	return fish_for(o, who).size() >= int(o.n)


## Which of their fish would do.
func fish_for(o: Dictionary, who: Player) -> Array[Dictionary]:
	var some := fish_of(who)
	some.reverse() # the ones on the string first
	return some.filter(func(f: Dictionary) -> bool: return f.kind == StringName(o.fish)).slice(0, int(o.n))


## Every fish this person could hand over now: in their arms, in the live wells on the raft, and on their string.
## Each is {"kind", "kilos", "alive", "take"}, and calling "take" takes it away. If you take several, start at the end.
## raft_too: false leaves out the ones on the raft, because it is too far off.
func fish_of(who: Player, raft_too := true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var held := who.carrying
	if is_instance_valid(held) and held.get(&"meat") is Dictionary: # a big one in both arms, alive or not
		var alive := not (held.get(&"fish") as Dictionary).is_empty()
		_note(out, held.get(&"fish") if alive else held.get(&"meat"), alive, _let_go_of.bind(who))
	elif is_instance_valid(held) and held.has_method(&"take_fish") and held.get(&"fish") is Dictionary:
		_note(out, held.get(&"fish"), true, Callable(held, &"take_fish"))
	if raft_too and (on_the_way == null or not on_the_way.boat.off_beach):
		for t in world.ship.deck.things():
			if t.has_method(&"take_fish") and t.get(&"fish") is Array:
				var some: Array = t.get(&"fish")
				for i in some.size():
					_note(out, some[i], true, Callable(t, &"take_fish").bind(i))
	for i in who.pockets.fish.size():
		_note(out, who.pockets.fish[i], false, who.pockets.take_fish.bind(i))
	return out


static func _note(out: Array[Dictionary], one: Dictionary, alive: bool, take: Callable) -> void:
	if not one.is_empty() and Species.ALL.has(StringName(one.kind)):
		out.append({"kind": StringName(one.kind), "kilos": float(one.kilos), "alive": alive, "take": take})


static func _let_go_of(who: Player) -> Dictionary:
	var thing := who.hand_over()
	if thing == null:
		return {}
	thing.queue_free()
	return {"gone": true}


func take_order(kind: StringName) -> void:
	memory(kind).order.taken = true
	world.saves.soon()
	_redraw_books()


## Hands it over and gets paid. Gives back how much, or 0.
func fill_order(kind: StringName, who: Player) -> int:
	if not can_fill(kind, who):
		return 0
	var m := memory(kind)
	var o: Dictionary = m.order
	if o.has("goods"):
		who.pockets.pay({StringName(o.goods): int(o.n)})
	else:
		for f in fish_for(o, who): # from the end of each place, so that none of them moves up before it is taken
			(f.take as Callable).call()
	Crew.of(self).earn(int(o.pays))
	m.last_order = o
	m.order = {}
	like(kind, 0.12)
	_redraw_books()
	return int(o.pays)


## The orders you have taken, for the log book: [{"who", "words", "pays"}, ...]
func open_orders() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in traders():
		var o: Dictionary = memory(t.kind).order
		if not o.is_empty() and o.taken:
			out.append({"who": t.title(), "words": o.words, "pays": int(o.pays)})
	return out


## Notes in the log book, if there is one.
func _pin_up() -> void:
	for who in world.players:
		pin_up_for(who)


func pin_up_for(who: Player) -> void:
	for n in who.hud.get_children() if who.hud else []:
		if n.has_method(&"add_page") and not n.has_meta(&"orders"):
			n.set_meta(&"orders", true)
			var page := OrderPage.new()
			page.visits = self
			n.call(&"add_page", "Orders", page)
			_books.append(page)


func _redraw_books() -> void:
	for page in _books:
		if is_instance_valid(page):
			page.queue_redraw()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var met := {}
	for kind in known:
		var m := known[kind]
		met[String(kind)] = {"visits": m.visits, "trust": m.trust, "order": m.order, "last": m.last_order.get("words", "")}
	return {"next": 60.0 if on_the_way else until_next, "last": String(last), "met": met}


func unpack(d: Dictionary) -> void:
	until_next = Saves.number(d, "next", FIRST.x, 5.0, NEXT.y)
	last = StringName(Saves.word(d, "last"))
	known.clear()
	var met := Saves.part(d, "met")
	for t in traders():
		var one := Saves.part(met, String(t.kind))
		if one.is_empty():
			continue
		var m := memory(t.kind)
		m.visits = int(Saves.number(one, "visits", 0, 0, 99999))
		m.trust = Saves.number(one, "trust", 0, 0, 1)
		m.last_order = {"words": Saves.word(one, "last")}
		var o := Saves.part(one, "order")
		for known_one: Dictionary in Market.ORDERS[t.kind]: # only what they really ask for. The words find it again
			if known_one.words == Saves.word(o, "words"):
				m.order = known_one.duplicate()
				m.order["pays"] = int(Saves.number(o, "pays", 20, 1, 2000))
				m.order["taken"] = Saves.yes(o, "taken")
