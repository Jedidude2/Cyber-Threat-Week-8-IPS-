class_name Saves
extends Node
## Keeps the game by itself. There is nothing to press.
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
const VERSION := 1
const EVERY := 60.0 ## seconds between saves
const EVERY_IN_A_BROWSER := 15.0 ## a tab closes without a word, so there is no last chance to save
const AFTER_BUILDING := 2.0 ## seconds after the raft changes
const NOT_KEPT := "This browser won't keep your raft once the page is closed"

const TOOLS: Array[String] = ["hook", "spear"]
const LEAST_HEALTH := 20.0 ## nobody comes back to a raft they are about to pass out on
const LEAST_WATER := 10.0
const MOST_BAGS := 40

## Tests and pictures play the game too. They start with a new raft and save nothing, unless this is on.
static var in_tests_too := false

@export var world: World

var played := 0.0 ## seconds spent on this raft, all told
var number := 0 ## how many times this raft has been saved
var news := "" ## something the player has to be told about their saves, once
var problem := "" ## why the last save did not work, if it didn't

var _until := _every()
var _last := ""
var _over := false # this raft has been given up, so nothing more may be written
var _said_problem := false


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
	var text := "{\n\t\"number\": %d,\n\t\"played\": %d,%s" % [number + 1, roundi(played), body.substr(1)]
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
		number += 1
		_last = body
		problem = ""
	else:
		problem = "Your raft can't be saved. The disk may be full"
		if not _said_problem:
			_said_problem = true
			world.hud.say(problem, 8.0)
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
	return {"version": VERSION, "deck": world.ship.deck.pack(), "bags": world.drift.pack(), "people": [_pack_person(world.player)], "shark": world.shark.pack()}


func _pack_person(who: Player) -> Dictionary:
	var goods := {}
	for kind in who.pockets.goods:
		if who.pockets.goods[kind] > 0:
			goods[kind] = who.pockets.goods[kind]
	return {
		"goods": goods, "tools": who.hands.tools.duplicate(), "holding": who.hands.holding,
		"health": snappedf(who.needs.health, 0.1), "water": snappedf(who.needs.water, 0.1), "tired": snappedf(who.needs.until_tired, 0.1), "goals": who.goals.pack(),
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
	number = game.number
	played = game.played
	world.ship.deck.unpack(game.deck)
	for bag: Dictionary in game.bags:
		world.drift.make_from(bag)
	_unpack_person(world.player, game.people[0])
	world.shark.unpack(game.shark)


func _unpack_person(who: Player, d: Dictionary) -> void:
	who.pockets.goods.assign(d.goods)
	who.pockets.changed.emit()
	who.hands.tools.assign(d.tools)
	who.hands.hold(StringName(d.holding))
	who.needs.health = d.health
	who.needs.water = d.water
	who.needs.until_tired = d.tired
	who.goals.unpack(d.goals)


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
		"version": int(_number(d, "version", 1, 1, 1e6)), "number": int(_number(d, "number", 0, 0, 1e12)), "played": _number(d, "played", 0, 0, 1e9),
		"deck": _clean_deck(d.deck), "bags": _clean_bags(_list(d, "bags")), "people": _clean_people(d.people),
		"shark": {"clock": _number(_part(d, "shark"), "clock", 0, 0, 1e9), "said": int(_number(_part(d, "shark"), "said", 0, 0, 99))},
	}


static func _clean_deck(from: Array) -> Array:
	var found: Dictionary[Vector2i, Dictionary] = {}
	for one: Variant in from:
		if not one is Dictionary:
			continue
		var d: Dictionary = one
		var kind := _word(d, "kind")
		var cell := Vector2i(roundi(_number(d, "x", 999, -999, 999)), roundi(_number(d, "y", 999, -999, 999)))
		if kind not in ["floor", "net"] or found.has(cell) or not Deck.in_reach(cell):
			continue
		var first := Deck.FIRST.has(cell)
		var piece := {"x": cell.x, "y": cell.y, "kind": "floor" if first else kind, "guard": _yes(d, "guard"),
			"bites": 0 if first else int(_number(d, "bites", 0, 0, FloorPiece.BITES - 1)), "holds": {}}
		if piece.kind == "net":
			var caught := []
			for f: Variant in _list(_part(d, "holds"), "held").slice(0, CatchNet.ROOM):
				if f is Dictionary and Drift.LUCK.has(StringName(_word(f, "kind"))):
					caught.append({"kind": _word(f, "kind"), "loot": _clean_goods(_part(f, "loot"), 99), "x": _number(f, "x", 0, -0.4, 0.4), "z": _number(f, "z", 0, -0.4, 0.4)})
			piece.holds = {"held": caught}
		elif _part(d, "thing").has("kind"):
			var thing := _clean_thing(_part(d, "thing"))
			if not thing.is_empty():
				piece["thing"] = thing
		found[cell] = piece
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
	return found.keys().filter(func(cell: Vector2i) -> bool: return seen.has(cell)).map(func(cell: Vector2i) -> Dictionary: return found[cell])


static func _clean_thing(d: Dictionary) -> Dictionary:
	var kind := _word(d, "kind")
	var holds := _part(d, "holds")
	var clean := {}
	match kind:
		"still": clean = {"full": _number(holds, "full", 0, 0, 3)}
		"locker": clean = {"goods": _clean_goods(_part(holds, "goods"), Catalogue.LOCKER)}
		"bunk": pass
		_: return {}
	return {"kind": kind, "turn": posmod(roundi(_number(d, "turn", 0, -99, 99)), 4), "holds": clean}


static func _clean_bags(from: Array) -> Array:
	var out := []
	for one: Variant in from.slice(0, MOST_BAGS):
		if not one is Dictionary:
			continue
		var loot := _clean_goods(_part(one, "loot"), 99)
		var tools := _clean_tools(_list(_part(one, "loot"), "tools"))
		tools.erase("hook")
		if not tools.is_empty():
			loot["tools"] = tools
		if not loot.is_empty():
			out.append({"kind": "bag", "loot": loot, "x": _number(one, "x", 0, -500, 500), "y": _number(one, "y", 0, -20, 100), "z": _number(one, "z", 0, -500, 500)})
	return out


## There is always at least one person, however little is known about them.
static func _clean_people(from: Array) -> Array:
	var out := []
	for one: Variant in from.slice(0, 4):
		var d: Dictionary = one if one is Dictionary else {}
		var tools := _clean_tools(_list(d, "tools"))
		if not tools.has("hook"):
			tools.push_front("hook")
		out.append({
			"goods": _clean_goods(_part(d, "goods"), Catalogue.CARRY), "tools": tools,
			"holding": _word(d, "holding") if tools.has(_word(d, "holding")) else "hook",
			"health": _number(d, "health", 100, LEAST_HEALTH, 100), "water": _number(d, "water", 75, LEAST_WATER, 100), "tired": _number(d, "tired", 0, 0, Needs.AWAKE_FOR), "goals": _part(d, "goals"),
		})
	return out if not out.is_empty() else _clean_people([{}])


static func _clean_goods(from: Dictionary, most: int) -> Dictionary:
	var out := {}
	for kind: StringName in Catalogue.GOODS:
		var n := roundi(_number(from, kind, 0, 0, most))
		if n > 0:
			out[kind] = n
	return out


static func _clean_tools(from: Array) -> Array:
	var out := []
	for t: Variant in from:
		if t is String and TOOLS.has(t) and not out.has(t):
			out.append(t)
	return out


static func _number(d: Dictionary, key: String, usual: float, low: float, high: float) -> float:
	var v: Variant = d.get(key)
	return clampf(float(v), low, high) if (v is float or v is int) and is_finite(v) else usual


static func _yes(d: Dictionary, key: String) -> bool:
	return d.get(key) is bool and d[key]


static func _word(d: Dictionary, key: String) -> String:
	return d[key] if d.get(key) is String else ""


static func _part(d: Dictionary, key: String) -> Dictionary:
	return d[key] if d.get(key) is Dictionary else {}


static func _list(d: Dictionary, key: String) -> Array:
	return d[key] if d.get(key) is Array else []
