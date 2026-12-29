class_name Builder
extends Node
## Making things, and putting pieces on the ship.
##
## The list of what can be made is craft_list.gd. Picking a piece there starts build mode here: a drawing of the piece
## hangs where it would go, and one press puts it there. Costs and words are in catalogue.gd.

signal refused(words: String, missing: Dictionary) ## that can't be done, and why

const REACH := 4.5 ## metres from you to the middle of a spot
const SPREAD := 0.62 ## how far off your aim a spot can be and still be picked, in radians
const HOLD := 0.5 ## seconds to hold the button to take something apart
const MEND: Dictionary[StringName, int] = {&"timber": 1} ## what it costs to mend a chewed piece
const PEOPLE := 4 ## the physics layer people are on
const TO_USE := 8 ## and the one for things that can be used

var active := false ## you are choosing where something goes
var kind := &"floor" ## the piece you are building with
var found := false ## is there a spot for it where you are looking?
var cell := Vector2i.ZERO ## that spot
var turn := 0 ## which edge its back is against, the same as in Thing
var mending := false ## the spot is a chewed piece that would be made good
var in_the_way := false ## someone is standing where it would go
var undo := {} ## what you are looking at that could be taken apart: what it is, its cell, its name
var held_for := 0.0 ## how long you have held the button to take it apart

var _ship: Ship = null # the one being built on
var _spots: Array[Vector2i] = [] # everywhere near you that this piece could go
var _until_spots := 0.0
var _last_clear := false # only one floor piece is left with nothing on it
var _mend_first := false # you are holding a guard up to a chewed piece
var _turned := -1 # the edge you chose with the turn button, or -1 to face whoever is building
var _let_go := true # the button has been let go since the last thing came apart
var _ghost: Ghost
var _mark: Ghost
var _solid: Dictionary[StringName, Array] = {} # the solid boxes of each kind of piece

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


## Starts build mode with this piece, or with the last one if you don't say. False if it can't be done here.
func start(what := kind) -> bool:
	if player.ship == null or player.mode != Player.Mode.WALK or player.carrying:
		player.say("Put that down first" if player.carrying else "Stand on your raft to build", 2.5)
		player.sounds.play("cant", -19.0)
		return false
	active = true
	_ship = player.ship
	_ship.deck.changed.connect(_forget_spots)
	_choose(what)
	return true


func leave() -> void:
	if not active:
		return
	active = false
	if is_instance_valid(_ship):
		_ship.deck.changed.disconnect(_forget_spots)
	_forget_spots()
	for g: Ghost in [_ghost, _mark]:
		if is_instance_valid(g):
			g.hide()
	player.controls.start_fresh()


## Makes something on the spot: a tool for your hands, or something for your bag. False if you can't pay for it.
func make(tool: StringName) -> bool:
	if not player.pockets.pay(Catalogue.RECIPES[tool].cost):
		return false
	match Catalogue.RECIPES[tool].goes:
		&"bag":
			player.pockets.add(tool, Catalogue.RECIPES[tool].get("gives", 1))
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
	_turned = -1
	_forget_spots()


## The raft or the piece is not what it was, so look again.
func _forget_spots() -> void:
	_until_spots = 0.0
	_look_away()


func _look_away() -> void:
	found = false
	mending = false
	in_the_way = false
	_last_clear = false
	_mend_first = false
	undo = {}
	held_for = 0.0


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	var c := player.controls
	if not active:
		if c.take(&"build", 0.2):
			start()
		return
	if c.take(&"crouch") or c.take(&"bag") or c.take(&"build") or not _still_aboard():
		leave()
		return
	for i in player.hands.tools.size(): # asking for a tool puts the hammer away
		if i < 9 and c.take(StringName("tool_%d" % (i + 1))):
			leave()
			player.hands.hold(player.hands.tools[i])
			return
	var way := int(c.take(&"next_tool")) - int(c.take(&"last_tool"))
	if way != 0:
		var all := open_pieces()
		_choose(all[posmod(all.find(kind) + way, all.size())])
		player.sounds.play("tick", -26.0)
	if player.ship == null: # jumping over a gap
		_look_away()
		return
	_until_spots -= delta
	if _until_spots <= 0.0:
		_until_spots = 0.25
		_list_spots()
	_aim()
	if goes() == &"on" and c.take(&"aim"):
		_turned = (turn + 1) % 4
		player.sounds.play("tick", -26.0)
		_aim()
	if c.take(&"use_tool", 0.2):
		_place()
	_look_for_undo()
	_hold_to_undo(delta)


## False once you have fallen in, or stepped off onto something else.
func _still_aboard() -> bool:
	if not is_instance_valid(_ship) or player.mode == Player.Mode.SWIM:
		return false
	return player.ship == _ship or (player.ship == null and not player.is_on_floor())


## "beside", "on" or "round". See the catalogue.
func goes() -> StringName:
	return Catalogue.RECIPES[kind].goes


## What it costs to do what the drawing shows.
func price() -> Dictionary:
	return MEND if mending else Catalogue.RECIPES[kind].cost


## Why it can't go where you are looking. Nothing means that it can.
func trouble() -> String:
	if in_the_way:
		return "Someone is in the way"
	if _last_clear:
		return "Leave one floor piece clear to stand on"
	if found:
		return ""
	if _mend_first:
		return "Mend that piece first"
	match goes():
		&"beside": return "Look at the water beside the raft"
		&"round": return "Look at an outside edge with no guard on it"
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
	var deck := _ship.deck
	match goes():
		&"beside":
			_spots = deck.free_cells()
			for at in deck.floors:
				if _is_chewed(at):
					_spots.append(at)
		&"on":
			for at in deck.floors:
				if not _is_taken(at):
					_spots.append(at)
		&"round":
			for at in deck.floors:
				if not deck.floors[at].guarded and not _is_chewed(at) and not deck.open_sides(at).is_empty():
					_spots.append(at)
	_last_clear = goes() == &"on" and _spots.size() == 1
	var you := _ship.to_local(player.global_position)
	_spots = _spots.filter(func(at: Vector2i) -> bool: return Vector2(you.x, you.z).distance_to((Vector2(at) + Vector2(0.5, 0.5)) * Deck.CELL) < REACH + 2.0)


func _is_chewed(at: Vector2i) -> bool:
	var piece: FloorPiece = _ship.deck.floors.get(at)
	return piece != null and piece.bites > 0


## Is there anything aboard to mend, and something to mend it with?
func could_mend() -> bool:
	return player.ship != null and player.pockets.can_pay(MEND) and player.ship.deck.floors.values().any(func(p: FloorPiece) -> bool: return p.bites > 0)


## What the drawing shows: the piece you picked, or the chewed one you are looking at.
func shown() -> StringName:
	return _ship.deck.floors[cell].kind if mending else kind


## Picks the spot you are pointing at, or the closest one to where you are pointing.
func _aim() -> void:
	var look := _look()
	var from: Vector3 = look[0]
	var way: Vector3 = look[1]
	var pointed := _piece_at(look) if goes() == &"round" else _pointed_at(look) # a guard hangs on the edge, so that is where people look
	var closest := SPREAD
	found = false
	if goes() == &"on" and _is_taken(pointed) and _how_far(pointed, from) < REACH:
		closest = 0.0 # you mean this one, not the one beside it. So a second click can't build a second one
	_mend_first = goes() == &"round" and _is_chewed(pointed) and _how_far(pointed, from) < REACH
	if _mend_first:
		closest = 0.0
	for at in _spots:
		var out := Deck.centre_of(at) - from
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
	mending = found and goes() == &"beside" and _is_chewed(cell)
	in_the_way = false
	if not found:
		return
	if goes() == &"on":
		turn = _turned if _turned >= 0 else _facing_you(from, way)
	else:
		turn = 0
	if goes() != &"round" and not mending:
		in_the_way = _someone_in(cell, turn)


## Your eyes, the way you look, and where that meets the deck. All measured from the ship.
func _look() -> Array[Vector3]:
	var to_ship := _ship.global_transform.affine_inverse()
	var eyes := player.camera.global_transform
	var from := to_ship * eyes.origin
	var way := (to_ship.basis * -eyes.basis.z).normalized()
	var far := from.y / -way.y if way.y < -0.05 else 99.0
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
		if thing and thing.piece:
			return thing.piece.cell
	return Deck.cell_at(look[2])


## The same, but looking just past the edge of a piece, at a tyre hanging there, means that piece.
func _piece_at(look: Array[Vector3]) -> Vector2i:
	var at := _pointed_at(look)
	if not _ship.deck.floors.has(at):
		var back := (look[0] - look[2]) * Vector3(1, 0, 1)
		at = Deck.cell_at(look[2] + back.normalized() * 0.6)
	return at


## Measured flat, from your eyes to the middle of a cell.
static func _how_far(at: Vector2i, from: Vector3) -> float:
	var out := Deck.centre_of(at) - from
	return Vector2(out.x, out.z).length()


## Is there something on this piece already, or is it a net, which can't hold anything up?
func _is_taken(at: Vector2i) -> bool:
	var piece: FloorPiece = _ship.deck.floors.get(at)
	return piece != null and (piece.thing != null or piece.kind != &"floor")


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
	var there := _ship.global_transform * Transform3D(Basis(Vector3.UP, -turned * PI / 2.0), Deck.centre_of(at))
	var space := player.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = PEOPLE
	for part: Array in _solid_parts():
		ask.shape = part[0]
		ask.transform = there * (part[1] as Transform3D)
		if not space.intersect_shape(ask, 1).is_empty():
			return true
	return false


func _solid_parts() -> Array:
	if not _solid.has(kind):
		var parts := []
		if goes() == &"beside": # a slab from just under your feet to the bottom of the floats
			var slab := BoxShape3D.new()
			slab.size = Vector3(Deck.CELL, 0.60, Deck.CELL)
			parts.append([slab, Transform3D(Basis.IDENTITY, Vector3(0, -0.34, 0))])
		else:
			var real: Node = (load("res://scenes/pieces/%s.tscn" % kind) as PackedScene).instantiate()
			for s: CollisionShape3D in real.get_node("Solid").get_children():
				parts.append([s.shape, (real.get_node("Solid") as Node3D).transform * s.transform])
			real.free()
		_solid[kind] = parts
	return _solid[kind]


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
	var ship := _ship
	var deck := ship.deck
	var at := cell # adding a piece makes us look again
	var where := ship.to_global(Deck.centre_of(at))
	var mended := mending
	if mended:
		deck.floors[at].mend()
		Bits.splinters(ship, where, 0.4)
	else:
		match goes():
			&"beside":
				var piece := deck.add_floor(kind, at)
				_settle(piece, -0.30, piece)
				Bits.splash(ship, where + Vector3.DOWN * 0.35, 1.0)
				WorldSounds.play_at(&"splash_small", where, -13.0, 0.85)
			&"on":
				_settle(deck.add_thing(kind, at, turn), 0.28, deck.floors[at])
				Bits.splinters(ship, where, 0.3)
			&"round":
				deck.guard(at)
				deck.floors[at].jolt(0.5)
		ship.thump(where, 2.5)
	player.hands.swing()
	get_tree().create_timer(0.2, false).timeout.connect(player.hands.swing)
	player.sounds.play("build", -13.0)
	player.controls.rumble(0.3, 0.5, 0.14)
	player.shake(0.12)
	if mended:
		player.mended.emit()
	else:
		player.made.emit(kind)
	_list_spots()
	_aim()


## A new piece arrives from a little above or below its place, and rattles as it lands.
func _settle(what: Node3D, from: float, piece: FloorPiece) -> void:
	what.position.y = from
	what.reset_physics_interpolation()
	var t := what.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(what, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if from > 0.0 else Tween.EASE_OUT)
	t.tween_callback(piece.jolt.bind(0.35))


func _refuse(words: String, missing := {}) -> void:
	player.sounds.play("cant", -19.0)
	player.controls.rumble(0.0, 0.3, 0.07)
	refused.emit(words, missing)


# ---------------------------------------------------------------- taking apart

func _look_for_undo() -> void:
	var now := _what_to_undo()
	if now.get("cell") != undo.get("cell") or now.get("what") != undo.get("what"):
		held_for = 0.0
	undo = now


## Finds what you are looking at: first what stands on a piece, then its guard, then the piece itself.
func _what_to_undo() -> Dictionary:
	var deck := _ship.deck
	var look := _look()
	var at := _piece_at(look)
	if not deck.floors.has(at) or _how_far(at, look[0]) > REACH:
		return {}
	var piece := deck.floors[at]
	if piece.thing:
		return {"what": &"thing", "cell": at, "kind": piece.thing.kind}
	if piece.guarded:
		return {"what": &"guard", "cell": at, "kind": &"guard"}
	if Deck.FIRST.has(at): # these four can never go
		return {}
	return {"what": &"floor", "cell": at, "kind": piece.kind}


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
	if undo.what == &"floor":
		if not deck.holds_without(undo.cell):
			_refuse("It holds the rest of the raft together")
			return false
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p.ship == _ship and Deck.cell_at(_ship.to_local(p.global_position)) == undo.cell:
				_refuse("Step off it first" if p == player else "Someone is standing on it")
				return false
	var goods := gives_back()
	var room := player.pockets.room()
	if undo.what == &"thing" and deck.floors[undo.cell].thing is Locker: # it won't be there to put things in
		for good: StringName in room:
			room[good] -= Catalogue.LOCKER - int((deck.floors[undo.cell].thing as Locker).goods.get(good, 0))
	for good: StringName in goods:
		if goods[good] > room[good]:
			_refuse("You have no room for the %s" % Catalogue.GOODS[good].to_lower())
			return false
	return true


## Everything you get back: what it cost, and whatever is inside. A chewed piece is a board short.
func gives_back() -> Dictionary:
	var goods: Dictionary = Catalogue.RECIPES[undo.kind].cost.duplicate()
	var piece := _ship.deck.floors[undo.cell]
	if undo.what == &"thing":
		var inside := piece.thing.contents()
		for good: StringName in inside:
			goods[good] = goods.get(good, 0) + inside[good]
	elif undo.what == &"floor" and piece.bites > 0:
		for good in MEND:
			goods[good] = maxi(goods.get(good, 0) - MEND[good], 0)
	return goods


func _take_apart() -> void:
	var ship := _ship
	var deck := ship.deck
	var what: StringName = undo.what
	var at: Vector2i = undo.cell
	var where := ship.to_global(Deck.centre_of(at) + Vector3.UP * 0.2)
	var goods := gives_back()
	match what:
		&"thing":
			deck.remove_thing(at)
			deck.floors[at].jolt(0.4)
			player.pockets.add_all(goods)
		&"guard":
			deck.unguard(at)
			player.pockets.add_all(goods)
		&"floor":
			player.pockets.add_all(goods)
			deck.floors[at].use(player) # what a net has caught is yours too
			deck.remove_floor(at)
			Bits.splash(ship, where + Vector3.DOWN * 0.5, 0.8)
	Bits.splinters(ship, where, 0.8)
	player.sounds.play("undo", -15.0)
	player.controls.rumble(0.5, 0.2, 0.15)
	_list_spots()


# ---------------------------------------------------------------- the drawing in the air

func _process(delta: float) -> void:
	if not active or not is_instance_valid(_ship):
		return
	var deck := _ship.deck
	_ghost = _ready_ghost(_ghost, deck)
	_mark = _ready_ghost(_mark, deck)
	var was_shown := _ghost.visible
	_ghost.visible = found
	if found:
		_ghost.draw(shown(), deck.open_sides(cell))
		_ghost.colour(trouble() == "" and player.pockets.can_pay(price()))
		var to := Deck.centre_of(cell) + Vector3.UP * (0.02 + 0.015 * sin(Time.get_ticks_msec() * 0.005))
		var jump := not was_shown or _ghost.position.distance_to(to) > Deck.CELL * 2.5
		var ease_in := 1.0 if jump else 1.0 - exp(-30.0 * delta)
		_ghost.position = _ghost.position.lerp(to, ease_in)
		_ghost.rotation.y = lerp_angle(_ghost.rotation.y, -turn * PI / 2.0, ease_in)
	_mark.visible = held_for > 0.0 and not undo.is_empty()
	if _mark.visible:
		var piece := deck.floors[undo.cell as Vector2i]
		_mark.draw(undo.kind, deck.open_sides(undo.cell))
		_mark.colour(false)
		_mark.position = Deck.centre_of(undo.cell)
		_mark.rotation.y = -piece.thing.turn * PI / 2.0 if undo.what == &"thing" else 0.0


func _ready_ghost(g: Ghost, home: Node3D) -> Ghost:
	if not is_instance_valid(g):
		g = Ghost.new()
		g.visible = false
	if g.get_parent() != home:
		if g.get_parent():
			g.get_parent().remove_child(g)
		home.add_child(g)
	return g
