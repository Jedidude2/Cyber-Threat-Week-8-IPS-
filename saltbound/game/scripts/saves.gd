class_name Saves
extends Node
## Keeps the game by itself. There is nothing to press.
##
## Any node in the group "kept" is saved with the rest. It needs  const KEPT_AS := "a name",  pack() -> Dictionary  and
## unpack(d: Dictionary). The same goes for a part of a player, such as the Outfit: a child with a KEPT_AS is saved with
## that person. A file can be damaged or old, so unpack() must cope with anything: read it with number(), word(), yes(),
## part() and list() below, which never fail.
##
## Everything worth keeping goes into one small text file. A new file is written beside the old ones and read back
## before it takes their place, so there are up to three good copies at any time. If the newest one is damaged,
## the next one is used. The files are in the "saves" folder: in the editor, Project, Open User Data Folder.

signal saved(worked: bool)

const FOLDER := "user://saves/"
const COPIES: Array[String] = ["raft_1.json", "raft_2.json", "raft_3.json"] ## newest first
const FRESH := "raft_new.json" ## being written, not checked yet
const BEFORE := "before.json" ## the raft you had before you last started again
const DAMAGED := "damaged.json" ## the last file that could not be read, kept in case someone wants to look at it
const VERSION := 2
const EVERY := 60.0 ## seconds between saves
const EVERY_IN_A_BROWSER := 15.0 ## a tab closes without a word, so there is no last chance to save
const AFTER_BUILDING := 2.0 ## seconds after the raft changes
const NOT_KEPT := "This browser won't keep your raft once the page is closed"

const LEAST_HEALTH := 20.0 ## nobody comes back to a raft they are about to pass out on
const LEAST_WATER := 10.0
const MOST_BAGS := 40

## Tests and pictures play the game too. They start with a new raft and save nothing, unless this is on.
static var in_tests_too := false

@export var world: World

var played := 0.0 ## seconds spent on this raft, all told
var times := 0 ## how many times this raft has been saved
var news := "" ## something the player has to be told about their saves, once
var problem := "" ## why the last save did not work, if it didn't

var _until := _every()
var _last := ""
var _over := false # this raft has been given up, so nothing more may be written
var _said_problem := false
var _away: Array[Dictionary] = [] # people who are not playing just now, as they were when they left


func working() -> bool:
	return not _over and (in_tests_too or get_tree().get_script() == null) # tests and pictures run from a script of their own


## One line for the menu.
func in_words() -> String:
	if not working():
		return ""
	if problem != "":
		return problem
	return NOT_KEPT if _wont_last() else "Your raft is saved"


## Some browsers, and private windows in most of them, throw away what a page has stored.
func _wont_last() -> bool:
	return OS.has_feature("web") and not OS.is_userfs_persistent()


func _process(delta: float) -> void:
	played += delta
	_until -= delta
	if _until <= 0.0:
		save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_now()


static func _every() -> float:
	return EVERY_IN_A_BROWSER if OS.has_feature("web") else EVERY


## Something was built or lost, so don't wait a whole minute.
func soon() -> void:
	_until = minf(_until, AFTER_BUILDING)


# ---------------------------------------------------------------- saving

## Saves straight away. True if it is safely stored, or if there was nothing new to store.
func save_now() -> bool:
	if not working():
		return false
	_until = _every()
	var body := JSON.stringify(_gather(), "\t")
	if body == _last:
		return true
	var text := "{\n\t\"number\": %d,\n\t\"played\": %d,%s" % [times + 1, roundi(played), body.substr(1)]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(FOLDER + FRESH, FileAccess.WRITE)
	var fine := f != null
	if fine:
		f.store_string(text)
		f.flush()
		fine = f.get_error() == OK
		f.close()
	fine = fine and FileAccess.get_file_as_string(FOLDER + FRESH) == text # never trust a file that has not been read back
	if fine:
		_make_newest() # if something else has the file open this waits for the next save. Loading looks at the fresh one first
		times += 1
		_last = body
		problem = ""
	else:
		problem = "Your raft can't be saved. The disk may be full"
		if not _said_problem:
			_said_problem = true
			for who in world.players:
				who.say(problem, 8.0)
	saved.emit(fine)
	return fine


## Moves each copy down a place and puts the checked new file at the top.
func _make_newest() -> void:
	var d := DirAccess.open(FOLDER)
	if d == null:
		return
	if d.file_exists(COPIES[0]):
		for i in range(COPIES.size() - 1, 0, -1):
			if d.file_exists(COPIES[i - 1]):
				d.rename(COPIES[i - 1], COPIES[i])
	d.rename(FRESH, COPIES[0])


func _gather() -> Dictionary:
	var people: Array[Dictionary] = []
	for who in world.players:
		people.append(pack_person(who))
	for i in range(people.size(), _away.size()):
		people.append(_away[i])
	var kept := {}
	for n in get_tree().get_nodes_in_group(&"kept"):
		if _kept_as(n) != "" and not n.is_queued_for_deletion():
			kept[_kept_as(n)] = n.call(&"pack")
	return {"version": VERSION, "deck": world.ship.deck.pack(), "bags": world.drift.pack(), "people": people, "shark": world.shark.pack(), "kept": kept}


## The name something is saved under, or nothing if it isn't.
static func _kept_as(n: Node) -> String:
	var script := n.get_script() as Script
	return str(script.get_script_constant_map().get("KEPT_AS", "")) if script else ""


static func parts_of(who: Player) -> Array[Node]:
	return who.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return _kept_as(n) != "")


## Remembers someone who stops playing, so that they come back as they were.
func remember(which: int, person: Dictionary) -> void:
	while _away.size() <= which:
		_away.append({})
	_away[which] = as_from_a_file(person)


## The same person as they would be after saving and loading, so that nothing depends on whether that has happened.
static func as_from_a_file(person: Dictionary) -> Dictionary:
	return _clean_people([JSON.parse_string(JSON.stringify(person))])[0]


## The last that is known about person number "which". Nothing if they have never played.
func person(which: int) -> Dictionary:
	return _away[which] if which < _away.size() else {}


func pack_person(who: Player) -> Dictionary:
	var goods := {}
	for kind in who.pockets.goods:
		if who.pockets.goods[kind] > 0:
			goods[kind] = who.pockets.goods[kind]
	var parts := {}
	for n in parts_of(who):
		parts[_kept_as(n)] = n.call(&"pack")
	return {
		"goods": goods, "fish": who.pockets.fish.duplicate(true), "tools": who.hands.tools.duplicate(), "holding": who.hands.holding,
		"health": snappedf(who.needs.health, 0.1), "water": snappedf(who.needs.water, 0.1), "food": snappedf(who.needs.food, 0.1), "tired": snappedf(who.needs.until_tired, 0.1),
		"goals": who.goals.pack(), "parts": parts,
	}


# ---------------------------------------------------------------- loading

## Puts back the newest raft that can be read. True if there was one.
func load_game() -> bool:
	if not working():
		return false
	if _wont_last():
		news = NOT_KEPT
	var game := {}
	var from := ""
	var damaged: Array[String] = []
	for title: String in [FRESH] + COPIES: # newest first, and the first one that can be read will do
		if FileAccess.file_exists(FOLDER + title):
			game = read(FOLDER + title)
			if not game.is_empty():
				from = title
				break
			damaged.append(title)
	var d := DirAccess.open(FOLDER)
	for title in damaged: # out of the way, or it would push out a good copy
		d.rename(title, DAMAGED)
	if game.is_empty():
		if not damaged.is_empty():
			news = "Your saved raft was damaged and can't be read, so here is a new one"
		return false
	if not damaged.is_empty():
		news = "The last save was damaged, so this is the one before it"
	if from == FRESH: # the game stopped just before it was moved into place
		_make_newest()
	elif d.file_exists(FRESH):
		d.remove(FRESH)
	_put_back(game)
	return true


func _put_back(game: Dictionary) -> void:
	times = game.number
	played = game.played
	world.ship.deck.unpack(game.deck)
	for bag: Dictionary in game.bags:
		world.drift.make_from(bag)
	_away.assign(game.people)
	for who in world.players:
		unpack_person(who, person(who.number))
	world.shark.unpack(game.shark)
	for n in get_tree().get_nodes_in_group(&"kept"):
		if _kept_as(n) != "":
			n.call(&"unpack", part(game.kept, _kept_as(n)))


## Gives a player everything that was saved about them.
func unpack_person(who: Player, d: Dictionary) -> void:
	if d.is_empty():
		return
	who.pockets.goods.assign(d.goods)
	who.pockets.fish.assign(d.fish)
	who.pockets.changed.emit()
	who.hands.tools.assign(d.tools)
	who.hands.hold(StringName(d.holding))
	who.needs.health = d.health
	who.needs.water = d.water
	who.needs.food = d.food
	who.needs.until_tired = d.tired
	who.goals.unpack(d.goals)
	for n in parts_of(who):
		n.call(&"unpack", part(d.parts, _kept_as(n)))


## Gives up this raft and starts with a new one. The old one is kept as before.json, in case it was a mistake.
func start_again() -> void:
	if working():
		save_now()
		var d := DirAccess.open(FOLDER)
		if d:
			if d.file_exists(COPIES[0]):
				d.copy(FOLDER + COPIES[0], FOLDER + BEFORE)
			for title: String in [FRESH] + COPIES:
				if d.file_exists(title):
					d.remove(title)
	_over = true
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- reading a file nobody has vouched for

## What is in a file, with everything in it checked. Empty if it can't be used at all.
## Things this version doesn't know are left out, and things that are missing get their usual value.
static func read(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 2 or bytes[0] != 0x7B or bytes[bytes.size() - 1] != 0x7D: # "{" and "}"
		return {}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	if not d.get("deck") is Array or not d.get("people") is Array:
		return {}
	return {
		"version": int(number(d, "version", 1, 1, 1e6)), "number": int(number(d, "number", 0, 0, 1e12)), "played": number(d, "played", 0, 0, 1e9),
		"deck": _clean_deck(d.deck), "bags": _clean_bags(list(d, "bags")), "people": _clean_people(d.people),
		"shark": {"clock": number(part(d, "shark"), "clock", 0, 0, 1e9), "said": int(number(part(d, "shark"), "said", 0, 0, 99))},
		"kept": part(d, "kept"),
	}


static func _clean_deck(from: Array) -> Array:
	return clean_deck(from, false)


## The pieces of the raft, or of a building on land, with everything in them checked.
static func clean_deck(from: Array, on_land: bool) -> Array:
	var found: Dictionary[Vector2i, Dictionary] = {}
	var above: Dictionary[Vector4i, Dictionary] = {} # floors further up, walls and all the rest of a house
	for one: Variant in from:
		if not one is Dictionary:
			continue
		var d: Dictionary = one
		var kind := word(d, "kind")
		var cell := Vector2i(roundi(number(d, "x", 999, -999, 999)), roundi(number(d, "y", 999, -999, 999)))
		var storey := int(number(d, "storey", 0, 0, Deck.STOREYS - 1))
		if maxi(absi(cell.x), absi(cell.y)) > (40 if on_land else Deck.FARTHEST + 1):
			continue
		if kind == "upper" and storey > 0:
			var piece := {"x": cell.x, "y": cell.y, "kind": kind, "storey": storey}
			_clean_things(d, piece)
			above[Vector4i(cell.x, cell.y, -1, storey)] = piece
			continue
		if Frame.is_part(StringName(kind)):
			var spot := int(number(d, "place", -1, -1, Frame.Place.SIDE + 3))
			if Frame.fits(StringName(kind), spot):
				above[Vector4i(cell.x, cell.y, spot, storey)] = {"x": cell.x, "y": cell.y, "kind": kind, "place": spot, "storey": storey, "turn": int(number(d, "turn", 0, 0, 3)), "open": yes(d, "open")}
			continue
		if kind not in (["floor"] if on_land else ["floor", "net"]) or found.has(cell) or not (on_land or Deck.in_reach(cell)):
			continue
		var first := Deck.FIRST.has(cell) and not on_land
		var piece := {"x": cell.x, "y": cell.y, "kind": "floor" if first else kind, "guard": yes(d, "guard") and not on_land,
			"bites": 0 if first or on_land else int(number(d, "bites", 0, 0, FloorPiece.BITES - 1)), "holds": {}}
		if piece.kind == "net":
			var caught := []
			for f: Variant in list(part(d, "holds"), "held").slice(0, CatchNet.ROOM):
				if f is Dictionary and Drift.LUCK.has(StringName(word(f, "kind"))):
					caught.append({"kind": word(f, "kind"), "loot": clean_goods(part(f, "loot"), 99), "x": number(f, "x", 0, -0.4, 0.4), "z": number(f, "z", 0, -0.4, 0.4)})
			piece.holds = {"held": caught}
		else:
			_clean_things(d, piece)
		found[cell] = piece
	if on_land:
		return found.values() + above.values()
	# Only what still hangs together with the middle of the raft.
	var seen: Dictionary[Vector2i, bool] = {}
	var todo: Array[Vector2i] = Deck.FIRST.duplicate()
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		for side in Deck.SIDES:
			if found.has(cell + side):
				todo.append(cell + side)
	return found.keys().filter(func(cell: Vector2i) -> bool: return seen.has(cell)).map(func(cell: Vector2i) -> Dictionary: return found[cell]) + above.values()


## What stands on one floor piece.
static func _clean_things(d: Dictionary, piece: Dictionary) -> void:
	if part(d, "thing").has("kind"):
		var thing := _clean_thing(part(d, "thing"))
		if not thing.is_empty():
			piece["thing"] = thing
	var small := []
	for one: Variant in list(d, "small").slice(0, 5):
		if one is Dictionary:
			var thing := _clean_thing(one, [&"small", &"flat"])
			if not thing.is_empty():
				thing["corner"] = int(number(one, "corner", 0, 0, 3))
				small.append(thing)
	if not small.is_empty():
		piece["small"] = small


static func _clean_thing(d: Dictionary, goes: Array = [&"on"]) -> Dictionary:
	var kind := word(d, "kind")
	var holds := part(d, "holds")
	var clean := {}
	match kind:
		"still": clean = {"full": number(holds, "full", 0, 0, 3)}
		"locker": clean = {"goods": clean_goods(part(holds, "goods"), Catalogue.LOCKER), "piles": list(holds, "piles")}
		"bunk": pass
		_:
			if Catalogue.RECIPES.get(StringName(kind), {}).get("goes", &"") not in goes or not ResourceLoader.exists("res://scenes/pieces/%s.tscn" % kind):
				return {}
			clean = holds # its own script reads this, and has to cope with anything in it
	return {"kind": kind, "turn": posmod(roundi(number(d, "turn", 0, -99, 99)), 4), "holds": clean}


static func _clean_bags(from: Array) -> Array:
	var out := []
	for one: Variant in from.slice(0, MOST_BAGS):
		if not one is Dictionary:
			continue
		var loot := clean_goods(part(one, "loot"), Pockets.MOST)
		var tools := _clean_tools(list(part(one, "loot"), "tools"))
		tools.erase("hook")
		if not tools.is_empty():
			loot["tools"] = tools
		if not loot.is_empty():
			out.append({"kind": "bag", "loot": loot, "x": number(one, "x", 0, -500, 500), "y": number(one, "y", 0, -20, 100), "z": number(one, "z", 0, -500, 500)})
	return out


## There is always at least one person, however little is known about them.
static func _clean_people(from: Array) -> Array:
	var out := []
	for one: Variant in from.slice(0, 4):
		var d: Dictionary = one if one is Dictionary else {}
		var tools := _clean_tools(list(d, "tools"))
		if not tools.has("hook"):
			tools.push_front("hook")
		out.append({
			"goods": clean_goods(part(d, "goods"), Pockets.MOST), "fish": clean_fish(list(d, "fish"), Pockets.STRING), "tools": tools,
			"holding": word(d, "holding") if tools.has(word(d, "holding")) else "hook",
			"health": number(d, "health", 100, LEAST_HEALTH, 100), "water": number(d, "water", 75, LEAST_WATER, 100), "food": number(d, "food", 85, LEAST_WATER, 100), "tired": number(d, "tired", 0, 0, Needs.AWAKE_FOR),
			"goals": part(d, "goals"), "parts": part(d, "parts"),
		})
	return out if not out.is_empty() else _clean_people([{}])


static func clean_fish(from: Array, most: int) -> Array:
	var out := []
	for one: Variant in from.slice(0, most):
		if one is Dictionary and Species.ALL.has(StringName(word(one, "kind"))):
			var k: Vector3 = Species.ALL[StringName(word(one, "kind"))].kilos
			out.append({"kind": StringName(word(one, "kind")), "kilos": number(one, "kilos", k.y, k.x * 0.5, k.z * 1.5)})
	return out


## Only goods there are, and no more than "most" of each.
static func clean_goods(from: Dictionary, most: int) -> Dictionary:
	var out := {}
	for kind: StringName in Catalogue.GOODS:
		var n := roundi(number(from, kind, 0, 0, most))
		if n > 0:
			out[kind] = n
	return out


static func _clean_tools(from: Array) -> Array:
	var out := []
	for t: Variant in from:
		if t is String and Hands.ORDER.has(StringName(t)) and not out.has(t):
			out.append(t)
	return out


## The number under this key, kept between low and high. "usual" if there isn't one.
static func number(d: Dictionary, key: String, usual: float, low: float, high: float) -> float:
	var v: Variant = d.get(key)
	return clampf(float(v), low, high) if (v is float or v is int) and is_finite(v) else usual


static func yes(d: Dictionary, key: String) -> bool:
	return d.get(key) is bool and d[key]


static func word(d: Dictionary, key: String) -> String:
	return d[key] if d.get(key) is String else ""


static func part(d: Dictionary, key: String) -> Dictionary:
	return d[key] if d.get(key) is Dictionary else {}


static func list(d: Dictionary, key: String) -> Array:
	return d[key] if d.get(key) is Array else []
