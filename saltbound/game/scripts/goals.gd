class_name Goals
extends Node
## One clear thing to do next. Nobody has to do it, but doing each one as it comes teaches the whole game.
##
## A goal that is already true when its turn comes is ticked off without a word, so doing things early costs nothing.

signal changed

## In this order. What finishes each one is in _is_done, its words are in _word_it, and its line in the book is in TITLES.
const LIST: Array[StringName] = [
	&"hook", &"gather", &"still", &"drink", &"spear", &"floor", &"shark", &"mend", # staying alive
	&"axe", &"fell", &"rod", &"fish", &"grill", &"cook", &"locker", &"bunk", &"net", &"guard", &"raft_16", # a raft worth living on
	&"trade", &"paddle", &"travel", &"reef", &"spear_fish", &"loom", &"wear", &"workbench", &"furnace", &"metal", # further out
	&"wreck", &"power", &"tiller", &"sail",
	&"voyage", &"first_job", &"bridge", &"supply", # the town
	&"ashore", &"sleep", &"tank", &"pond", &"find", &"cabinet", &"raft_25", # a home
	&"all_jobs", &"all_fish", &"all_finds"]
const TITLES: Dictionary[StringName, String] = {
	&"hook": "Pull something in with the hook", &"gather": "Gather enough for a water still", &"still": "Make a water still", &"drink": "Drink from it",
	&"spear": "Make a spear", &"floor": "Make the raft bigger", &"shark": "Drive the shark off", &"mend": "Mend a chewed floor piece",
	&"axe": "Make an axe", &"fell": "Fell a palm", &"rod": "Make a fishing rod", &"fish": "Land a fish", &"grill": "Make a grill", &"cook": "Cook something",
	&"locker": "Make a locker", &"bunk": "Make a bunk", &"net": "Make a catch net", &"guard": "Hang an edge guard", &"raft_16": "A raft of 16 pieces",
	&"trade": "Trade with a passing boat", &"paddle": "Make a paddle", &"travel": "Take the raft somewhere new", &"reef": "Dive at the reef garden", &"spear_fish": "Spear a fish",
	&"loom": "Make a loom", &"wear": "Put on something new", &"workbench": "Make a workbench", &"furnace": "Make a furnace", &"metal": "Pour a metal bar",
	&"wreck": "Swim into the wreck", &"power": "Bring the wreck to life", &"tiller": "Steer with a tiller", &"sail": "Raise a sail",
	&"voyage": "Sail to Container Town", &"first_job": "Do a job from the board", &"bridge": "Be let up to the bridge", &"supply": "Bring in the water filter",
	&"ashore": "Build on land", &"sleep": "Put a bunk ashore",
	&"tank": "A living fish in a tank", &"pond": "A big one in the pond", &"find": "Find a treasure", &"cabinet": "Show treasure in a cabinet", &"raft_25": "A raft of 25 pieces",
	&"all_jobs": "Every kind of job", &"all_fish": "Every kind of fish", &"all_finds": "Every treasure"}
## Goals that are about making one thing. They wait until that recipe is in the list.
const MAKES: Dictionary[StringName, StringName] = {
	&"still": &"still", &"gather": &"still", &"drink": &"still", &"spear": &"spear", &"floor": &"floor", &"axe": &"axe", &"fell": &"axe", &"rod": &"rod", &"fish": &"rod",
	&"grill": &"grill", &"cook": &"grill", &"locker": &"locker", &"bunk": &"bunk", &"net": &"net", &"guard": &"guard", &"paddle": &"paddle", &"travel": &"paddle",
	&"loom": &"loom", &"workbench": &"workbench", &"furnace": &"furnace", &"metal": &"furnace", &"tiller": &"tiller", &"sail": &"sail", &"tank": &"tank", &"cabinet": &"cabinet"}
## Where to look for what you are short of.
const WHERE: Dictionary[StringName, String] = {
	&"scrap": "look in barrels and crates", &"stone": "stones lie about on the island", &"twine": "pull it from the flax on the island", &"palm_leaf": "a felled palm has plenty",
	&"cloth": "weave it on a loom", &"metal": "melt scrap in a furnace", &"glass": "melt sand in a furnace", &"rubber": "cut up tyres at a workbench", &"sand": "scoop it up on a beach"}
const TICK_TIME := 1.8 ## seconds a finished goal stays up with its tick

var now := "" ## what to do next, in words. Nothing means there is nothing left to suggest
var how := "" ## and how to do it, or how far along it is
var which := &"" ## the goal those words are about
var ticked := false ## it has just been done, and the next one is coming

var _done: Dictionary[StringName, bool] = {}
var _seen: Dictionary[StringName, int] = {} ## things that happened, and how many times
var _ticked_for := 0.0
var _until_look := 0.0
var _page: TodoPage = null # in the log book
var _parched := 0 # how badly you needed a drink when you were last told
var _shark: Shark = null

@onready var player: Player = get_parent()


func _ready() -> void:
	await player.ready # the parts of a player are ready before the player is
	player.hooked.connect(func(_f: Flotsam) -> void: _count(&"hooked"))
	player.grabbed.connect(_on_grabbed)
	player.needs.drank.connect(func() -> void: _count(&"drank"))
	player.mended.connect(func() -> void: _count(&"mended"))
	for shark: Shark in get_tree().get_nodes_in_group(&"creatures").filter(func(c: Node) -> bool: return c is Shark):
		_shark = shark
		shark.bit.connect(func(_cell: Vector2i) -> void: _count(&"bitten"))
		shark.driven_off.connect(func(_by: Player) -> void: _count(&"drove_off"))
	player.controls.device_changed.connect(func() -> void: _until_look = 0.0)


## Two people on one raft have the same list, and what one of them does is done for both.
func share(with: Goals) -> void:
	for id in _done:
		with._done[id] = true
	for what in _seen:
		with._seen[what] = maxi(with._seen.get(what, 0), _seen[what])
	_done = with._done
	_seen = with._seen


## Anything in the game may say that something has happened:  Goals.tell(who, &"traded")
static func tell(who: Player, what: StringName) -> void:
	if is_instance_valid(who) and who.goals:
		who.goals._count(what)


## Has this happened to them before? It is remembered with the game, like everything that tell() counts.
func has_seen(what: StringName) -> bool:
	return _seen.has(what)


func is_done(id: StringName) -> bool:
	return _done.has(id)


func _process(delta: float) -> void:
	_until_look -= delta
	_ticked_for -= delta
	if _until_look <= 0.0:
		_until_look = 0.2
		_watch_your_water()
		if _ticked_for <= 0.0:
			_look()


func _on_grabbed(_f: Flotsam) -> void:
	if _seen.has(&"hooked"):
		_count(&"hauled_in")


func _count(what: StringName) -> void:
	_seen[what] = _seen.get(what, 0) + 1
	_until_look = 0.0


## Finds the first goal that still needs doing and puts it on screen.
func _look() -> void:
	if _page == null and LogBook.of(player):
		_page = TodoPage.new()
		_page.goals = self
		LogBook.of(player).add_page("To do", _page)
	if _show_job():
		return
	for id in LIST:
		if _done.has(id):
			if id == which and not ticked: # your mate has just done it
				_tick()
				return
			continue
		if _is_done(id):
			_done[id] = true
			if id == which:
				_tick()
				return
		elif _matters(id):
			_show(id)
			return
	_show(&"home")


## While a job is on, what it says comes first: what to do on the first line, and how on the second.
func _show_job() -> bool:
	var jobs := Jobs.of(self)
	var lines := jobs.words(player).split("\n", true, 1) if jobs else PackedStringArray()
	if lines.is_empty() or lines[0] == "":
		return false
	var more := lines[1] if lines.size() > 1 else ""
	if which != &"job" or ticked or now != lines[0] or how != more:
		which = &"job"
		ticked = false
		now = lines[0]
		how = more
		changed.emit()
	return true


func _tick() -> void:
	ticked = true
	how = ""
	_ticked_for = TICK_TIME
	player.sounds.play("done", -21.0, 0.0)
	changed.emit()


func _show(id: StringName) -> void:
	var words := _word_it(id)
	if id != which or ticked or words[0] != now or words[1] != how:
		which = id
		ticked = false
		now = words[0]
		how = words[1]
		changed.emit()


# ---------------------------------------------------------------- the goals

func _is_done(id: StringName) -> bool:
	var crew := Crew.of(self)
	var town := Town.of(self)
	match id:
		&"hook": return _seen.has(&"hauled_in")
		&"gather": return player.pockets.can_pay(_cost(&"still")) or _stands(&"still")
		&"still", &"locker", &"bunk", &"grill", &"loom", &"workbench", &"furnace", &"tiller", &"sail": return _stands(id)
		&"drink": return _seen.has(&"drank")
		&"spear", &"axe", &"rod", &"paddle": return player.hands.has(id)
		&"floor": return _floors() > Deck.FIRST.size()
		&"shark": return _seen.has(&"drove_off")
		&"mend": return _seen.has(&"mended")
		&"net": return _any(func(p: FloorPiece) -> bool: return p.kind == &"net")
		&"guard": return _any(func(p: FloorPiece) -> bool: return p.guarded)
		&"fell": return get_tree().get_nodes_in_group(&"palms").any(func(p: Palm) -> bool: return p.state != Palm.State.STANDING)
		&"fish": return crew != null and not crew.fish.is_empty()
		&"cook": return [&"grilled_fish", &"grilled_crab", &"stew"].any(func(k: StringName) -> bool: return player.pockets.have(k) > 0)
		&"trade": return _seen.has(&"traded")
		&"travel": return _ship != null and Vector2(_ship.global_position.x, _ship.global_position.z).length() > 60.0
		&"reef": return player.depth > 2.0 and _is_at(&"reef")
		&"wreck": return player.depth > 1.0 and _is_at(&"wreck")
		&"spear_fish": return _seen.has(&"speared")
		&"wear": return player.outfit.worn.values().any(func(k: StringName) -> bool: return not Outfit.START.values().has(k))
		&"metal": return player.pockets.have(&"metal") > 0
		&"power": return _seen.has(&"power")
		&"voyage": return town != null and town.seen
		&"first_job": return town != null and town.jobs_done > 0
		&"bridge": return town != null and town.jobs_done >= Town.TO_THE_BRIDGE
		&"supply": return town != null and (town.berth or town.sold_out)
		&"all_jobs": return _kinds_of_job() >= Town.GROWS.size()
		&"ashore": return not _houses().is_empty()
		&"sleep": return _houses().any(func(d: Deck) -> bool: return d.things().any(func(t: Thing) -> bool: return t.kind == &"bunk"))
		&"tank": return _seen.has(&"tank")
		&"pond": return _seen.has(&"pond")
		&"find": return crew != null and not crew.treasure.is_empty()
		&"cabinet": return _seen.has(&"cabinet")
		&"all_fish": return crew != null and crew.fish.size() >= Species.ALL.size()
		&"all_finds": return crew != null and crew.treasure.size() >= Treasures.ALL.size()
		&"raft_16": return _floors() >= 16
		&"raft_25": return _floors() >= 25
	return false


## Some goals only make sense at the right moment. The rest carry on without them.
func _matters(id: StringName) -> bool:
	if MAKES.has(id) and not Catalogue.RECIPES[MAKES[id]].get("ready", true):
		return false
	match id:
		&"shark": return _seen.has(&"bitten") and _shark != null and _shark.state != Shark.State.AWAY
		&"mend": return _any(func(p: FloorPiece) -> bool: return p.bites > 0)
		&"trade":
			var visits := Visits.of(self)
			return visits != null and visits.on_the_way != null
		&"wreck", &"power": return get_tree().has_group(&"wreck")
		&"voyage", &"first_job", &"bridge", &"all_jobs": return get_tree().has_group(&"town_place")
		&"supply": return get_tree().has_group(&"town_place") and get_tree().has_group(&"supply_run")
		&"pond": return get_tree().has_group(&"pond")
		&"find": return get_tree().has_group(&"treasure_hunt")
	return true


## [what to do, how to do it]
func _word_it(id: StringName) -> Array[String]:
	var c := player.controls
	var press := func(action: StringName) -> String: return "[%s]" % c.button_name(action)
	match id:
		&"hook":
			if player.hands.hook.state in [HookTool.State.OUT, HookTool.State.FLYING]:
				return ["Pull the hook in", "Hold %s. It brings back whatever it caught" % press.call(&"use_tool")]
			return ["Throw the hook at something floating past", "Hold %s to wind up, and let go to throw" % press.call(&"use_tool")]
		&"gather":
			return ["Gather enough for a water still", _so_far(_cost(&"still"))]
		&"still":
			return ["Make a water still", _make(&"still", "then choose where it goes")]
		&"drink":
			if not _stands(&"still"): # it was taken apart again
				return ["Have a drink from the still", _make(&"still", "then choose where it goes")]
			for t in _things():
				if t is Still and (t as Still).full >= 1.0:
					return ["Have a drink from the still", "A bottle is ready. Look at the still and press %s" % press.call(&"interact")]
			return ["Have a drink from the still", "It fills a bottle in about a minute"]
		&"spear":
			return ["Make a spear before the shark finds you", _make(&"spear", "")]
		&"floor":
			return ["Make the raft bigger", _make(&"floor", "then choose a spot beside the raft")]
		&"shark":
			if not player.hands.has(&"spear"):
				return ["Drive the shark off", _make(&"spear", "")]
			if _shark and _shark.hits > 0:
				return ["Drive the shark off", "%d of %d hits. Wait for it to come back" % [_shark.hits, _shark.hits_to_scare]]
			return ["Drive the shark off", "Hit it with the spear when it comes close. %d good hits will do it" % (_shark.hits_to_scare if _shark else 3)]
		&"mend":
			if not player.pockets.can_pay(Builder.MEND):
				return ["Mend the chewed floor piece", _so_far(Builder.MEND)]
			return ["Mend the chewed floor piece", "Press %s and pick Floor piece, then look at the chewed one" % press.call(&"bag")]
		&"net":
			return ["Make a catch net", _make(&"net", "and put it where things drift in")]
		&"guard":
			return ["Hang an edge guard", _make(&"guard", "The shark can't bite the piece it hangs on")]
		&"locker":
			return ["Make a locker", _make(&"locker", "What is in it is safe if you pass out")]
		&"bunk":
			return ["Make a bunk", _make(&"bunk", "You can rest there, and wake there if you pass out")]
		&"axe":
			return ["Make an axe", _make(&"axe", "")]
		&"fell":
			return ["Fell a palm on the island", "Cut low, and keep hitting the same cut. It falls away from the side you cut" if player.hands.has(&"axe") else _make(&"axe", "")]
		&"rod":
			return ["Make a fishing rod", _make(&"rod", "")]
		&"fish":
			return ["Land a fish", "Hold %s to swing the rod and let go to cast. Strike when the float goes right under" % press.call(&"use_tool") if player.hands.has(&"rod") else _make(&"rod", "")]
		&"grill":
			return ["Make a grill", _make(&"grill", "then choose where it goes")]
		&"cook":
			return ["Cook what you catch", "Put fish and firewood on the grill, and take it off before it burns" if _stands(&"grill") else _make(&"grill", "then choose where it goes")]
		&"trade":
			return ["A boat is coming by to trade", "Stay where you are. Once it lies still, go over and talk"]
		&"paddle":
			return ["Make a paddle", _make(&"paddle", "")]
		&"travel":
			return ["Take the raft somewhere new", "Haul up the anchor, then paddle. The gull rocks, the sandbar and the reef are all in sight"]
		&"reef":
			return ["Dive at the reef garden", _way_to(&"reef")]
		&"spear_fish":
			return ["Spear a fish", "Dive with the spear, get close, and hold %s to draw it" % press.call(&"use_tool") if player.hands.has(&"spear") else _make(&"spear", "")]
		&"loom":
			return ["Make a loom", _make(&"loom", "It weaves twine into cloth")]
		&"wear":
			return ["Make something to wear", "A palm leaf hat needs no bench. Most other things to wear need a loom or a workbench"]
		&"workbench":
			return ["Make a workbench", _make(&"workbench", "then choose where it goes")]
		&"furnace":
			return ["Make a furnace", _make(&"furnace", "then choose where it goes")]
		&"metal":
			return ["Pour a metal bar", "Put in scrap, burn timber or charcoal under it, and work the bellows" if _stands(&"furnace") else _make(&"furnace", "then choose where it goes")]
		&"wreck":
			return ["Swim into the wreck", _way_to(&"wreck")]
		&"power":
			return ["Bring the wreck back to life", "Its engine still turns, if you find what is missing"]
		&"tiller", &"sail":
			var crew := Crew.of(self)
			var what := "a tiller" if id == &"tiller" else "a sail"
			if crew and not crew.knows(id):
				return ["Find the plans for " + what, "Sailors left them somewhere in the wreck"]
			return ["Make " + what, _make(id, "then choose where it goes")]
		&"voyage":
			return ["Sail to Container Town", "%s. Pack water, and follow the bell buoys in" % _way_to(&"town") if not _is_at(&"town") else "Here it is"]
		&"first_job":
			var ropes := Mooring.of(self)
			if ropes and ropes.state == Mooring.State.FREE and player.ship and not player.ship is Plot and _is_at(&"town"): # they are only just coming in
				return ["Do a job for the town", "Tie up under the big sign for visitors, then read the board"]
			return ["Do a job for the town", _in_town("Three notes hang on the board on the pontoon. Take one by day")]
		&"bridge":
			return ["Do another job for the town", _in_town("%d of %d. Then the harbour boss will see you" % [Town.of(self).jobs_done, Town.TO_THE_BRIDGE])]
		&"supply":
			return ["See Marrow, the harbour boss", _in_town("Up on the bridge of the ship. Something is wrong with the water")]
		&"all_jobs":
			return ["Do every kind of job once", _in_town("%d of %d kinds so far" % [_kinds_of_job(), Town.GROWS.size()])]
		&"ashore":
			return ["Build on the home island", "Stand on land and press %s. A floor on posts comes first" % press.call(&"build")]
		&"sleep":
			return ["Put a bunk ashore", _make(&"bunk", "and put it on a floor on land")]
		&"tank":
			return ["Keep a small fish in a tank", "Bring it home alive in a bucket" if _stands(&"tank") else _make(&"tank", "then choose where it goes")]
		&"pond":
			return ["Let a big one live in the pond", "Bring it home alive in a live well, and carry it to the cut off end of the lagoon"]
		&"find":
			return ["Find a treasure", "Look for bottles with a map in them, and dig where the map says"]
		&"cabinet":
			return ["Show your treasure in a cabinet", "Carry a treasure to it" if _stands(&"cabinet") else _make(&"cabinet", "then choose where it goes")]
		&"all_fish":
			return ["Catch every kind of fish", "%d of %d so far. The book says where each one lives" % [Crew.of(self).fish.size(), Species.ALL.size()]]
		&"all_finds":
			return ["Find every treasure", "%d of %d so far" % [Crew.of(self).treasure.size(), Treasures.ALL.size()]]
		&"raft_16":
			return ["Make the raft 16 pieces big", "%d of 16 so far" % _floors()]
		&"raft_25":
			return ["Make the raft 25 pieces big", "%d of 25 so far" % _floors()]
	return ["This raft is a home now", "Keep going, and build it your way"]


## What is still short, or else how to make it.
func _make(kind: StringName, then: String) -> String:
	if not player.pockets.can_pay(_cost(kind)):
		var short := player.pockets.short_of(_cost(kind))
		for good in WHERE:
			if short.has(good):
				return "%s   (%s)" % [_so_far(_cost(kind)), WHERE[good]]
		return _so_far(_cost(kind))
	var bench: StringName = Catalogue.RECIPES[kind].get("at", &"")
	var press := "%s [%s] and pick %s" % ["At a %s, press" % Catalogue.RECIPES[bench].name.to_lower() if bench else "Press", player.controls.button_name(&"bag"), Catalogue.RECIPES[kind].name]
	if then == "":
		return press
	return press + (". " if then[0] == then[0].to_upper() else ", ") + then


## "Timber 1 of 2,  plastic 3 of 4"
func _so_far(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for kind: StringName in Catalogue.GOODS:
		if cost.has(kind):
			parts.append("%s %d of %d" % [Catalogue.GOODS[kind] if parts.is_empty() else Catalogue.GOODS[kind].to_lower(), mini(player.pockets.have(kind), cost[kind]), cost[kind]])
	return ",  ".join(parts)


func _cost(kind: StringName) -> Dictionary:
	return Catalogue.RECIPES[kind].cost


# ---------------------------------------------------------------- looking at the raft
# The raft is the one you last stood on, so goals still count while you swim.

var _ship: Ship = null


func _deck() -> Deck:
	if player.ship and not player.ship is Visitor and not player.ship is AdriftBoat and not player.ship is Plot: # a trader's boat is not your raft
		_ship = player.ship
	if _ship == null:
		_ship = Drift.of(player).ship
	return _ship.deck


func _things() -> Array[Thing]:
	return Land.all_things(player)


## Does one of these stand on the raft, or in a building on land?
func _stands(kind: StringName) -> bool:
	for t in Land.all_things(self):
		if t.kind == kind:
			return true
	return false


## The decks of buildings on land.
func _houses() -> Array[Deck]:
	return Land.decks(self).filter(func(d: Deck) -> bool: return d.get_parent() is Plot)


func _is_at(place: StringName) -> bool:
	return Places.far_from(place, player.global_position.x, player.global_position.z) < float(Places.ALL[place].wide)


## "120 m off, to the left"
func _way_to(place: StringName) -> String:
	var off: Vector2 = Places.ALL[place].at - Vector2(player.global_position.x, player.global_position.z)
	var far := maxf(off.length() - float(Places.ALL[place].wide), 0.0)
	if far < 1.0 and place != &"town":
		return "You are there. Take a breath and go down"
	far = maxf(far, 1.0)
	var look := -player.camera.global_basis.z # the way you look. The body itself never turns
	var turn := wrapf(Vector2(look.x, look.z).angle_to(off), -PI, PI)
	var side := "straight ahead" if absf(turn) < 0.35 else ("behind you" if absf(turn) > 2.5 else ("to your right" if turn > 0.0 else "to your left"))
	return "%d m off, %s" % [int(ceilf(far / 10.0)) * 10, side]


## What to do once you are in Container Town, or else which way it is.
func _in_town(there: String) -> String:
	return there if _is_at(&"town") else "Container Town is " + _way_to(&"town")


## How many of the nine kinds of job this crew has done. Each kind has its own thing in the town that is there afterwards.
func _kinds_of_job() -> int:
	var town := Town.of(self)
	return Town.GROWS.keys().filter(func(kind: StringName) -> bool: return town.grown.has(Town.GROWS[kind][0])).size() if town else 0


func _any(right: Callable) -> bool:
	for cell in _deck().floors:
		if right.call(_deck().floors[cell]):
			return true
	return false


func _floors() -> int:
	var n := 0
	for cell in _deck().floors:
		n += int(_deck().floors[cell].kind == &"floor")
	return n


# ---------------------------------------------------------------- keeping an eye out

## Says so when you need a drink, once each time you run low.
func _watch_your_water() -> void:
	var water := player.needs.water
	var need := 2 if water <= 0.0 else (1 if water < Needs.THIRSTY else 0)
	if need > _parched:
		var ready := false
		for t in _things():
			ready = ready or (t is Still and (t as Still).full >= 1.0)
		var where := "The still has a bottle ready" if ready else ("The still is filling a bottle" if _stands(&"still") else "Make a water still")
		player.say(("You are out of water and it is hurting you\n" if need == 2 else "You are thirsty, and it is slowing you down\n") + where, 6.0)
		_parched = need
	elif water > 45.0:
		_parched = 0


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var seen := {}
	for what in _seen:
		seen[what] = _seen[what]
	return {"done": _done.keys(), "seen": seen}


func unpack(d: Dictionary) -> void:
	_done.clear()
	_seen.clear()
	if d.get("done") is Array:
		for id: Variant in d.done:
			if id is String and LIST.has(StringName(id)):
				_done[StringName(id)] = true
	if d.get("seen") is Dictionary:
		for what: Variant in d.seen:
			if (d.seen[what] is float or d.seen[what] is int) and what is String:
				_seen[StringName(what)] = int(clampf(d.seen[what], 0.0, 1e6))
	which = &""
	ticked = false
	_ticked_for = 0.0
	_until_look = 0.0
