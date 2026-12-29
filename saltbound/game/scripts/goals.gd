class_name Goals
extends Node
## One clear thing to do next. Nobody has to do it, but doing each one as it comes teaches the whole game.
##
## A goal that is already true when its turn comes is ticked off without a word, so doing things early costs nothing.

signal changed

## In this order. What finishes each one is in _is_done, and its words are in _word_it.
const LIST: Array[StringName] = [&"hook", &"gather", &"still", &"drink", &"spear", &"floor", &"shark", &"mend", &"net", &"guard", &"locker", &"bunk", &"raft_16", &"raft_25"]
const TICK_TIME := 1.8 ## seconds a finished goal stays up with its tick

var now := "" ## what to do next, in words. Nothing means there is nothing left to suggest
var how := "" ## and how to do it, or how far along it is
var which := &"" ## the goal those words are about
var ticked := false ## it has just been done, and the next one is coming

var _done: Dictionary[StringName, bool] = {}
var _seen: Dictionary[StringName, int] = {} ## things that happened, and how many times
var _ticked_for := 0.0
var _until_look := 0.0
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
	for id in LIST:
		if _done.has(id):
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
	match id:
		&"hook": return _seen.has(&"hauled_in")
		&"gather": return player.pockets.can_pay(_cost(&"still")) or _stands(&"still")
		&"still", &"locker", &"bunk": return _stands(id)
		&"drink": return _seen.has(&"drank")
		&"spear": return player.hands.has(&"spear")
		&"floor": return _floors() > Deck.FIRST.size()
		&"shark": return _seen.has(&"drove_off")
		&"mend": return _seen.has(&"mended")
		&"net": return _any(func(p: FloorPiece) -> bool: return p.kind == &"net")
		&"guard": return _any(func(p: FloorPiece) -> bool: return p.guarded)
		&"raft_16": return _floors() >= 16
		&"raft_25": return _floors() >= 25
	return false


## Some goals only make sense at the right moment. The rest carry on without them.
func _matters(id: StringName) -> bool:
	match id:
		&"shark": return _seen.has(&"bitten") and _shark != null and _shark.state != Shark.State.AWAY
		&"mend": return _any(func(p: FloorPiece) -> bool: return p.bites > 0)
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
		&"raft_16":
			return ["Make the raft 16 pieces big", "%d of 16 so far" % _floors()]
		&"raft_25":
			return ["Make the raft 25 pieces big", "%d of 25 so far" % _floors()]
	return ["This raft is a home now", "Keep going, and build it your way"]


## What is still short, or else how to make it.
func _make(kind: StringName, then: String) -> String:
	if not player.pockets.can_pay(_cost(kind)):
		var words := _so_far(_cost(kind))
		return words + ("   (look in barrels and crates)" if player.pockets.short_of(_cost(kind)).has(&"scrap") else "")
	var press := "Press [%s] and pick %s" % [player.controls.button_name(&"bag"), Catalogue.RECIPES[kind].name]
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
	if player.ship:
		_ship = player.ship
	if _ship == null:
		_ship = Drift.of(player).ship
	return _ship.deck


func _things() -> Array[Thing]:
	return _deck().things()


func _stands(kind: StringName) -> bool:
	for t in _things():
		if t.kind == kind:
			return true
	return false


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
