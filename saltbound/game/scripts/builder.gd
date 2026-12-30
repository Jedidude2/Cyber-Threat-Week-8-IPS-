class_name Builder
extends Node
## Making things, and putting pieces on the raft or on land.
##
## The list of what can be made is craft_list.gd. Picking a piece there starts build mode here: a drawing of the piece
## hangs where it would go, and one press puts it there. Costs and words are in catalogue.gd.
##
## On land the first floor starts a building (see land.gd), and from then on that building is built on just like the raft.
## What a recipe says under "goes" decides how a spot for it is found, in _aim().

signal refused(words: String, missing: Dictionary) ## that can't be done, and why

const REACH := 4.5 ## metres from you to the middle of a spot
const SPREAD := 0.62 ## how far off your aim a spot can be and still be picked, in radians
const HOLD := 0.5 ## seconds to hold the button to take something apart
const MEND: Dictionary[StringName, int] = {&"timber": 1} ## what it costs to mend a chewed piece
const PEOPLE := 4 ## the physics layer people are on
const TO_USE := 8 ## and the one for things that can be used
const GROUPS: Dictionary[StringName, String] = {&"floors": "Floors", &"walls": "Walls", &"roofs": "Roofs", &"things": "Things", &"home": "Home"}
const TURN_STEP := PI / 12.0 ## how far one press turns the first floor of a building
const BLOWS := 3 ## of the hammer, for each piece
const AFLOAT: Array[StringName] = [&"sail", &"tiller", &"live_well", &"pump"] ## no use on land

var active := false ## you are choosing where something goes
var kind := &"floor" ## the piece you are building with
var found := false ## is there a spot for it where you are looking?
var cell := Vector2i.ZERO ## that spot
var storey := 0 ## and which floor of the house it is on, 0 is the deck
var corner := 0 ## the corner of the piece, for small things
var slot := Vector4i.ZERO ## where a wall or another part goes, see frame.gd
var turn := 0 ## which edge its back is against, the same as in Thing
var starting := false ## this would be the first floor of a new building
var site := Transform3D.IDENTITY ## the middle of that first floor, in the world
var refused_here := "" ## why it can't go in the spot you are looking at. The drawing hangs there all the same
var mending := false ## the spot is a chewed piece that would be made good
var in_the_way := false ## someone is standing where it would go
var undo := {} ## what you are looking at that could be taken apart: what it is, its cell, its name
var held_for := 0.0 ## how long you have held the button to take it apart

var _ship: Ship = null # the one being built on. Null on land with no building near
var _spots: Array[Vector2i] = [] # everywhere near you that this piece could go
var _why: Dictionary[Vector2i, String] = {} # and the places near you where it can't, with the reason
var _until_spots := 0.0
var _last_clear := false # only one floor piece is left with nothing on it
var _mend_first := false # you are holding a guard up to a chewed piece
var _turned := -1 # the edge you chose with the turn button, or -1 to face whoever is building
var _site_turned := 0 # how often you turned the first floor of a building
var _let_go := true # the button has been let go since the last thing came apart
var _ghost: Ghost
var _mark: Ghost
var _solid: Dictionary[StringName, Array] = {} # the solid boxes of each kind of piece
var _last_in: Dictionary[StringName, StringName] = {} # the piece you had last in each group

@onready var player: Player = get_parent()


func _ready() -> void:
	process_physics_priority = -5 # after the ship has moved, and before the player looks at the same buttons
	(player.get_node(^"Needs") as Needs).gave_out.connect(leave)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: # the menu has opened
		leave()


# ---------------------------------------------------------------- starting and stopping

## Every piece you can build with, in the order of the catalogue.
static func pieces() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in Catalogue.RECIPES:
		if Catalogue.RECIPES[k].goes not in [&"hand", &"bag", &"arms"]:
			out.append(k)
	return out


## The ones that can be built now. Some wait for a blueprint.
func open_pieces() -> Array[StringName]:
	var crew := Crew.of(player)
	return pieces().filter(func(k: StringName) -> bool: return Catalogue.is_open(k, crew))


## The group a piece is in while you build: floors, walls, roofs, things or home.
static func group_of(what: StringName) -> StringName:
	var r := Catalogue.RECIPES[what]
	return r.get("group", &"floors" if r.goes in [&"beside", &"round"] else &"things")


## The pieces of one group that can be built where you are. Nets hang in the water, and steps go down to the ground.
func in_group(which: StringName) -> Array[StringName]:
	var ashore := is_ashore()
	return open_pieces().filter(func(k: StringName) -> bool:
		return group_of(k) == which and Catalogue.RECIPES[k].get("ashore" if ashore else "aboard", true) and not (ashore and k in AFLOAT))


## Starts build mode with this piece, or with the last one if you don't say. False if it can't be done here.
func start(what := kind) -> bool:
	if player.mode != Player.Mode.WALK or player.carrying or player.ship is Visitor or player.ship is AdriftBoat or (player.ship == null and Land.of(player) == null): # nobody builds on a trader's boat
		player.say("Put that down first" if player.carrying else "Stand on your raft or on land to build", 2.5)
		player.sounds.play("cant", -19.0)
		return false
	active = true
	_stand_on(player.ship if player.ship else _building_near())
	if _ship == null: # nothing here yet, and everything starts with a floor
		what = &"floor"
	elif not in_group(group_of(what)).has(what):
		what = in_group(group_of(what))[0]
	_choose(what)
	return true


func leave() -> void:
	if not active:
		return
	active = false
	_stand_on(null)
	_forget_spots()
	for g: Ghost in [_ghost, _mark]:
		if is_instance_valid(g):
			g.hide()
	player.controls.start_fresh()


## Makes something on the spot: a tool for your hands, or something for your bag. False if you can't pay for it.
## Some things are made at a bench. There the work starts here and ends with the last blow, which is what "worked" says.
func make(tool: StringName, worked := false) -> bool:
	var recipe := Catalogue.RECIPES[tool]
	if recipe.has("at") and not worked:
		var bench := Bench.beside(player, recipe.at)
		if bench == null:
			player.say("Stand beside a %s to make this" % String(Catalogue.RECIPES[recipe.at].name).to_lower(), 3.0)
			return false
		if bench is Workbench:
			(bench as Workbench).begin(player, tool)
			return false # not yet
	if not player.pockets.pay(recipe.cost):
		return false
	match Catalogue.RECIPES[tool].goes:
		&"bag":
			player.pockets.add_or_drop({tool: int(Catalogue.RECIPES[tool].get("gives", 1))})
		&"arms":
			player.put_down()
			player.take_up(Loose.of(player).drop(tool, player.global_transform.translated_local(Vector3(0, 1.0, -0.6))))
		_:
			player.hands.give(tool)
	player.sounds.play("craft", -15.0)
	player.controls.rumble(0.2, 0.3, 0.12)
	player.made.emit(tool)
	return true


func _choose(what: StringName) -> void:
	kind = what
	_last_in[group_of(what)] = what
	_turned = -1
	_forget_spots()


## Goes to the next group that has anything in it, and to the piece you had there last.
func _change_group(way: int) -> void:
	var all := GROUPS.keys()
	var at := all.find(group_of(kind))
	for i in all.size():
		at = posmod(at + way, all.size())
		var there := in_group(all[at])
		if not there.is_empty():
			_choose(_last_in[all[at]] if there.has(_last_in.get(all[at], &"")) else there[0])
			return


## The raft or the piece is not what it was, so look again.
func _forget_spots() -> void:
	_until_spots = 0.0
	_look_away()


func _look_away() -> void:
	found = false
	mending = false
	in_the_way = false
	refused_here = ""
	starting = false
	_last_clear = false
	_mend_first = false
	undo = {}
	held_for = 0.0


# ---------------------------------------------------------------- what you are building on

func _stand_on(what: Ship) -> void:
	if what == _ship and (what == null or is_instance_valid(_ship)):
		return
	if is_instance_valid(_ship) and _ship.deck.changed.is_connected(_forget_spots):
		_ship.deck.changed.disconnect(_forget_spots)
	_ship = what
	if _ship:
		_ship.deck.changed.connect(_forget_spots)
	_forget_spots()


## Are you building on land?
func is_ashore() -> bool:
	return not is_instance_valid(_ship) or _ship is Plot


## The building on land that you are looking at, or standing right beside.
func _building_near() -> Plot:
	var land := Land.of(player)
	if land == null:
		return null
	var look := _ground_ahead()
	var there := land.near(look, 2.3)
	return there if there else land.near(player.global_position, 1.9)


## Where you are looking at the ground, or a little way ahead of you if you are looking further off than you can reach.
func _ground_ahead() -> Vector3:
	var eyes := player.camera.global_transform
	var ask := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin - eyes.basis.z * (REACH + 2.5), Land.GROUND)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	var way := (-eyes.basis.z * Vector3(1, 0, 1)).normalized() if absf(eyes.basis.z.y) < 0.99 else (eyes.basis.y * Vector3(1, 0, 1)).normalized()
	var out: Vector3 = ((hit.position if not hit.is_empty() else eyes.origin + way * 3.2) - player.global_position) * Vector3(1, 0, 1)
	if out.length() < 0.1:
		out = way
	return player.global_position + out.normalized() * clampf(out.length(), 1.8, REACH)


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	var c := player.controls
	if not active:
		if c.take(&"build", 0.2):
			start()
		return
	if c.take(&"crouch") or c.take(&"bag") or c.take(&"build") or not _still_there():
		leave()
		return
	for i in player.hands.tools.size(): # asking for a tool puts the hammer away
		if i < 9 and c.take(StringName("tool_%d" % (i + 1))):
			leave()
			player.hands.hold(player.hands.tools[i])
			return
	var group := int(c.take(&"torch")) + int(c.take(&"heal")) - int(c.take(&"book"))
	if group != 0:
		_change_group(group)
		player.sounds.play("tick", -22.0, 0.02, 0.8)
	var way := int(c.take(&"next_tool")) - int(c.take(&"last_tool"))
	if way != 0:
		var all := in_group(group_of(kind))
		_choose(all[posmod(all.find(kind) + way, all.size())])
		player.sounds.play("tick", -26.0)
	if player.ship == null and not player.is_on_floor(): # jumping over a gap
		_look_away()
		return
	_stand_on(player.ship if player.ship else _building_near())
	if not in_group(group_of(kind)).has(kind): # you have walked off the raft with a net in your hands
		_choose(in_group(&"floors")[0])
	storey = Deck.storey_at(_ship.to_local(player.global_position).y) if _ship else 0
	_until_spots -= delta
	if _until_spots <= 0.0:
		_until_spots = 0.25
		_list_spots()
	_aim()
	if c.take(&"aim") and _turn_it():
		player.sounds.play("tick", -26.0)
		_aim()
	if c.take(&"use_tool", 0.2) and not Trees.tap(player):
		_place()
	_look_for_undo()
	_hold_to_undo(delta)


## False once you have fallen in.
func _still_there() -> bool:
	return player.mode != Player.Mode.SWIM and (_ship == null or is_instance_valid(_ship))


## Where it goes: "beside", "on" or "round" and so on. See the catalogue.
func goes() -> StringName:
	return Catalogue.RECIPES[kind].goes


## Can the turn button do anything with this piece?
func can_turn() -> bool:
	return goes() in [&"on", &"small", &"flat", &"edge", &"stairs", &"lean"] or starting


func _turn_it() -> bool:
	if not can_turn():
		return false
	if starting:
		_site_turned = (_site_turned + 1) % 6
	else:
		_turned = (turn + 1) % (2 if goes() == &"edge" else 4)
	return true


## What it costs to do what the drawing shows.
func price() -> Dictionary:
	return MEND if mending else Catalogue.RECIPES[shown()].cost


## Why it can't go where you are looking. Nothing means that it can.
func trouble() -> String:
	if in_the_way:
		return "Someone is in the way"
	if _last_clear:
		return "Leave one floor piece clear to stand on"
	if found:
		return ""
	if refused_here != "":
		return refused_here
	if _mend_first:
		return "Mend that piece first"
	if _ship == null and kind != &"floor":
		return "Lay a floor here first. The rest stands on it"
	match goes():
		&"beside": return "Look at the ground beside the floor" if is_ashore() else "Look at the water beside the raft"
		&"round": return "Look at an outside edge with no guard on it"
		&"edge": return "Look at the edge of a floor piece"
		&"corner": return "Look at the corner of a floor piece"
		&"roof", &"above": return "Look at a place beside a wall or a pillar"
		&"stairs": return "Look at two clear floor pieces in a row"
		&"lean": return "Look at the side of a clear floor piece"
		&"steps": return "Look at an outside edge of the floor"
		&"flat": return "Look at a floor piece with no rug on it"
	return "Look at a floor piece with nothing on it"


## "You need 2 more timber and 1 more rope"
static func short_words(missing: Dictionary) -> String:
	var parts: Array[String] = []
	for good in Catalogue.GOODS:
		if missing.get(good, 0) > 0:
			parts.append("%d more %s" % [missing[good], Catalogue.GOODS[good].to_lower()])
	var last: String = parts.pop_back()
	return "You need " + (last if parts.is_empty() else ", ".join(parts) + " and " + last)


# ---------------------------------------------------------------- finding the spot

func _list_spots() -> void:
	_spots.clear()
	_why.clear()
	if _ship == null:
		return
	var deck := _ship.deck
	var near := func(at: Vector2i) -> bool: return _how_far(at, _ship.to_local(player.global_position)) < REACH + 2.0
	match goes():
		&"beside":
			_spots = deck.free_cells().filter(near)
			if deck.on_land:
				var land := Land.of(player)
				for at: Vector2i in _spots.duplicate():
					var why := land.trouble_at(_ship.global_transform * Transform3D(Basis.IDENTITY, Deck.centre_of(at)), false, _ship as Plot)
					if why != "":
						_why[at] = why
						_spots.erase(at)
			for at in deck.floors:
				if _is_chewed(at):
					_spots.append(at)
		&"on":
			for at in _floors_here():
				if not _is_taken(at):
					_spots.append(at)
		&"round":
			for at in deck.floors:
				if not deck.floors[at].guarded and not _is_chewed(at) and not deck.open_sides(at).is_empty():
					_spots.append(at)
		&"above", &"roof":
			_list_above()
	_last_clear = goes() == &"on" and _spots.size() == 1 and storey == 0 and not deck.on_land
	_spots = _spots.filter(near)


## The cells of the floor you are standing on, on this storey.
func _floors_here() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if storey == 0:
		out.assign(_ship.deck.floors.keys())
	else:
		for at in _ship.deck.upper:
			if at.z == storey:
				out.append(Vector2i(at.x, at.y))
	return out


## Everywhere over your head that a floor or a roof could go, and why not in the other places near you.
func _list_above() -> void:
	var deck := _ship.deck
	var roof := goes() == &"roof"
	var you := Deck.cell_at(_ship.to_local(player.global_position))
	for x in range(-4, 5):
		for y in range(-4, 5):
			var at := you + Vector2i(x, y)
			var why := ""
			if deck.frame.parts.has(Vector4i(at.x, at.y, Frame.Place.ROOF, storey)):
				if roof and deck.frame.parts[Vector4i(at.x, at.y, Frame.Place.ROOF, storey)].kind != kind:
					_spots.append(at) # the other sort of roof can take its place
					continue
				why = "There is a roof there already" if roof else "Take the roof off first"
			elif deck.upper.has(Vector3i(at.x, at.y, storey + 1)):
				why = "There is a floor above it" if roof else "There is a floor there already"
			elif not roof and storey + 1 >= Deck.STOREYS:
				why = "That is as high as you can build"
			elif deck.frame.stairs_through(at, storey) and not roof:
				why = "The stairs come up there"
			elif deck.frame.would_hold(at, storey, roof):
				_spots.append(at)
				continue
			elif deck.has_floor(at, storey):
				why = "Too far from a wall. Put a wall or a pillar nearer"
			if why != "":
				_why[at] = why


func _is_chewed(at: Vector2i) -> bool:
	var piece: FloorPiece = _ship.deck.floors.get(at) if _ship else null
	return piece != null and piece.bites > 0


## Is there anything aboard to mend, and something to mend it with?
func could_mend() -> bool:
	return player.ship != null and player.pockets.can_pay(MEND) and player.ship.deck.floors.values().any(func(p: FloorPiece) -> bool: return p.bites > 0)


## What the drawing shows: the piece you picked, or the chewed one you are looking at. On land a floor piece stands on posts.
func shown() -> StringName:
	if mending:
		return _ship.deck.floors[cell].kind
	return &"foundation" if kind == &"floor" and is_ashore() else kind


## Picks the spot you are pointing at, or the closest one to where you are pointing.
func _aim() -> void:
	found = false
	mending = false
	in_the_way = false
	refused_here = ""
	starting = false
	_mend_first = false
	if _ship == null:
		if kind == &"floor":
			_aim_at_ground()
		return
	match goes():
		&"edge": _aim_at_edge()
		&"steps": _aim_at_edge()
		&"corner": _aim_at_corner()
		&"stairs": _aim_at_stairs()
		&"lean": _aim_at_side()
		&"small", &"flat": _aim_at_floor()
		&"above", &"roof": _aim_above()
		_: _aim_at_cell()


## The first floor of a building, level and a little over the sand.
func _aim_at_ground() -> void:
	var land := Land.of(player)
	starting = true
	var eyes := player.camera.global_basis.get_euler().y
	site = Transform3D(Basis(Vector3.UP, snappedf(eyes, PI / 2.0) + _site_turned * TURN_STEP), _ground_ahead())
	site.origin.y = Land.level_for(land.ground_under(site))
	refused_here = land.trouble_at(site, true)
	found = refused_here == ""
	cell = Vector2i.ZERO
	turn = 0
	if found:
		in_the_way = _someone_at(site, _solid_parts())


## A floor beside the others, a thing on a piece, or a guard round one.
func _aim_at_cell() -> void:
	var look := _look()
	var from: Vector3 = look[0]
	var way: Vector3 = look[1]
	var pointed := _piece_at(look) if goes() == &"round" else _pointed_at(look) # a guard hangs on the edge, so that is where people look
	var closest := SPREAD
	if goes() == &"on" and _is_taken(pointed) and _how_far(pointed, from) < REACH:
		closest = 0.0 # you mean this one, not the one beside it. So a second click can't build a second one
	_mend_first = goes() == &"round" and _is_chewed(pointed) and _how_far(pointed, from) < REACH
	if _mend_first:
		closest = 0.0
	if _why.has(pointed) and _how_far(pointed, from) < REACH:
		closest = 0.0
		cell = pointed
		refused_here = _why[pointed]
	_closest(from, way, pointed, closest, 0.0)
	mending = found and goes() == &"beside" and _is_chewed(cell)
	if not found:
		turn = 0 if goes() != &"on" else turn
		return
	if goes() == &"on":
		turn = _turned if _turned >= 0 else _facing_you(from, way)
	else:
		turn = 0
	if goes() != &"round" and not mending:
		in_the_way = _someone_in(cell, turn)


## The pointed cell if it will do, or else the one closest to the way you look. "up" is how high the spots are.
func _closest(from: Vector3, way: Vector3, pointed: Vector2i, closest: float, up: float) -> void:
	for at in _spots:
		var out := Deck.centre_of(at, storey) + Vector3.UP * up - from
		var far := _how_far(at, from)
		if far > REACH:
			continue
		if at == pointed:
			cell = at
			found = true
			break
		var off := way.angle_to(out) + far * 0.02
		if off < closest:
			closest = off
			cell = at
			found = true


## A floor over your head or a roof. Look at the place itself, or at the floor under it.
func _aim_above() -> void:
	var look := _look()
	var from: Vector3 = look[0]
	var way: Vector3 = look[1]
	var up := Deck.STOREY * (storey + 1) - 0.05
	var at := look[2]
	if way.y > 0.02:
		at = from + way * ((up - from.y) / way.y)
	if Vector2(at.x - from.x, at.z - from.z).length() > REACH:
		at = from + (way * Vector3(1, 0, 1)).normalized() * 2.4
	var pointed := Deck.cell_at(at)
	var closest := SPREAD
	turn = 0
	if _why.has(pointed) and not _spots.has(pointed):
		closest = 0.0
		cell = pointed
		refused_here = _why[pointed]
	_closest(from, way, pointed, closest, Deck.STOREY)
	if found and goes() == &"roof":
		slot = Vector4i(cell.x, cell.y, Frame.Place.ROOF, storey)
	if found:
		refused_here = _in_the_way_of(Transform3D(Basis.IDENTITY, Deck.centre_of(cell, storey) + Vector3.UP * (Deck.STOREY + 0.1)), Vector3(1.4, 0.25, 1.4))
		found = refused_here == ""


## Walls, doors and fences go on the edge you are looking at, and so do the steps outside.
func _aim_at_edge() -> void:
	var look := _look()
	var from: Vector3 = look[0]
	var way := Vector2(look[1].x, look[1].z)
	if way.length() < 0.02:
		return
	way = way.normalized()
	var deck := _ship.deck
	var on := Vector2(look[2].x, look[2].z) # where you look at the floor
	var eye := Vector2(from.x, from.z)
	var far := minf(eye.distance_to(on), REACH)
	var here := Vector2i((eye / Deck.CELL).floor())
	var edge := Vector4i.ZERO
	var got := false
	var gone := 0.0
	for i in 12: # from cell to cell along the way you look, until the floor ends or there is a wall
		var next_x := ((here.x + (1 if way.x > 0.0 else 0)) * Deck.CELL - eye.x) / way.x if absf(way.x) > 0.0001 else 1e6
		var next_y := ((here.y + (1 if way.y > 0.0 else 0)) * Deck.CELL - eye.y) / way.y if absf(way.y) > 0.0001 else 1e6
		var side := (1 if way.x > 0.0 else 3) if next_x < next_y else (2 if way.y > 0.0 else 0)
		gone = minf(next_x, next_y)
		if gone > far and deck.has_floor(here, storey) and eye.distance_to(on) < REACH:
			# You look at the floor itself, so take the nearest edge of that piece.
			var spot := on / Deck.CELL - Vector2(here) - Vector2(0.5, 0.5)
			side = (1 if spot.x > 0.0 else 3) if absf(spot.x) > absf(spot.y) else (2 if spot.y > 0.0 else 0)
			edge = Frame.edge(here, side, storey)
			got = goes() == &"edge" or not deck.floors.has(here + Deck.SIDES[side])
			break
		if gone > REACH:
			break
		var there := here + Deck.SIDES[side]
		if deck.has_floor(here, storey) != deck.has_floor(there, storey) or deck.frame.parts.has(Frame.edge(here, side, storey)):
			edge = Frame.edge(here, side, storey)
			got = true
			break
		here = there
	if not got:
		return
	if goes() == &"steps":
		_steps_at(edge)
		return
	slot = edge
	var sides := Frame.beside(edge)
	cell = sides[0] if deck.has_floor(sides[0], storey) else sides[1]
	var middle := Frame.where(edge, 0)
	var inside := [deck.has_floor(sides[0], storey), deck.has_floor(sides[1], storey)]
	var auto := 0
	if inside[0] == inside[1]: # a wall inside the house has its back to you
		var to_you := from - middle.origin
		auto = 0 if to_you.dot(middle.basis.z) > 0.0 else 1
	elif not inside[0]:
		auto = 1
	turn = _turned if _turned >= 0 else auto
	var old: Frame.Part = deck.frame.parts.get(edge)
	if old and old.kind == kind:
		refused_here = "There is a %s there already" % _short_name(kind)
	elif old and old.kind in Frame.STRONG and kind not in Frame.STRONG and not deck.frame.unheld(old).is_empty():
		refused_here = _rests_words(deck.frame.unheld(old))
	elif deck.frame.stairs_cross(edge):
		refused_here = "The stairs are in the way"
	else:
		refused_here = _in_the_way_of(middle * Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), Vector3(1.3, 2.1, 0.1))
	found = refused_here == ""
	if found:
		in_the_way = _someone_at(_ship.global_transform * Frame.where(slot, turn), _solid_parts())


## Steps hang on the outside of the floor and go down to the ground.
func _steps_at(edge: Vector4i) -> void:
	var deck := _ship.deck
	var sides := Frame.beside(edge)
	cell = sides[0] if deck.floors.has(sides[0]) else sides[1]
	if storey != 0 or not deck.floors.has(cell):
		return
	turn = Deck.SIDES.find((sides[1] if cell == sides[0] else sides[0]) - cell)
	slot = Vector4i(cell.x, cell.y, Frame.Place.SIDE + turn, 0)
	if deck.frame.parts.has(slot):
		refused_here = "There are steps there already"
	else:
		var foot := _ship.to_global(Deck.centre_of(cell) + Vector3(Deck.SIDES[turn].x, 0, Deck.SIDES[turn].y) * 1.4)
		if Land.of(player).ground_at(foot) < _ship.global_position.y - Land.POSTS - 0.1:
			refused_here = "The ground is too far down for steps"
	found = refused_here == ""


## A pillar goes on a corner where floor pieces meet.
func _aim_at_corner() -> void:
	var look := _look()
	var deck := _ship.deck
	var from := Vector2(look[0].x, look[0].z)
	var on := Vector2(look[2].x, look[2].z)
	if from.distance_to(on) > REACH:
		on = from + (on - from).normalized() * REACH * 0.8
	var best := REACH
	for at in _floors_here():
		for c: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
			var far := on.distance_to(Vector2(c) * Deck.CELL)
			if far < best and from.distance_to(Vector2(c) * Deck.CELL) < REACH:
				best = far
				slot = Vector4i(c.x, c.y, Frame.Place.CORNER, storey)
	if best > 1.3:
		return
	cell = Vector2i(slot.x, slot.y)
	turn = 0
	if deck.frame.parts.has(slot):
		refused_here = "There is a pillar there already"
	elif cell == Vector2i.ZERO and not deck.on_land and storey == 0:
		refused_here = "The mast stands there"
	else:
		in_the_way = _someone_at(_ship.global_transform * Frame.where(slot, 0), _solid_parts())
	found = refused_here == ""


## Stairs start on the piece you look at and go up away from you, over the one behind it.
func _aim_at_stairs() -> void:
	var look := _look()
	var pointed := _pointed_at(look)
	if _how_far(pointed, look[0]) > REACH:
		return
	cell = pointed
	turn = _turned if _turned >= 0 else _facing_you(look[0], look[1])
	var why := _no_stairs(pointed, turn)
	if why != "" and _turned < 0 and _no_stairs(pointed - Deck.SIDES[turn], turn) == "": # you are looking at where they should end
		cell = pointed - Deck.SIDES[turn]
		why = ""
	if not _ship.deck.has_floor(pointed, storey):
		return
	slot = Vector4i(cell.x, cell.y, Frame.Place.STAIRS, storey)
	refused_here = why
	found = why == ""
	if found:
		in_the_way = _someone_at(_ship.global_transform * Frame.where(slot, turn), _solid_parts())


func _no_stairs(at: Vector2i, way: int) -> String:
	var deck := _ship.deck
	for c: Vector2i in [at, at + Deck.SIDES[way]]:
		var piece := deck.piece_at(c, storey)
		if piece == null or not deck.has_floor(c, storey):
			return "Stairs need two floor pieces in a row"
		if not piece.is_clear():
			return "Stairs need two clear floor pieces"
		if deck.frame.stairs_on(c, storey):
			return "There are stairs there already"
		if deck.upper.has(Vector3i(c.x, c.y, storey + 1)):
			return "Leave a gap in the floor above for the stairs"
		if deck.frame.parts.has(Vector4i(c.x, c.y, Frame.Place.ROOF, storey)):
			return "There is a roof over that"
	if deck.frame.parts.has(Frame.edge(at, way, storey)):
		return "There is a wall in between"
	return ""


## A ladder leans on one side of a piece.
func _aim_at_side() -> void:
	var look := _look()
	var deck := _ship.deck
	var pointed := _pointed_at(look)
	if not deck.has_floor(pointed, storey) or _how_far(pointed, look[0]) > REACH:
		return
	cell = pointed
	turn = _turned if _turned >= 0 else _facing_you(look[0], look[1])
	if _turned < 0: # it likes to lean on the edge of a floor above
		for side in 4:
			var beside := cell + Deck.SIDES[side]
			if deck.upper.has(Vector3i(beside.x, beside.y, storey + 1)):
				turn = side
				break
	slot = Vector4i(cell.x, cell.y, Frame.Place.SIDE + turn, storey)
	if deck.frame.parts.has(slot):
		refused_here = "There is a ladder there already"
	elif deck.frame.is_covered(cell, storey):
		refused_here = "It would only lead to the ceiling"
	elif deck.piece_at(cell, storey).thing or deck.frame.stairs_on(cell, storey):
		refused_here = "Look at a floor piece with nothing on it"
	found = refused_here == ""
	if found:
		in_the_way = _someone_at(_ship.global_transform * Frame.where(slot, 0), _solid_parts())


## Small things stand in the corner of a piece you look at, or on a table there. A rug lies under everything.
func _aim_at_floor() -> void:
	var look := _look()
	var deck := _ship.deck
	var on: Vector3 = look[2]
	var pointed := _pointed_at(look)
	var piece := deck.piece_at(pointed, storey)
	if piece and piece.thing and piece.thing.top > 0.0: # where you look at the top of it, not at the floor behind it
		var up := storey * Deck.STOREY + piece.thing.top
		if look[1].y < -0.05 and look[0].y > up:
			var top: Vector3 = look[0] + look[1] * ((look[0].y - up) / -look[1].y)
			if Deck.cell_at(top) == pointed:
				on = top
	if piece == null or not deck.has_floor(pointed, storey) or _how_far(pointed, look[0]) > REACH:
		return
	cell = pointed
	turn = _turned if _turned >= 0 else _facing_you(look[0], look[1])
	if goes() == &"flat":
		found = piece.rug == null
		return
	var into := Vector2(on.x, on.z) / Deck.CELL - Vector2(cell) - Vector2(0.5, 0.5)
	if Deck.cell_at(on) != cell:
		into = Vector2(look[0].x, look[0].z) / Deck.CELL - Vector2(cell) - Vector2(0.5, 0.5)
	corner = (0 if into.x < 0.0 else 1) if into.y < 0.0 else (3 if into.x < 0.0 else 2)
	if piece.thing and piece.thing.top <= 0.0:
		refused_here = "Look at a floor piece with nothing on it"
	elif deck.frame.stairs_on(cell, storey):
		refused_here = "The stairs are in the way"
	elif piece.small[corner]:
		refused_here = "There is something there already"
	found = refused_here == ""
	if found:
		in_the_way = _someone_at(_ship.global_transform * _thing_at(), _solid_parts())


## Where the thing you hold would stand, measured from the deck.
func _thing_at() -> Transform3D:
	var piece := _ship.deck.piece_at(cell, storey)
	var up := storey * Deck.STOREY + (piece.thing.top if goes() == &"small" and piece and piece.thing else 0.0)
	return Transform3D(Basis(Vector3.UP, -turn * PI / 2.0), Thing.stands_at(goes(), cell, corner) + Vector3.UP * up)


## A tree, a rock or another building where this box would be. "at" is measured from the deck.
func _in_the_way_of(at: Transform3D, size: Vector3) -> String:
	var land := Land.of(player)
	return land.in_the_way(_ship.global_transform * at, size, Vector3.ZERO, _ship) if land and _ship.deck.on_land else ""


## Your eyes, the way you look, and where that meets the floor of this storey. All measured from the ship.
func _look() -> Array[Vector3]:
	var to_ship := _ship.global_transform.affine_inverse()
	var eyes := player.camera.global_transform
	var from := to_ship * eyes.origin
	var way := (to_ship.basis * -eyes.basis.z).normalized()
	var far := (from.y - storey * Deck.STOREY) / -way.y if way.y < -0.05 else 99.0
	return [from, way, from + way * far]


## The cell you are pointing at. Pointing at a thing means the piece it stands on.
func _pointed_at(look: Array[Vector3]) -> Vector2i:
	var eyes := player.camera.global_transform
	var ask := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin - eyes.basis.z * (REACH + 1.2), TO_USE)
	ask.collide_with_areas = true
	ask.collide_with_bodies = false
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	if not hit.is_empty() and hit.collider is UseSpot:
		var thing := (hit.collider as UseSpot).of as Thing
		if thing and thing.piece and thing.piece.deck == _ship.deck and thing.piece.storey == storey:
			return thing.piece.cell
	return Deck.cell_at(look[2])


## The same, but looking just past the edge of a piece, at a tyre hanging there, means that piece.
func _piece_at(look: Array[Vector3]) -> Vector2i:
	var at := _pointed_at(look)
	if _ship.deck.piece_at(at, storey) == null:
		var back := (look[0] - look[2]) * Vector3(1, 0, 1)
		at = Deck.cell_at(look[2] + back.normalized() * 0.6)
	return at


## Measured flat, from your eyes to the middle of a cell.
static func _how_far(at: Vector2i, from: Vector3) -> float:
	var out := Deck.centre_of(at) - from
	return Vector2(out.x, out.z).length()


## Is there something on this piece already, or is it a net, which can't hold anything up?
func _is_taken(at: Vector2i) -> bool:
	var piece := _ship.deck.piece_at(at, storey)
	return piece != null and (not piece.is_clear() or not _ship.deck.has_floor(at, storey) or _ship.deck.frame.stairs_on(at, storey))


## Its back goes against the edge furthest from you, so the front faces you.
func _facing_you(from: Vector3, way: Vector3) -> int:
	var out := Deck.centre_of(cell) - from
	var flat := Vector2(out.x, out.z)
	if flat.length() < 0.9: # you are on the same piece, so go by the way you look
		flat = Vector2(way.x, way.z)
	var best := 0
	for i in 4:
		if flat.dot(Vector2(Deck.SIDES[i])) > flat.dot(Vector2(Deck.SIDES[best])) + 0.001:
			best = i
	return best


## Would it be built through somebody?
func _someone_in(at: Vector2i, turned: int) -> bool:
	return _someone_at(_ship.global_transform * Transform3D(Basis(Vector3.UP, -turned * PI / 2.0), Deck.centre_of(at, storey)), _solid_parts())


func _someone_at(there: Transform3D, solid: Array) -> bool:
	var space := player.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = PEOPLE
	for part: Array in solid:
		ask.shape = part[0]
		ask.transform = there * (part[1] as Transform3D)
		if not space.intersect_shape(ask, 1).is_empty():
			return true
	return false


func _solid_parts() -> Array:
	var what := shown() if not mending else kind
	if not _solid.has(what):
		var parts := []
		if goes() == &"beside": # a slab from just under your feet to the bottom of the floats
			var slab := BoxShape3D.new()
			slab.size = Vector3(Deck.CELL, 0.60, Deck.CELL)
			parts.append([slab, Transform3D(Basis.IDENTITY, Vector3(0, -0.34, 0))])
		else:
			var real: Node = (load("res://scenes/pieces/%s.tscn" % what) as PackedScene).instantiate()
			if real.has_node(^"Solid"):
				for s: CollisionShape3D in real.get_node("Solid").get_children():
					parts.append([s.shape, (real.get_node("Solid") as Node3D).transform * s.transform])
			real.free()
		_solid[what] = parts
	return _solid[what]


# ---------------------------------------------------------------- building

func _place() -> void:
	var missing := player.pockets.short_of(price())
	if trouble() != "":
		_refuse(trouble())
		return
	if not missing.is_empty():
		_refuse(short_words(missing), missing)
		return
	player.pockets.pay(price())
	var begins := starting # standing on a new building makes us forget
	if begins:
		_stand_on(Land.of(player).new_plot(site * Transform3D(Basis.IDENTITY, -Deck.centre_of(Vector2i.ZERO))))
		cell = Vector2i.ZERO
	var ship := _ship
	var deck := ship.deck
	var at := cell # adding a piece makes us look again
	var into := slot
	var up := storey
	var way := turn
	var where := ship.to_global(Deck.centre_of(at, up))
	var mended := mending
	var knock := &"build" # what each blow of the hammer sounds like
	if mended:
		deck.floors[at].mend()
		Bits.splinters(ship, where, 0.4)
	else:
		match goes():
			&"beside":
				var piece := deck.add_floor(kind, at)
				if deck.on_land:
					knock = &"stake"
					_settle(piece, 0.34, piece)
					if begins: # and steps on your side of it, for nothing
						var side := _side_towards(ship, at)
						deck.frame.put(&"steps", Vector4i(at.x, at.y, Frame.Place.SIDE + side, 0), side)
				else:
					_settle(piece, -0.30, piece)
					Bits.splash(ship, where + Vector3.DOWN * 0.35, 1.0)
					WorldSounds.play_at(&"splash_small", where, -13.0, 0.85)
			&"on", &"small", &"flat":
				var thing := deck.add_thing(kind, at, way, up, corner)
				_settle(thing, thing.high + 0.28, thing.piece)
				where = thing.global_position
			&"round":
				deck.guard(at)
				deck.floors[at].jolt(0.5)
			&"above":
				var piece := deck.add_upper(kind, at, up + 1)
				where.y += Deck.STOREY
				_settle(piece, (up + 1) * Deck.STOREY + 0.28, piece)
			_:
				var old: Frame.Part = deck.frame.parts.get(into)
				if old:
					player.pockets.add_or_drop(most_of(Catalogue.RECIPES[old.kind].cost))
				var part := deck.frame.put(kind, into, way)
				deck.frame.arrive(part)
				where = ship.to_global(Frame.where(into, way).origin + Vector3.UP * (1.1 if goes() in [&"edge", &"corner", &"lean"] else 0.2))
				knock = Catalogue.RECIPES[kind].get("sound", knock)
		ship.thump(where, 2.5)
	_hammer(ship, where, knock)
	player.controls.rumble(0.3, 0.5, 0.14)
	player.shake(0.12)
	if mended:
		player.mended.emit()
	else:
		player.made.emit(kind)
	_list_spots()
	_aim()


## The side of a floor piece that faces you.
func _side_towards(ship: Ship, at: Vector2i) -> int:
	var out := ship.to_local(player.global_position) - Deck.centre_of(at)
	return (1 if out.x > 0.0 else 3) if absf(out.x) > absf(out.z) else (2 if out.z > 0.0 else 0)


## A new piece arrives from a little above or below its place, and rattles as it lands.
func _settle(what: Node3D, from: float, piece: FloorPiece) -> void:
	var to := what.position.y
	what.position.y = from
	what.reset_physics_interpolation()
	var t := what.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(what, "position:y", to, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if from > to else Tween.EASE_OUT)
	t.tween_callback(piece.jolt.bind(0.35))


## A few blows of the hammer, one after another. Each throws up a little dust.
func _hammer(ship: Ship, where: Vector3, sound: StringName) -> void:
	var on := ship.to_local(where)
	for i in BLOWS:
		var hit := func() -> void:
			if not is_instance_valid(ship):
				return
			var at := ship.to_global(on + Vector3(randf_range(-0.3, 0.3), randf_range(-0.05, 0.15), randf_range(-0.3, 0.3)))
			player.hands.swing()
			WorldSounds.play_at(sound, at, -9.0 - i * 1.5, 1.0 - 0.04 * i)
			Bits.dust(ship, at, 0.5 if i == 0 else 0.3)
		if i == 0:
			hit.call()
		else:
			get_tree().create_timer(0.21 * i, false).timeout.connect(hit)


func _refuse(words: String, missing := {}) -> void:
	player.sounds.play("cant", -19.0)
	player.controls.rumble(0.0, 0.3, 0.07)
	refused.emit(words, missing)


# ---------------------------------------------------------------- taking apart

func _look_for_undo() -> void:
	var now := _what_to_undo() if _ship else {}
	if now.get("cell") != undo.get("cell") or now.get("what") != undo.get("what") or now.get("kind") != undo.get("kind") or now.get("slot") != undo.get("slot"):
		held_for = 0.0
	undo = now


## Finds what you are looking at: a wall or another part of the house, or what stands on a piece, then its guard, then the piece itself.
func _what_to_undo() -> Dictionary:
	var deck := _ship.deck
	var look := _look()
	var eyes := player.camera.global_transform
	var ask := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin - eyes.basis.z * (REACH + 0.6), 2, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	var use: Variant = _used_thing()
	if not hit.is_empty() and hit.collider == _ship and (use == null or eyes.origin.distance_to(hit.position) < use[1] - 0.12):
		var shape := _ship.shape_owner_get_owner(_ship.shape_find_owner(hit.shape)) as Node
		var part := deck.frame.part_hit(shape, _ship.to_local(hit.position), _ship.global_basis.inverse() * hit.normal)
		if part:
			return {"what": &"part", "cell": part.cell(), "kind": part.kind, "slot": part.slot, "part": part}
	if use:
		var t: Thing = use[0]
		return {"what": &"thing", "cell": t.piece.cell, "kind": t.kind, "slot": Vector4i(t.piece.storey, t.corner, 0, 0), "thing": t}
	var at := _piece_at(look)
	if deck.piece_at(at, storey) == null or _how_far(at, look[0]) > REACH:
		return {}
	var piece := deck.piece_at(at, storey)
	var thing := piece.thing
	if thing == null:
		var on: Vector3 = look[2]
		for t in piece.small:
			if t and Vector2(t.position.x - on.x, t.position.z - on.z).length() < 0.4:
				thing = t
	if thing == null:
		thing = piece.rug
	if thing:
		return {"what": &"thing", "cell": at, "kind": thing.kind, "slot": Vector4i(storey, thing.corner, 0, 0), "thing": thing}
	if storey > 0:
		return {"what": &"upper", "cell": at, "kind": piece.kind, "slot": Vector4i(storey, 0, 0, 0)}
	if piece.guarded:
		return {"what": &"guard", "cell": at, "kind": &"guard"}
	if deck.rooted.has(at): # these four can never go
		return {}
	return {"what": &"floor", "cell": at, "kind": &"foundation" if deck.on_land else piece.kind}


## The thing whose box you are looking at, and how far off it is. Null if there is none.
func _used_thing() -> Variant:
	var eyes := player.camera.global_transform
	var ask := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin - eyes.basis.z * (REACH + 0.6), TO_USE)
	ask.collide_with_areas = true
	ask.collide_with_bodies = false
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	if hit.is_empty() or not hit.collider is UseSpot:
		return null
	var thing := (hit.collider as UseSpot).of as Thing
	return [thing, eyes.origin.distance_to(hit.position)] if thing and thing.piece and thing.piece.deck == _ship.deck else null


func _hold_to_undo(delta: float) -> void:
	if not player.controls.held(&"interact"):
		_let_go = true
		held_for = 0.0
	elif _let_go and not undo.is_empty():
		if held_for == 0.0 and not _can_undo():
			_let_go = false
			return
		held_for += delta
		if held_for >= HOLD:
			_let_go = false
			held_for = 0.0
			_take_apart()


func _can_undo() -> bool:
	var deck := _ship.deck
	if undo.what in [&"floor", &"upper"]:
		if undo.what == &"floor" and not deck.holds_without(undo.cell):
			_refuse("It holds the rest of the raft together")
			return false
		var up: int = undo.slot.x if undo.what == &"upper" else 0
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p.ship == _ship and Deck.cell_at(_ship.to_local(p.global_position)) == undo.cell and Deck.storey_at(_ship.to_local(p.global_position).y) == up:
				_refuse("Step off it first" if p == player else "Someone is standing on it")
				return false
		var above := deck.frame.unheld(undo.cell if undo.what == &"floor" else Vector3i(undo.cell.x, undo.cell.y, up))
		if not above.is_empty():
			_refuse(_rests_words(above))
			return false
		if undo.what == &"upper" and not (deck.piece_at(undo.cell, up).things() as Array).is_empty():
			_refuse("Clear it first")
			return false
	elif undo.what == &"part":
		var above := deck.frame.unheld(undo.part)
		if not above.is_empty():
			_refuse(_rests_words(above))
			return false
	var going := undo.thing as Locker if undo.what == &"thing" else null # it won't be there to put things in
	for good: StringName in player.pockets.spare(going).put_all(gives_back()):
		_refuse("You have no room for the %s" % Catalogue.GOODS[good].to_lower())
		return false
	return true


## "The roof rests on it"
func _rests_words(above: Array) -> String:
	for one: Variant in above:
		if one is Vector3i:
			return "The floor above rests on it"
	for one: Frame.Part in above:
		if one.slot.z == Frame.Place.ROOF:
			return "The roof rests on it"
	return "Take the %s off it first" % _short_name((above[0] as Frame.Part).kind)


## The name of a piece as it is said in the middle of a line.
static func _short_name(what: StringName) -> String:
	var r := Catalogue.RECIPES[what]
	return r.get("short", (r.name as String).to_lower())


## What you get back for a part of a house: all of it, but one in every four is spoilt.
static func most_of(goods: Dictionary) -> Dictionary:
	var out := {}
	for good: StringName in goods:
		out[good] = int(goods[good]) - int(goods[good]) / 4
	return out


## Everything you get back: what it cost, and whatever is inside. A chewed piece is a board short.
func gives_back() -> Dictionary:
	var goods: Dictionary = Catalogue.RECIPES[undo.kind].cost.duplicate()
	if undo.what in [&"part", &"upper"]:
		return most_of(goods)
	if undo.what == &"thing":
		var inside: Dictionary = undo.thing.contents()
		for good: StringName in inside:
			goods[good] = goods.get(good, 0) + inside[good]
	elif undo.what == &"floor" and _ship.deck.floors[undo.cell].bites > 0:
		for good in MEND:
			goods[good] = maxi(goods.get(good, 0) - MEND[good], 0)
	return goods


func _take_apart() -> void:
	var ship := _ship
	var deck := ship.deck
	var what: StringName = undo.what
	var at: Vector2i = undo.cell
	var where := ship.to_global(Deck.centre_of(at, storey) + Vector3.UP * 0.2)
	var goods := gives_back()
	match what:
		&"thing":
			var thing: Thing = undo.thing
			where = thing.global_position + Vector3.UP * 0.2
			var piece := thing.piece
			deck.take_out(thing)
			piece.jolt(0.4)
			player.pockets.add_or_drop(goods)
		&"guard":
			deck.unguard(at)
			player.pockets.add_or_drop(goods)
		&"part":
			var part: Frame.Part = undo.part
			where = ship.to_global(Frame.where(part.slot, part.turn).origin + Vector3.UP * (0.2 if part.slot.z == Frame.Place.ROOF else 1.2))
			deck.frame.take(part)
			player.pockets.add_or_drop(goods)
		&"upper":
			deck.remove_upper(at, undo.slot.x)
			player.pockets.add_or_drop(goods)
		&"floor":
			player.pockets.add_or_drop(goods)
			deck.floors[at].use(player) # what a net has caught is yours too
			deck.remove_floor(at)
			if deck.on_land:
				Bits.dust(ship, where + Vector3.DOWN * 0.3, 1.2)
			else:
				Bits.splash(ship, where + Vector3.DOWN * 0.5, 0.8)
	Bits.splinters(ship, where, 0.8)
	Bits.dust(ship, where, 0.8)
	player.sounds.play("undo", -15.0)
	player.controls.rumble(0.5, 0.2, 0.15)
	_list_spots()


# ---------------------------------------------------------------- the drawing in the air

func _process(delta: float) -> void:
	if not active:
		return
	if _ship != null and not is_instance_valid(_ship):
		return
	var home: Node3D = _ship.deck if _ship else Land.of(player)
	_ghost = _ready_ghost(_ghost, home)
	_mark = _ready_ghost(_mark, home)
	var was_shown := _ghost.visible
	_ghost.visible = found or refused_here != ""
	if _ghost.visible:
		var to := _drawn_at()
		var open: Array[Vector2i] = []
		_ghost.draw(shown(), _ship.deck.open_sides(cell) if _ship else open)
		_ghost.colour(trouble() == "" and player.pockets.can_pay(price()))
		to.origin.y += 0.02 + 0.015 * sin(Time.get_ticks_msec() * 0.005)
		var jump := not was_shown or _ghost.position.distance_to(to.origin) > Deck.CELL * 2.5
		var ease_in := 1.0 if jump else 1.0 - exp(-30.0 * delta)
		_ghost.position = _ghost.position.lerp(to.origin, ease_in)
		_ghost.rotation.y = lerp_angle(_ghost.rotation.y, to.basis.get_euler().y, ease_in)
	_mark.visible = held_for > 0.0 and not undo.is_empty()
	if _mark.visible:
		_mark.draw(undo.kind, _ship.deck.open_sides(undo.cell))
		_mark.colour(false)
		var at := Transform3D(Basis.IDENTITY, Deck.centre_of(undo.cell, storey))
		if undo.what == &"thing":
			at = (undo.thing as Node3D).transform
		elif undo.what == &"part":
			at = Frame.where(undo.slot, undo.part.turn)
		_mark.transform = at


## Where the drawing hangs, measured from the deck, or from the world when there is no deck yet.
func _drawn_at() -> Transform3D:
	if starting:
		return site
	match goes():
		&"edge", &"corner", &"stairs", &"lean", &"steps": return Frame.where(slot, turn)
		&"roof": return Transform3D(Basis.IDENTITY, Deck.centre_of(cell, storey) + Vector3.UP * Frame.CEILING)
		&"above": return Transform3D(Basis.IDENTITY, Deck.centre_of(cell, storey + 1))
		&"small", &"flat": return _thing_at()
	return Transform3D(Basis(Vector3.UP, -turn * PI / 2.0), Deck.centre_of(cell, storey if goes() == &"on" else 0))


func _ready_ghost(g: Ghost, home: Node3D) -> Ghost:
	if not is_instance_valid(g):
		g = Ghost.new()
		g.seen_by = player.own_layer
		g.visible = false
	if g.get_parent() != home:
		if g.get_parent():
			g.get_parent().remove_child(g)
		g.visible = false
		home.add_child(g)
	return g
