class_name TrophyCabinet
extends Thing
## Glass doors, three shelves and a light. The eight treasures each have a place, there are dishes for coins and small finds,
## and a row of cards with the heaviest fish of each kind. The doors open by themselves when somebody stands in front of it.

const SMALL: Array[StringName] = [&"old_coin", &"shark_tooth", &"medal", &"gold_ring"] ## what the dishes hold
const NEAR := 1.75 ## metres
const OPEN := 1.55 ## radians. Any further and they would hit whatever stands next to it
const MOST := 200 ## of each small thing

## Where each treasure stands: its middle from left to right, its shelf, its middle from back to front, and how it is turned
const PLACES: Dictionary[StringName, Array] = {
	&"marble_head": [-0.44, 0, 0.0, Vector3(0, 0, 0)], &"bronze_shark": [-0.045, 0, 0.0, Vector3(0, 78, 0)], &"ship_bell": [0.42, 0, 0.0, Vector3(0, 90, 0)],
	&"silver_goblets": [-0.42, 1, 0.0, Vector3.ZERO], &"old_dagger": [0.02, 1, 0.0, Vector3(58, 90, 0)], &"spider_shell": [0.44, 1, 0.0, Vector3(0, 62, 0)],
	&"brass_compass": [-0.44, 2, 0.03, Vector3(12, -14, 0)], &"pocket_watch": [-0.20, 2, 0.0, Vector3(62, 8, 0)],
}
const SHELVES: Array[float] = [0.36, 0.955, 1.255]
const MIDDLE := -0.50 ## of a shelf, from back to front
## On top there is room for what is left of a hunt, see trophy.gd
const TOP: Dictionary[StringName, Vector3] = {&"harpoon": Vector3(-0.02, 2.075, -0.60), &"jaw": Vector3(0.36, 2.085, -0.42), &"tag": Vector3(-0.40, 2.055, -0.40)}
const LEANS: Array[StringName] = [&"old_dagger", &"pocket_watch"] ## these lie against a little stand

var treasure: Array[StringName] = [] ## what is in it
var trophies: Array[StringName] = [] ## and on top of it
var goods := {} ## coins and other small things

var _models := {} # name: Node3D, the thing itself or its outline
var _swing := 0.0
var _until_look := 0.0
var _someone := false
var _was_known := -1

@onready var _left_door := $LeftDoor as Node3D
@onready var _right_door := $RightDoor as Node3D
@onready var _light := $Light as OmniLight3D


func _ready() -> void:
	add_to_group(&"cabinets")
	_show()


## It comes apart. The coins go in the pockets of whoever did it, and the treasures are left standing there.
func _exit_tree() -> void:
	if not is_queued_for_deletion() or has_meta(&"put_away") or Loose.of(self) == null:
		return
	for id in trophies:
		Loose.of(self).drop.call_deferred(StringName("trophy_" + id), global_transform.translated_local(TOP[id] + Vector3.UP * 0.1))
	trophies.clear()
	for id in treasure:
		var at := global_transform * _place(id)
		Loose.of(self).drop.call_deferred(StringName("treasure_" + id), at.translated(Vector3.UP * 0.1))
	treasure.clear()


func contents() -> Dictionary:
	return goods.duplicate()


func pack() -> Dictionary:
	return {"treasure": treasure.map(func(id: StringName) -> String: return String(id)), "goods": goods.duplicate(),
		"trophies": trophies.map(func(id: StringName) -> String: return String(id))}


func unpack(d: Dictionary) -> void:
	treasure.clear()
	for id: Variant in Saves.list(d, "treasure"):
		if id is String and PLACES.has(StringName(id)) and not treasure.has(StringName(id)):
			treasure.append(StringName(id))
	trophies.clear()
	for id: Variant in Saves.list(d, "trophies"):
		if id is String and TOP.has(StringName(id)) and not trophies.has(StringName(id)):
			trophies.append(StringName(id))
	goods = Saves.clean_goods(Saves.part(d, "goods"), MOST)
	for kind: StringName in goods.keys():
		if kind not in SMALL:
			goods.erase(kind)
	if is_node_ready():
		_show()


# ---------------------------------------------------------------- what stands where

static func _tall(id: StringName) -> float:
	var real := (load("res://scenes/loose/treasure_%s.tscn" % id) as PackedScene).instantiate()
	var solid := ((real.get_node(^"Shape") as CollisionShape3D).shape as BoxShape3D).size
	real.free()
	return solid.y if id not in LEANS else (0.10 if id == &"old_dagger" else solid.x * 0.98)


static func _place(id: StringName) -> Transform3D:
	var p: Array = PLACES[id]
	var turned: Vector3 = p[3] * PI / 180.0
	return Transform3D(Basis(Vector3.RIGHT, turned.x) * Basis(Vector3.UP, turned.y), Vector3(p[0], SHELVES[p[1]] + _tall(id) * 0.5 + 0.002, MIDDLE + p[2]))


func _show() -> void:
	for id: StringName in PLACES:
		var have := treasure.has(id)
		var old: Node3D = _models.get(id)
		if old and old.get_meta(&"real") == have:
			continue
		if old:
			old.free()
		var look := Chest.model_of(id)
		look.set_meta(&"real", have)
		if not have:
			for m: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
				m.material_override = load("res://materials/not_yet.tres")
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := Node3D.new()
		holder.transform = _place(id)
		holder.set_meta(&"real", have)
		holder.add_child(look)
		$Shelves.add_child(holder)
		_models[id] = holder
	_show_harbour()
	for id: StringName in TOP:
		($Top.get_node(NodePath(String(id).to_pascal_case())) as Node3D).visible = trophies.has(id)
	($Coins as Node3D).visible = goods.get(&"old_coin", 0) > 0
	for i in 5:
		($Teeth.get_child(i) as Node3D).visible = goods.get(&"shark_tooth", 0) > i
		($Medals.get_child(i) as Node3D).visible = goods.get(&"medal", 0) > i
		($Rings.get_child(i) as Node3D).visible = goods.get(&"gold_ring", 0) > i
	($Plate as Node3D).visible = treasure.size() >= Treasures.ALL.size()
	_show_records()


## A card for each kind of fish. The ones nobody has landed yet are only a grey shape.
func _show_records() -> void:
	var crew := Crew.of(self)
	if crew == null:
		return
	_was_known = hash(crew.fish)
	for card: Node3D in $Cards.get_children():
		var kind := StringName(card.name.to_snake_case())
		var best := crew.best(kind)
		var known: bool = not best.is_empty() and float(best.get("best", 0.0)) > 0.0
		var paper := (card.get_node(^"Card") as MeshInstance3D).material_override as ShaderMaterial
		if not card.has_meta(&"known") or card.get_meta(&"known") != known:
			card.set_meta(&"known", known)
			paper = paper.duplicate()
			paper.set_shader_parameter(&"known", 1.0 if known else 0.0)
			(card.get_node(^"Card") as MeshInstance3D).material_override = paper
		(card.get_node(^"Weight") as Label3D).text = Species.in_words(best.best) if known else ""


## The medal that the harbour gives only once hangs over the doors. See supply_run.gd.
func _show_harbour() -> void:
	var town := Town.of(self)
	($Harbour as Node3D).visible = town != null and town.berth


# ---------------------------------------------------------------- using it

## What somebody is looking at: a treasure, &"small" for the dishes, a kind of fish on a card, or nothing.
func looked_at(who: Player) -> StringName:
	var eyes := who.camera.global_transform
	var best := &""
	var most := 0.90
	for id: StringName in PLACES:
		var near := (global_transform * _place(id).origin - eyes.origin).normalized().dot(-eyes.basis.z)
		if near > most:
			most = near
			best = id
	for id in trophies:
		var near := (global_transform * TOP[id] - eyes.origin).normalized().dot(-eyes.basis.z)
		if near > most:
			most = near
			best = id
	var dish := (global_transform * Vector3(0.28, SHELVES[2] + 0.05, MIDDLE) - eyes.origin).normalized().dot(-eyes.basis.z)
	if dish > most:
		most = dish
		best = &"small"
	for card: Node3D in $Cards.get_children():
		var near := (card.global_position - eyes.origin).normalized().dot(-eyes.basis.z)
		if near > most:
			most = near
			best = StringName(card.name.to_snake_case())
	return best


## The small things somebody could put in the dishes.
func _in_pockets(who: Player) -> Dictionary:
	var out := {}
	for kind in SMALL:
		var n: int = mini(who.pockets.goods.get(kind, 0), MOST - int(goods.get(kind, 0)))
		if n > 0:
			out[kind] = n
	return out


func prompt(who: Player) -> String:
	var thing := who.carrying
	if thing is Trophy:
		if (thing as Trophy).wanted_by != 0:
			return "Show it in the town first"
		return "Put %s on top" % thing.title if not trophies.has((thing as Trophy).what) else "There is one up there already"
	if thing is TreasureItem:
		return "Put the %s in its place" % thing.title
	if thing:
		return ""
	var at := looked_at(who)
	if trophies.has(at):
		return "Take it down.  %s. %s" % [Trophy.ALL[at].name, Trophy.ALL[at].line]
	if treasure.has(at):
		return "Take the %s out" % String(Treasures.ALL[at].name).to_lower()
	var some := _in_pockets(who)
	if not some.is_empty() and not Species.ALL.has(at):
		return "Put in   " + Catalogue.in_words(some)
	if at == &"small":
		return "Take out   " + Catalogue.in_words(goods) if not goods.is_empty() else "Room for coins, teeth, medals and rings"
	if Species.ALL.has(at):
		var best := Crew.of(self).best(at)
		return "%s, %s, the heaviest so far" % [Species.ALL[at].name, Species.in_words(best.best)] if not best.is_empty() else "%s. Nobody has caught one yet" % Species.ALL[at].name
	if at != &"":
		return "%s.  %s" % [Treasures.ALL[at].name, Treasures.ALL[at].hint]
	return "Trophy cabinet, %d of 8 treasures" % treasure.size()


func use(who: Player) -> void:
	var thing := who.carrying
	if thing is Trophy:
		_put_on_top(thing as Trophy, who)
		return
	if thing is TreasureItem:
		var id := (thing as TreasureItem).what
		if treasure.has(id) or not PLACES.has(id):
			return
		who.hand_over()
		thing.queue_free()
		put_in(id)
		Goals.tell(who, &"cabinet")
		who.sounds.play("stow", -14.0)
		who.controls.rumble(0.15, 0.1, 0.08)
		if treasure.size() >= Treasures.ALL.size():
			who.sounds.play("new_catch", -10.0)
			who.say("All eight treasures, home at last", 6.0)
		return
	if thing:
		return
	var at := looked_at(who)
	if trophies.has(at):
		trophies.erase(at)
		_show()
		who.take_up(Loose.of(who).drop(StringName("trophy_" + at), global_transform.translated_local(TOP[at])))
		return
	if treasure.has(at):
		take_out(at, who)
		return
	var some := _in_pockets(who)
	if not some.is_empty() and not Species.ALL.has(at):
		if not who.pockets.pay(some):
			return
		for kind: StringName in some:
			goods[kind] = int(goods.get(kind, 0)) + int(some[kind])
		who.sounds.play("coins", -12.0)
		_show()
	elif at == &"small" and not goods.is_empty():
		goods = who.pockets.add_all(goods)
		who.sounds.play("coins", -12.0)
		_show()


## What is left of a hunt goes on top, once the one who asked for it has seen it.
func _put_on_top(it: Trophy, who: Player) -> void:
	if it.wanted_by != 0 or trophies.has(it.what) or not TOP.has(it.what):
		return
	who.hand_over()
	trophies.append(it.what)
	it.queue_free()
	_show()
	who.sounds.play("stow", -14.0)
	who.controls.rumble(0.15, 0.1, 0.08)
	if trophies.size() == TOP.size():
		who.say("All three of them. Nobody will believe you without these", 5.0)


func put_in(id: StringName) -> void:
	if not treasure.has(id):
		treasure.append(id)
		_show()


func take_out(id: StringName, who: Player) -> void:
	treasure.erase(id)
	_show()
	who.take_up(Loose.of(who).drop(StringName("treasure_" + id), global_transform * _place(id)))


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.2
		_show_harbour()
		var front := global_transform * Vector3(0.0, 0.0, 0.35)
		var near := get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(front) < NEAR)
		if near != _someone:
			_someone = near
			WorldSounds.play_at(&"gate", global_position + Vector3.UP, -24.0, 1.7)
		if near and Crew.of(self) and hash(Crew.of(self).fish) != _was_known:
			_show_records()
		var sky := get_node_or_null(^"/root/Weather")
		var dark := 1.0 - float(sky.get(&"daylight")) if sky else 0.0
		_light.light_energy = 0.35 + 0.65 * dark
	var want := 1.0 if _someone else 0.0
	if absf(_swing - want) > 0.0005:
		_swing = lerpf(_swing, want, 1.0 - exp(-4.0 * delta))
		_left_door.rotation.y = -OPEN * _swing
		_right_door.rotation.y = OPEN * _swing
